import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { Interval } from "@nestjs/schedule";
import {
  AttendanceSource,
  AttendanceStatus,
  IntentSource,
  MealIntentStatus,
  MealSessionStatus,
  Prisma,
  ReleaseSource,
  ReleaseStatus,
  UserRole,
} from "@prisma/client";
import { AuditService } from "../audit/audit.service";
import {
  addSeconds,
  dateAtTimeInTimeZone,
  dateInTimeZone,
  parseDateOnly,
} from "../common/date/date.utils";
import { AuthorizedUser } from "../common/types/authorized-user";
import { PrismaService } from "../prisma/prisma.service";
import {
  AttendanceReportData,
  buildAttendancePdf,
  buildAttendanceXlsx,
} from "./attendance-report";
import { BulkIntentsDto } from "./dto/bulk-intents.dto";
import { BulkAttendanceDto } from "./dto/bulk-attendance.dto";
import { CreateSessionDto } from "./dto/create-session.dto";
import { SetIntentDto } from "./dto/set-intent.dto";
import { UpdateIntervalsDto } from "./dto/update-intervals.dto";
import { UpdateOrderDto } from "./dto/update-order.dto";
import { UpdateSessionSettingsDto } from "./dto/update-session-settings.dto";
import { LiveGateway } from "./live.gateway";
import { buildRotation } from "./rotation";

const SESSION_INCLUDE = {
  releases: {
    include: {
      classroom: {
        select: {
          id: true,
          baseOrder: true,
          name: true,
          code: true,
          color: true,
          logoUrl: true,
        },
      },
    },
    orderBy: { effectivePosition: "asc" as const },
  },
} as const;

const STUDENT_ROLES: UserRole[] = [
  UserRole.ALUNO,
  UserRole.MONITORIA_GERAL,
  UserRole.LIDER_MONITORIA,
];

function isStudentRole(role: UserRole): boolean {
  return STUDENT_ROLES.includes(role);
}

@Injectable()
export class SessionsService {
  private automaticReleaseRunning = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
    private readonly audit: AuditService,
    private readonly live: LiveGateway,
  ) {}

  list() {
    return this.prisma.mealSession.findMany({
      include: SESSION_INCLUDE,
      orderBy: { date: "desc" },
      take: 45,
    });
  }

  async create(dto: CreateSessionDto, actorId: string) {
    if (
      dto.status &&
      dto.status !== MealSessionStatus.RASCUNHO &&
      dto.status !== MealSessionStatus.PUBLICADA
    ) {
      throw new BadRequestException(
        "Uma nova sessão deve começar como rascunho ou publicada",
      );
    }
    const date = parseDateOnly(dto.date);
    const firstReleaseAt = new Date(dto.firstReleaseAt);
    const timezone = this.config.get<string>(
      "SCHOOL_TIMEZONE",
      "America/Sao_Paulo",
    );
    const countingOpensAt = dto.countingOpensAt
      ? new Date(dto.countingOpensAt)
      : dateAtTimeInTimeZone(dto.date, 10, 20, timezone);
    if (dateInTimeZone(countingOpensAt, timezone) !== dto.date) {
      throw new BadRequestException(
        "A abertura da contagem deve ocorrer na data da sessão",
      );
    }
    if (dateInTimeZone(firstReleaseAt, timezone) !== dto.date) {
      throw new BadRequestException(
        "A primeira liberação deve ocorrer na data da sessão",
      );
    }
    if (countingOpensAt > firstReleaseAt) {
      throw new BadRequestException(
        "A contagem precisa abrir antes da primeira liberação",
      );
    }
    const classrooms = await this.prisma.classroom.findMany({
      where: { active: true },
      orderBy: { baseOrder: "asc" },
    });
    if (classrooms.length === 0) {
      throw new BadRequestException("Cadastre ao menos uma sala ativa");
    }

    const [completedSessionCount, activePunishments] = await Promise.all([
      this.prisma.mealSession.count({
        where: {
          date: { lt: date },
          releases: { some: { releasedAt: { not: null } } },
        },
      }),
      this.prisma.classPunishment.findMany({
        where: {
          startsOn: { lte: date },
          endsOn: { gte: date },
          canceledAt: null,
          classroom: { active: true },
        },
        select: { classroomId: true },
      }),
    ]);
    const punishedIds = new Set(
      activePunishments.map((item) => item.classroomId),
    );
    const rotation = buildRotation(
      classrooms,
      completedSessionCount,
      punishedIds,
      dto.date,
    );
    let scheduledAt = firstReleaseAt;
    const releaseRows = rotation.map((entry) => {
      const row = {
        classroomId: entry.classroom.id,
        basePosition: entry.basePosition,
        effectivePosition: entry.effectivePosition,
        scheduledAt,
        intervalAfterSeconds: dto.defaultIntervalSeconds,
        source: entry.punished ? ReleaseSource.PUNICAO : ReleaseSource.RODIZIO,
      };
      scheduledAt = addSeconds(scheduledAt, dto.defaultIntervalSeconds);
      return row;
    });

    const session = await this.prisma.$transaction(async (tx) => {
      const created = await tx.mealSession.create({
        data: {
          date,
          countingOpensAt,
          firstReleaseAt,
          defaultIntervalSeconds: dto.defaultIntervalSeconds,
          automaticRelease: dto.automaticRelease ?? true,
          status: dto.status ?? MealSessionStatus.PUBLICADA,
          createdById: actorId,
        },
      });
      await tx.classRelease.createMany({
        data: releaseRows.map((row) => ({ ...row, sessionId: created.id })),
      });
      return tx.mealSession.findUniqueOrThrow({
        where: { id: created.id },
        include: SESSION_INCLUDE,
      });
    });
    await this.audit.record({
      actorId,
      action: "SESSION_CREATED",
      entityType: "MealSession",
      entityId: session.id,
      after: session,
    });
    this.live.sessionUpdated(session.id);
    return session;
  }

  async today(actor: AuthorizedUser) {
    const timezone = this.config.get<string>(
      "SCHOOL_TIMEZONE",
      "America/Sao_Paulo",
    );
    const date = parseDateOnly(dateInTimeZone(new Date(), timezone));
    const session = await this.prisma.mealSession.findUnique({
      where: { date },
      include: SESSION_INCLUDE,
    });
    if (!session) return null;
    return this.withPersonalState(session, actor);
  }

  async byId(id: string, actor: AuthorizedUser) {
    const session = await this.findSession(id);
    return this.withPersonalState(session, actor);
  }

  async forecast(id: string, actor: AuthorizedUser) {
    const session = await this.findSession(id);
    const classroomFilter = isStudentRole(actor.role)
      ? actor.classroomId
      : undefined;
    if (isStudentRole(actor.role) && !classroomFilter) {
      throw new ForbiddenException("Usuário não está vinculado a uma sala");
    }
    const classroomIds = session.releases
      .map((release) => release.classroomId)
      .filter(
        (classroomId) => !classroomFilter || classroomId === classroomFilter,
      );

    const students = await this.prisma.user.findMany({
      where: {
        classroomId: { in: classroomIds },
        role: { in: STUDENT_ROLES },
        active: true,
      },
      select: {
        classroomId: true,
        mealIntents: {
          where: { sessionId: id },
          select: { status: true },
          take: 1,
        },
        attendances: {
          where: { sessionId: id },
          select: { status: true },
          take: 1,
        },
      },
    });

    type Summary = {
      registeredStudents: number;
      present: number;
      absent: number;
      attendancePending: number;
      confirmedWillEat: number;
      declaredWillEat: number;
      declaredWillNotEat: number;
      expectedMeals: number;
      expectedNotEating: number;
      mealDecisionPending: number;
    };
    const summaries = new Map<string, Summary>();
    for (const student of students) {
      if (!student.classroomId) continue;
      const summary = summaries.get(student.classroomId) ?? {
        registeredStudents: 0,
        present: 0,
        absent: 0,
        attendancePending: 0,
        confirmedWillEat: 0,
        declaredWillEat: 0,
        declaredWillNotEat: 0,
        expectedMeals: 0,
        expectedNotEating: 0,
        mealDecisionPending: 0,
      };
      summary.registeredStudents += 1;
      const attendance = student.attendances[0]?.status;
      const declaredWillEat =
        student.mealIntents[0]?.status === MealIntentStatus.VAI_COMER;
      const declaredWillNotEat =
        student.mealIntents[0]?.status === MealIntentStatus.NAO_VAI_COMER;
      if (declaredWillEat) summary.declaredWillEat += 1;
      if (declaredWillNotEat) summary.declaredWillNotEat += 1;

      if (attendance === AttendanceStatus.PRESENTE_VAI_COMER) {
        summary.present += 1;
        summary.confirmedWillEat += 1;
        summary.expectedMeals += 1;
      } else if (attendance === AttendanceStatus.PRESENTE_NAO_VAI_COMER) {
        summary.present += 1;
        summary.expectedNotEating += 1;
      } else if (attendance === AttendanceStatus.AUSENTE) {
        summary.absent += 1;
        summary.expectedNotEating += 1;
      } else {
        summary.attendancePending += 1;
        if (declaredWillEat) summary.expectedMeals += 1;
        else if (declaredWillNotEat) summary.expectedNotEating += 1;
        else summary.mealDecisionPending += 1;
      }
      summaries.set(student.classroomId, summary);
    }

    const classrooms = session.releases
      .filter((release) => classroomIds.includes(release.classroomId))
      .map((release) => {
        const summary = summaries.get(release.classroomId) ?? {
          registeredStudents: 0,
          present: 0,
          absent: 0,
          attendancePending: 0,
          confirmedWillEat: 0,
          declaredWillEat: 0,
          declaredWillNotEat: 0,
          expectedMeals: 0,
          expectedNotEating: 0,
          mealDecisionPending: 0,
        };
        const answered = summary.registeredStudents - summary.attendancePending;
        return {
          classroom: release.classroom,
          position: release.effectivePosition,
          ...summary,
          // aliases mantidos para clientes antigos
          willEat: summary.expectedMeals,
          willNotEat: summary.expectedNotEating,
          pending: summary.mealDecisionPending,
          responseRate:
            summary.registeredStudents === 0
              ? 0
              : Math.round((answered / summary.registeredStudents) * 100),
        };
      });

    return {
      sessionId: id,
      date: session.date,
      classrooms,
      totals: classrooms.reduce(
        (total, classroom) => ({
          registeredStudents:
            total.registeredStudents + classroom.registeredStudents,
          present: total.present + classroom.present,
          absent: total.absent + classroom.absent,
          attendancePending:
            total.attendancePending + classroom.attendancePending,
          confirmedWillEat: total.confirmedWillEat + classroom.confirmedWillEat,
          declaredWillEat: total.declaredWillEat + classroom.declaredWillEat,
          declaredWillNotEat:
            total.declaredWillNotEat + classroom.declaredWillNotEat,
          expectedMeals: total.expectedMeals + classroom.expectedMeals,
          expectedNotEating:
            total.expectedNotEating + classroom.expectedNotEating,
          mealDecisionPending:
            total.mealDecisionPending + classroom.mealDecisionPending,
          willEat: total.willEat + classroom.expectedMeals,
          willNotEat: total.willNotEat + classroom.willNotEat,
          pending: total.pending + classroom.mealDecisionPending,
        }),
        {
          registeredStudents: 0,
          present: 0,
          absent: 0,
          attendancePending: 0,
          confirmedWillEat: 0,
          declaredWillEat: 0,
          declaredWillNotEat: 0,
          expectedMeals: 0,
          expectedNotEating: 0,
          mealDecisionPending: 0,
          willEat: 0,
          willNotEat: 0,
          pending: 0,
        },
      ),
    };
  }

  async setOwnIntent(id: string, dto: SetIntentDto, actor: AuthorizedUser) {
    if (!isStudentRole(actor.role)) {
      throw new ForbiddenException(
        "Somente alunos registram a própria previsão",
      );
    }
    await this.assertCountingWindow(id, actor.role);
    const intent = await this.prisma.mealIntent.upsert({
      where: { sessionId_studentId: { sessionId: id, studentId: actor.id } },
      create: {
        sessionId: id,
        studentId: actor.id,
        status: dto.status,
        source: IntentSource.ALUNO,
        updatedById: actor.id,
      },
      update: {
        status: dto.status,
        source: IntentSource.ALUNO,
        updatedById: actor.id,
      },
    });
    this.live.sessionUpdated(id);
    return intent;
  }

  async classroomAttendance(
    id: string,
    requestedClassroomId: string | undefined,
    actor: AuthorizedUser,
  ) {
    const session = await this.findSession(id);
    const classroomId =
      actor.role === UserRole.REPRESENTANTE
        ? actor.classroomId
        : requestedClassroomId;
    if (!classroomId) {
      throw new BadRequestException("Informe a sala que deseja contabilizar");
    }
    if (
      actor.role === UserRole.REPRESENTANTE &&
      requestedClassroomId &&
      requestedClassroomId !== actor.classroomId
    ) {
      throw new ForbiddenException(
        "Representante só contabiliza a própria sala",
      );
    }
    if (
      !session.releases.some((release) => release.classroomId === classroomId)
    ) {
      throw new BadRequestException("A sala não faz parte desta sessão");
    }

    const students = await this.prisma.user.findMany({
      where: {
        classroomId,
        role: { in: STUDENT_ROLES },
        active: true,
      },
      select: {
        id: true,
        enrollment: true,
        name: true,
        role: true,
        mealIntents: {
          where: { sessionId: id },
          select: { status: true, updatedAt: true },
          take: 1,
        },
        attendances: {
          where: { sessionId: id },
          select: { status: true, source: true, updatedAt: true },
          take: 1,
        },
      },
      orderBy: { name: "asc" },
    });
    return students.map(({ mealIntents, attendances, ...student }) => ({
      ...student,
      selfIntent: mealIntents[0] ?? null,
      attendance: attendances[0] ?? null,
    }));
  }

  async attendanceDetails(id: string) {
    const session = await this.findSession(id);
    const classroomIds = session.releases.map((release) => release.classroomId);
    const students = await this.prisma.user.findMany({
      where: {
        role: { in: STUDENT_ROLES },
        active: true,
        classroomId: { in: classroomIds },
      },
      select: {
        id: true,
        enrollment: true,
        name: true,
        role: true,
        classroom: {
          select: { id: true, name: true, code: true, color: true },
        },
        mealIntents: {
          where: { sessionId: id },
          select: { status: true, updatedAt: true },
          take: 1,
        },
        attendances: {
          where: { sessionId: id },
          select: { status: true, source: true, updatedAt: true },
          take: 1,
        },
      },
      orderBy: [{ classroom: { baseOrder: "asc" } }, { name: "asc" }],
    });
    return students.map(({ mealIntents, attendances, ...student }) => ({
      ...student,
      selfIntent: mealIntents[0] ?? null,
      attendance: attendances[0] ?? null,
    }));
  }

  async attendanceReport(id: string, format: string, actorId: string) {
    if (format !== "pdf" && format !== "xlsx") {
      throw new BadRequestException("Escolha o formato pdf ou xlsx");
    }
    const session = await this.findSession(id);
    const details = await this.attendanceDetails(id);
    const summaries = new Map(
      session.releases.map((release) => [
        release.classroomId,
        {
          classroom: release.classroom.name,
          registered: 0,
          present: 0,
          absent: 0,
          pending: 0,
          eating: 0,
          notEating: 0,
        },
      ]),
    );
    const rows = details.map((student) => {
      const classroomId = student.classroom?.id;
      const summary = classroomId ? summaries.get(classroomId) : undefined;
      const attendance = student.attendance?.status;
      if (summary) {
        summary.registered += 1;
        if (attendance === AttendanceStatus.PRESENTE_VAI_COMER) {
          summary.present += 1;
          summary.eating += 1;
        } else if (attendance === AttendanceStatus.PRESENTE_NAO_VAI_COMER) {
          summary.present += 1;
          summary.notEating += 1;
        } else if (attendance === AttendanceStatus.AUSENTE) {
          summary.absent += 1;
          summary.notEating += 1;
        } else {
          summary.pending += 1;
        }
      }
      return {
        classroom: student.classroom?.name ?? "Sem sala",
        enrollment: student.enrollment,
        student: student.name,
        attendance:
          attendance === AttendanceStatus.PRESENTE_VAI_COMER
            ? "Presente"
            : attendance === AttendanceStatus.PRESENTE_NAO_VAI_COMER
              ? "Presente"
              : attendance === AttendanceStatus.AUSENTE
                ? "Ausente"
                : "Pendente",
        meal:
          attendance === AttendanceStatus.PRESENTE_VAI_COMER
            ? "Sim"
            : attendance
              ? "Não"
              : "Pendente",
        studentIntent:
          student.selfIntent?.status === MealIntentStatus.VAI_COMER
            ? "Vai comer"
            : student.selfIntent?.status === MealIntentStatus.NAO_VAI_COMER
              ? "Não vai comer"
              : "Não respondeu",
        source:
          student.attendance?.source === AttendanceSource.GESTOR
            ? "Gestão"
            : student.attendance?.source === AttendanceSource.REPRESENTANTE
              ? "Representante"
              : "Pendente",
      };
    });
    const timezone = this.config.get<string>(
      "SCHOOL_TIMEZONE",
      "America/Sao_Paulo",
    );
    const date = session.date.toISOString().slice(0, 10);
    const data: AttendanceReportData = {
      date,
      generatedAt: new Intl.DateTimeFormat("pt-BR", {
        timeZone: timezone,
        dateStyle: "short",
        timeStyle: "medium",
      }).format(new Date()),
      summaries: [...summaries.values()],
      rows,
    };
    const result = {
      buffer:
        format === "pdf" ? buildAttendancePdf(data) : buildAttendanceXlsx(data),
      contentType:
        format === "pdf"
          ? "application/pdf"
          : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      filename: `ata-almoco-${date}.${format}`,
    };
    await this.audit.record({
      actorId,
      action: "ATTENDANCE_REPORT_GENERATED",
      entityType: "MealSession",
      entityId: id,
      after: { format, filename: result.filename },
    });
    return result;
  }

  async setBulkAttendance(
    id: string,
    dto: BulkAttendanceDto,
    actor: AuthorizedUser,
  ) {
    await this.assertCountingWindow(id, actor.role);
    const uniqueStudentIds = [
      ...new Set(dto.attendances.map((attendance) => attendance.studentId)),
    ];
    if (uniqueStudentIds.length !== dto.attendances.length) {
      throw new BadRequestException("Cada aluno deve aparecer apenas uma vez");
    }
    const students = await this.prisma.user.findMany({
      where: {
        id: { in: uniqueStudentIds },
        role: { in: STUDENT_ROLES },
        active: true,
      },
      select: { id: true, classroomId: true },
    });
    if (students.length !== uniqueStudentIds.length) {
      throw new BadRequestException("Há aluno inválido ou inativo na lista");
    }
    const session = await this.findSession(id);
    const classroomIds = new Set(
      session.releases.map((release) => release.classroomId),
    );
    if (
      students.some(
        (student) =>
          !student.classroomId || !classroomIds.has(student.classroomId),
      )
    ) {
      throw new BadRequestException(
        "Há aluno de uma sala que não pertence a esta sessão",
      );
    }
    if (
      actor.role === UserRole.REPRESENTANTE &&
      students.some((student) => student.classroomId !== actor.classroomId)
    ) {
      throw new ForbiddenException(
        "Representante só contabiliza alunos da própria sala",
      );
    }
    const source =
      actor.role === UserRole.GESTOR
        ? AttendanceSource.GESTOR
        : AttendanceSource.REPRESENTANTE;
    const statusByStudent = new Map(
      dto.attendances.map((attendance) => [
        attendance.studentId,
        attendance.status,
      ]),
    );
    await this.prisma.$transaction(
      students.map((student) =>
        this.prisma.studentAttendance.upsert({
          where: {
            sessionId_studentId: { sessionId: id, studentId: student.id },
          },
          create: {
            sessionId: id,
            studentId: student.id,
            status: statusByStudent.get(student.id)!,
            source,
            updatedById: actor.id,
          },
          update: {
            status: statusByStudent.get(student.id)!,
            source,
            updatedById: actor.id,
          },
        }),
      ),
    );
    await this.audit.record({
      actorId: actor.id,
      action: "ATTENDANCE_BULK_UPDATED",
      entityType: "MealSession",
      entityId: id,
      after: { count: students.length, source },
    });
    this.live.sessionUpdated(id);
    return { updated: students.length };
  }

  async classroomIntents(
    id: string,
    requestedClassroomId: string | undefined,
    actor: AuthorizedUser,
  ) {
    await this.findSession(id);
    const classroomId =
      actor.role === UserRole.REPRESENTANTE
        ? actor.classroomId
        : requestedClassroomId;
    if (!classroomId) {
      throw new BadRequestException("Informe a sala que deseja contabilizar");
    }
    if (
      actor.role === UserRole.REPRESENTANTE &&
      requestedClassroomId &&
      requestedClassroomId !== actor.classroomId
    ) {
      throw new ForbiddenException(
        "Representante só contabiliza a própria sala",
      );
    }
    const students = await this.prisma.user.findMany({
      where: {
        classroomId,
        role: { in: STUDENT_ROLES },
        active: true,
      },
      select: {
        id: true,
        enrollment: true,
        name: true,
        mealIntents: {
          where: { sessionId: id },
          select: { status: true, source: true, updatedAt: true },
          take: 1,
        },
      },
      orderBy: { name: "asc" },
    });
    return students.map(({ mealIntents, ...student }) => ({
      ...student,
      intent: mealIntents[0] ?? null,
    }));
  }

  async setBulkIntents(id: string, dto: BulkIntentsDto, actor: AuthorizedUser) {
    await this.assertCountingWindow(id, actor.role);
    const uniqueStudentIds = [
      ...new Set(dto.intents.map((intent) => intent.studentId)),
    ];
    if (uniqueStudentIds.length !== dto.intents.length) {
      throw new BadRequestException("Cada aluno deve aparecer apenas uma vez");
    }
    const students = await this.prisma.user.findMany({
      where: {
        id: { in: uniqueStudentIds },
        role: { in: STUDENT_ROLES },
        active: true,
      },
      select: { id: true, classroomId: true },
    });
    if (students.length !== uniqueStudentIds.length) {
      throw new BadRequestException("Há aluno inválido ou inativo na lista");
    }
    if (
      actor.role === UserRole.REPRESENTANTE &&
      students.some((student) => student.classroomId !== actor.classroomId)
    ) {
      throw new ForbiddenException(
        "Representante só contabiliza alunos da própria sala",
      );
    }
    const source =
      actor.role === UserRole.GESTOR
        ? IntentSource.GESTOR
        : IntentSource.REPRESENTANTE;
    const statusByStudent = new Map(
      dto.intents.map((intent) => [intent.studentId, intent.status]),
    );
    await this.prisma.$transaction(
      students.map((student) =>
        this.prisma.mealIntent.upsert({
          where: {
            sessionId_studentId: { sessionId: id, studentId: student.id },
          },
          create: {
            sessionId: id,
            studentId: student.id,
            status: statusByStudent.get(student.id)!,
            source,
            updatedById: actor.id,
          },
          update: {
            status: statusByStudent.get(student.id)!,
            source,
            updatedById: actor.id,
          },
        }),
      ),
    );
    await this.audit.record({
      actorId: actor.id,
      action: "INTENTS_BULK_UPDATED",
      entityType: "MealSession",
      entityId: id,
      after: { count: students.length, source },
    });
    this.live.sessionUpdated(id);
    return { updated: students.length };
  }

  async updateOrder(id: string, dto: UpdateOrderDto, actorId: string) {
    const session = await this.findEditableSession(id);
    const currentIds = session.releases.map((release) => release.classroomId);
    if (
      new Set(dto.classroomIds).size !== currentIds.length ||
      dto.classroomIds.length !== currentIds.length ||
      dto.classroomIds.some((classroomId) => !currentIds.includes(classroomId))
    ) {
      throw new BadRequestException(
        "A ordem deve conter todas as salas da sessão uma única vez",
      );
    }
    await this.prisma.$transaction(async (tx) => {
      for (const [index, classroomId] of dto.classroomIds.entries()) {
        await tx.classRelease.update({
          where: { sessionId_classroomId: { sessionId: id, classroomId } },
          data: { effectivePosition: 10_000 + index },
        });
      }
      for (const [index, classroomId] of dto.classroomIds.entries()) {
        await tx.classRelease.update({
          where: { sessionId_classroomId: { sessionId: id, classroomId } },
          data: {
            effectivePosition: index + 1,
            basePosition: index + 1,
            source: ReleaseSource.MANUAL,
            updatedById: actorId,
          },
        });
      }
      await this.recalculateSchedule(tx, id, session.firstReleaseAt);
    });
    await this.audit.record({
      actorId,
      action: "SESSION_ORDER_UPDATED",
      entityType: "MealSession",
      entityId: id,
      before: currentIds,
      after: dto.classroomIds,
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async updateIntervals(id: string, dto: UpdateIntervalsDto, actorId: string) {
    const session = await this.findEditableSession(id);
    const ids = dto.releases.map((release) => release.classroomId);
    if (new Set(ids).size !== ids.length) {
      throw new BadRequestException("Cada sala deve aparecer apenas uma vez");
    }
    const currentIds = new Set(
      session.releases.map((release) => release.classroomId),
    );
    if (ids.some((classroomId) => !currentIds.has(classroomId))) {
      throw new BadRequestException(
        "A lista contém sala que não pertence à sessão",
      );
    }
    await this.prisma.$transaction(async (tx) => {
      for (const release of dto.releases) {
        await tx.classRelease.update({
          where: {
            sessionId_classroomId: {
              sessionId: id,
              classroomId: release.classroomId,
            },
          },
          data: {
            intervalAfterSeconds: release.intervalAfterSeconds,
            updatedById: actorId,
          },
        });
      }
      await this.recalculateSchedule(tx, id, session.firstReleaseAt);
    });
    await this.audit.record({
      actorId,
      action: "SESSION_INTERVALS_UPDATED",
      entityType: "MealSession",
      entityId: id,
      after: dto.releases,
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async updateSettings(
    id: string,
    dto: UpdateSessionSettingsDto,
    actorId: string,
  ) {
    const before = await this.findSession(id);
    const changesTiming =
      dto.countingOpensAt !== undefined ||
      dto.firstReleaseAt !== undefined ||
      dto.defaultIntervalSeconds !== undefined;
    if (
      changesTiming &&
      before.status !== MealSessionStatus.RASCUNHO &&
      before.status !== MealSessionStatus.PUBLICADA
    ) {
      throw new BadRequestException(
        "Edite horários e intervalos antes de iniciar a sessão",
      );
    }
    if (before.status === MealSessionStatus.ENCERRADA) {
      throw new BadRequestException("A sessão já foi encerrada");
    }
    const firstReleaseAt = dto.firstReleaseAt
      ? new Date(dto.firstReleaseAt)
      : before.firstReleaseAt;
    const countingOpensAt = dto.countingOpensAt
      ? new Date(dto.countingOpensAt)
      : before.countingOpensAt;
    const timezone = this.config.get<string>(
      "SCHOOL_TIMEZONE",
      "America/Sao_Paulo",
    );
    const sessionDate = before.date.toISOString().slice(0, 10);
    if (dateInTimeZone(countingOpensAt, timezone) !== sessionDate) {
      throw new BadRequestException(
        "A abertura da contagem deve ocorrer na data da sessão",
      );
    }
    if (dateInTimeZone(firstReleaseAt, timezone) !== sessionDate) {
      throw new BadRequestException(
        "A primeira liberação deve ocorrer na data da sessão",
      );
    }
    if (countingOpensAt > firstReleaseAt) {
      throw new BadRequestException(
        "A contagem precisa abrir antes da primeira liberação",
      );
    }
    await this.prisma.$transaction(async (tx) => {
      await tx.mealSession.update({
        where: { id },
        data: {
          countingOpensAt,
          firstReleaseAt,
          defaultIntervalSeconds: dto.defaultIntervalSeconds,
          automaticRelease: dto.automaticRelease,
        },
      });
      if (dto.defaultIntervalSeconds !== undefined) {
        await tx.classRelease.updateMany({
          where: { sessionId: id },
          data: {
            intervalAfterSeconds: dto.defaultIntervalSeconds,
            updatedById: actorId,
          },
        });
      }
      if (changesTiming) {
        await this.recalculateSchedule(tx, id, firstReleaseAt);
      }
    });
    await this.audit.record({
      actorId,
      action: "SESSION_SETTINGS_UPDATED",
      entityType: "MealSession",
      entityId: id,
      before,
      after: dto,
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async publish(id: string, actorId: string) {
    const session = await this.findSession(id);
    if (session.status !== MealSessionStatus.RASCUNHO) {
      throw new BadRequestException(
        "Somente uma sessão em rascunho pode ser publicada",
      );
    }
    const updated = await this.prisma.mealSession.update({
      where: { id },
      data: { status: MealSessionStatus.PUBLICADA },
      include: SESSION_INCLUDE,
    });
    await this.audit.record({
      actorId,
      action: "SESSION_PUBLISHED",
      entityType: "MealSession",
      entityId: id,
      before: { status: session.status },
      after: { status: updated.status },
    });
    this.live.sessionUpdated(id);
    return updated;
  }

  async start(id: string, actorId: string) {
    const session = await this.findSession(id);
    if (
      session.status !== MealSessionStatus.PUBLICADA &&
      session.status !== MealSessionStatus.PAUSADA
    ) {
      throw new BadRequestException(
        "A sessão precisa estar publicada ou pausada",
      );
    }
    const resumedAt = new Date();
    if (
      session.status === MealSessionStatus.PUBLICADA &&
      resumedAt < session.firstReleaseAt
    ) {
      throw new BadRequestException(
        "As liberações ainda não podem começar; aguarde o horário configurado",
      );
    }
    await this.prisma.$transaction(async (tx) => {
      if (session.status === MealSessionStatus.PAUSADA && session.pausedAt) {
        const pauseDuration = resumedAt.getTime() - session.pausedAt.getTime();
        const pending = await tx.classRelease.findMany({
          where: {
            sessionId: id,
            status: {
              in: [ReleaseStatus.AGUARDANDO, ReleaseStatus.PROXIMA],
            },
          },
        });
        for (const release of pending) {
          await tx.classRelease.update({
            where: { id: release.id },
            data: {
              scheduledAt: new Date(
                release.scheduledAt.getTime() + pauseDuration,
              ),
            },
          });
        }
      }
      await tx.mealSession.update({
        where: { id },
        data: { status: MealSessionStatus.EM_ANDAMENTO, pausedAt: null },
      });
      const next = await tx.classRelease.findFirst({
        where: {
          sessionId: id,
          status: { in: [ReleaseStatus.AGUARDANDO, ReleaseStatus.PROXIMA] },
        },
        orderBy: { effectivePosition: "asc" },
      });
      if (next) {
        await tx.classRelease.updateMany({
          where: { sessionId: id, status: ReleaseStatus.PROXIMA },
          data: { status: ReleaseStatus.AGUARDANDO },
        });
        await tx.classRelease.update({
          where: { id: next.id },
          data: { status: ReleaseStatus.PROXIMA, updatedById: actorId },
        });
      }
    });
    await this.audit.record({
      actorId,
      action:
        session.status === MealSessionStatus.PAUSADA
          ? "SESSION_RESUMED"
          : "SESSION_STARTED",
      entityType: "MealSession",
      entityId: id,
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async pause(id: string, actorId: string) {
    const session = await this.findSession(id);
    if (session.status !== MealSessionStatus.EM_ANDAMENTO) {
      throw new BadRequestException(
        "Somente uma sessão em andamento pode ser pausada",
      );
    }
    const updated = await this.prisma.mealSession.update({
      where: { id },
      data: { status: MealSessionStatus.PAUSADA, pausedAt: new Date() },
      include: SESSION_INCLUDE,
    });
    await this.audit.record({
      actorId,
      action: "SESSION_PAUSED",
      entityType: "MealSession",
      entityId: id,
    });
    this.live.sessionUpdated(id);
    return updated;
  }

  async end(id: string, actorId: string) {
    const session = await this.findSession(id);
    if (
      session.status !== MealSessionStatus.EM_ANDAMENTO &&
      session.status !== MealSessionStatus.PAUSADA
    ) {
      throw new BadRequestException(
        "A sessão precisa estar em andamento ou pausada",
      );
    }
    const now = new Date();
    await this.prisma.$transaction([
      this.prisma.mealSession.update({
        where: { id },
        data: { status: MealSessionStatus.ENCERRADA, pausedAt: null },
      }),
      this.prisma.classRelease.updateMany({
        where: { sessionId: id, status: ReleaseStatus.LIBERADA },
        data: {
          status: ReleaseStatus.ENCERRADA,
          closedAt: now,
          updatedById: actorId,
        },
      }),
      this.prisma.classRelease.updateMany({
        where: {
          sessionId: id,
          status: { in: [ReleaseStatus.AGUARDANDO, ReleaseStatus.PROXIMA] },
        },
        data: {
          status: ReleaseStatus.IGNORADA,
          closedAt: now,
          updatedById: actorId,
        },
      }),
    ]);
    await this.audit.record({
      actorId,
      action: "SESSION_ENDED",
      entityType: "MealSession",
      entityId: id,
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async reopen(id: string, actorId: string) {
    const today = parseDateOnly(
      dateInTimeZone(
        new Date(),
        this.config.get("SCHOOL_TIMEZONE", "America/Sao_Paulo"),
      ),
    );
    await this.prisma.$transaction(async (tx) => {
      const changed = await tx.mealSession.updateMany({
        where: { id, date: today, status: MealSessionStatus.ENCERRADA },
        data: { status: MealSessionStatus.PAUSADA, pausedAt: new Date() },
      });
      if (!changed.count)
        throw new BadRequestException(
          "Só é possível reabrir o almoço encerrado hoje",
        );
      const last = await tx.classRelease.findFirst({
        where: { sessionId: id, releasedAt: { not: null } },
        orderBy: { releasedAt: "desc" },
      });
      if (last)
        await tx.classRelease.update({
          where: { id: last.id },
          data: { status: ReleaseStatus.LIBERADA, closedAt: null },
        });
      await tx.classRelease.updateMany({
        where: { sessionId: id, status: ReleaseStatus.IGNORADA },
        data: { status: ReleaseStatus.AGUARDANDO, closedAt: null },
      });
      await tx.auditLog.create({
        data: {
          actorId,
          action: "SESSION_REOPENED",
          entityType: "MealSession",
          entityId: id,
        },
      });
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async undoRelease(id: string, actorId: string) {
    await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM meal_sessions WHERE id = ${id}::uuid FOR UPDATE`;
      const session = await tx.mealSession.findUniqueOrThrow({ where: { id } });
      const current = await tx.classRelease.findFirst({
        where: { sessionId: id, status: ReleaseStatus.LIBERADA },
      });
      if (
        session.status !== MealSessionStatus.EM_ANDAMENTO ||
        !current?.releasedAt ||
        Date.now() - current.releasedAt.getTime() > 10000
      ) {
        throw new BadRequestException(
          "O prazo de 10 segundos para desfazer terminou",
        );
      }
      const previous = await tx.classRelease.findFirst({
        where: { sessionId: id, status: ReleaseStatus.ENCERRADA },
        orderBy: { releasedAt: "desc" },
      });
      await tx.classRelease.updateMany({
        where: { sessionId: id, status: ReleaseStatus.PROXIMA },
        data: { status: ReleaseStatus.AGUARDANDO },
      });
      await tx.classRelease.update({
        where: { id: current.id },
        data: {
          status: ReleaseStatus.PROXIMA,
          releasedAt: null,
          scheduledAt: addSeconds(new Date(), 10),
          updatedById: actorId,
        },
      });
      if (previous)
        await tx.classRelease.update({
          where: { id: previous.id },
          data: { status: ReleaseStatus.LIBERADA, closedAt: null },
        });
      else await this.refreshFutureRotation(tx, session.date);
      await tx.auditLog.create({
        data: {
          actorId,
          action: "CLASSROOM_RELEASE_UNDONE",
          entityType: "ClassRelease",
          entityId: current.id,
        },
      });
    });
    this.live.sessionUpdated(id);
    return this.findSession(id);
  }

  async monitor(id: string) {
    const session = await this.findSession(id);
    const now = new Date();
    const current =
      session.releases.find(
        (release) => release.status === ReleaseStatus.LIBERADA,
      ) ?? null;
    const next =
      session.releases.find(
        (release) =>
          release.status === ReleaseStatus.PROXIMA ||
          release.status === ReleaseStatus.AGUARDANDO,
      ) ?? null;
    const queue = session.releases.map((release) => ({
      ...release,
      secondsUntilRelease: Math.max(
        0,
        Math.ceil((release.scheduledAt.getTime() - now.getTime()) / 1_000),
      ),
    }));
    return {
      sessionId: session.id,
      status: session.status,
      automaticRelease: session.automaticRelease,
      serverNow: now,
      current,
      next,
      canRelease:
        session.status === MealSessionStatus.EM_ANDAMENTO &&
        !session.automaticRelease &&
        next !== null &&
        next.scheduledAt <= now,
      queue,
    };
  }

  async releaseNext(id: string, actor: AuthorizedUser, releaseId?: string) {
    const session = await this.findSession(id);
    const next = session.releases.find(
      (release) =>
        release.status === ReleaseStatus.PROXIMA ||
        release.status === ReleaseStatus.AGUARDANDO,
    );
    if (releaseId && releaseId !== next?.id)
      throw new ConflictException("Essa sala já foi liberada");
    if (!next)
      throw new BadRequestException("Não há mais salas aguardando liberação");
    const result = await this.releaseNextInternal(
      id,
      actor.id,
      next.id,
      actor.role,
    );
    if (!result)
      throw new BadRequestException("Não há mais salas aguardando liberação");
    await this.audit.record({
      actorId: actor.id,
      action: "CLASSROOM_RELEASED_MANUALLY",
      entityType: "ClassRelease",
      entityId: result.released.id,
      after: result.released,
    });
    return result.session;
  }

  @Interval(5_000)
  async processAutomaticReleases(): Promise<void> {
    if (this.automaticReleaseRunning) return;
    this.automaticReleaseRunning = true;
    try {
      const now = new Date();
      const timezone = this.config.get<string>(
        "SCHOOL_TIMEZONE",
        "America/Sao_Paulo",
      );
      const today = parseDateOnly(dateInTimeZone(now, timezone));
      const expired = await this.prisma.mealSession.findMany({
        where: {
          date: { lt: today },
          status: {
            in: [
              MealSessionStatus.PUBLICADA,
              MealSessionStatus.EM_ANDAMENTO,
              MealSessionStatus.PAUSADA,
            ],
          },
        },
        select: { id: true },
      });
      for (const { id } of expired) {
        await this.prisma.$transaction(async (tx) => {
          const changed = await tx.mealSession.updateMany({
            where: { id, status: { not: MealSessionStatus.ENCERRADA } },
            data: { status: MealSessionStatus.ENCERRADA, pausedAt: null },
          });
          if (!changed.count) return;
          await tx.classRelease.updateMany({
            where: { sessionId: id, status: ReleaseStatus.LIBERADA },
            data: { status: ReleaseStatus.ENCERRADA, closedAt: now },
          });
          await tx.classRelease.updateMany({
            where: {
              sessionId: id,
              status: { in: [ReleaseStatus.PROXIMA, ReleaseStatus.AGUARDANDO] },
            },
            data: { status: ReleaseStatus.IGNORADA, closedAt: now },
          });
        });
        this.live.sessionUpdated(id);
      }
      const sessions = await this.prisma.mealSession.findMany({
        where: {
          date: today,
          firstReleaseAt: { lte: now },
          status: {
            in: [MealSessionStatus.PUBLICADA, MealSessionStatus.EM_ANDAMENTO],
          },
          automaticRelease: true,
        },
        select: { id: true },
      });
      for (const session of sessions) {
        const result = await this.releaseNextInternal(session.id, null);
        if (!result) continue;
        await this.audit.record({
          action: "CLASSROOM_RELEASED_AUTOMATICALLY",
          entityType: "ClassRelease",
          entityId: result.released.id,
          after: result.released,
        });
      }
    } finally {
      this.automaticReleaseRunning = false;
    }
  }

  private async releaseNextInternal(
    id: string,
    actorId: string | null,
    expectedId?: string,
    role?: UserRole,
  ) {
    const released = await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM meal_sessions WHERE id = ${id}::uuid FOR UPDATE`;
      const session = await tx.mealSession.findUnique({ where: { id } });
      if (!session) throw new NotFoundException("Sessão não encontrada");
      const now = new Date();
      if (!actorId && !session.automaticRelease) return null;
      const starting =
        !actorId && session.status === MealSessionStatus.PUBLICADA;
      if (!starting && session.status !== MealSessionStatus.EM_ANDAMENTO) {
        if (!actorId) return null;
        throw new BadRequestException("A sessão não está em andamento");
      }
      const target = await tx.classRelease.findFirst({
        where: {
          sessionId: id,
          status: { in: [ReleaseStatus.AGUARDANDO, ReleaseStatus.PROXIMA] },
        },
        orderBy: { effectivePosition: "asc" },
      });
      if (expectedId && target?.id !== expectedId)
        throw new ConflictException("Essa sala já foi liberada");
      if (!target) return null;
      if (
        actorId &&
        session.automaticRelease &&
        (role === UserRole.MONITORIA_GERAL || role === UserRole.LIDER_MONITORIA)
      )
        throw new ForbiddenException(
          "No modo automático, o servidor faz a liberação no horário",
        );
      const due = Math.max(
        session.firstReleaseAt.getTime(),
        target.scheduledAt.getTime(),
      );
      if (due > now.getTime()) {
        if (!actorId) return null;
        throw new ForbiddenException(
          `Aguarde mais ${Math.ceil((due - now.getTime()) / 1000)} segundo(s) para liberar a próxima sala`,
        );
      }
      if (starting) {
        await tx.mealSession.update({
          where: { id },
          data: { status: MealSessionStatus.EM_ANDAMENTO },
        });
      }
      await tx.classRelease.updateMany({
        where: { sessionId: id, status: ReleaseStatus.LIBERADA },
        data: {
          status: ReleaseStatus.ENCERRADA,
          closedAt: now,
          updatedById: actorId,
        },
      });
      const first = !(await tx.classRelease.count({
        where: { sessionId: id, releasedAt: { not: null } },
      }));
      const current = await tx.classRelease.update({
        where: { id: target.id },
        data: {
          status: ReleaseStatus.LIBERADA,
          releasedAt: now,
          updatedById: actorId,
        },
      });
      const next = await tx.classRelease.findFirst({
        where: {
          sessionId: id,
          effectivePosition: { gt: target.effectivePosition },
          status: ReleaseStatus.AGUARDANDO,
        },
        orderBy: { effectivePosition: "asc" },
      });
      if (next) {
        const remaining = await tx.classRelease.findMany({
          where: {
            sessionId: id,
            effectivePosition: { gt: target.effectivePosition },
            status: {
              in: [ReleaseStatus.AGUARDANDO, ReleaseStatus.PROXIMA],
            },
          },
          orderBy: { effectivePosition: "asc" },
        });
        let scheduledAt = addSeconds(now, target.intervalAfterSeconds);
        for (const [index, release] of remaining.entries()) {
          await tx.classRelease.update({
            where: { id: release.id },
            data: {
              scheduledAt,
              status:
                index === 0 ? ReleaseStatus.PROXIMA : ReleaseStatus.AGUARDANDO,
            },
          });
          scheduledAt = addSeconds(scheduledAt, release.intervalAfterSeconds);
        }
      }
      if (first) await this.refreshFutureRotation(tx, session.date);
      return current;
    });
    if (!released) return null;
    this.live.classroomReleased(id, released.classroomId);
    this.live.sessionUpdated(id);
    return { released, session: await this.findSession(id) };
  }

  private async refreshFutureRotation(
    tx: Prisma.TransactionClient,
    date: Date,
  ) {
    const future = await tx.mealSession.findMany({
      where: {
        date: { gt: date },
        status: {
          in: [MealSessionStatus.RASCUNHO, MealSessionStatus.PUBLICADA],
        },
      },
      include: SESSION_INCLUDE,
      orderBy: { date: "asc" },
    });
    for (const session of future) {
      if (session.releases.some((r) => r.source === ReleaseSource.MANUAL))
        continue;
      const days = await tx.mealSession.count({
        where: {
          date: { lt: session.date },
          releases: { some: { releasedAt: { not: null } } },
        },
      });
      const rotation = buildRotation(
        session.releases.map((r) => r.classroom),
        days,
        new Set(
          session.releases
            .filter((r) => r.source === ReleaseSource.PUNICAO)
            .map((r) => r.classroomId),
        ),
        session.date.toISOString().slice(0, 10),
      );
      for (const row of session.releases) {
        await tx.classRelease.update({
          where: { id: row.id },
          data: { effectivePosition: row.effectivePosition + 10000 },
        });
      }
      for (const row of rotation) {
        await tx.classRelease.update({
          where: {
            sessionId_classroomId: {
              sessionId: session.id,
              classroomId: row.classroom.id,
            },
          },
          data: {
            effectivePosition: row.effectivePosition,
            basePosition: row.basePosition,
          },
        });
      }
      await this.recalculateSchedule(tx, session.id, session.firstReleaseAt);
      if (session.status === MealSessionStatus.PUBLICADA)
        this.live.sessionUpdated(session.id);
    }
  }

  private async withPersonalState(
    session: Awaited<ReturnType<SessionsService["findSession"]>>,
    actor: AuthorizedUser,
  ) {
    const myIntent = isStudentRole(actor.role)
      ? await this.prisma.mealIntent.findUnique({
          where: {
            sessionId_studentId: {
              sessionId: session.id,
              studentId: actor.id,
            },
          },
        })
      : null;
    const myRelease = actor.classroomId
      ? (session.releases.find(
          (release) => release.classroomId === actor.classroomId,
        ) ?? null)
      : null;
    return {
      ...session,
      myIntent,
      myRelease,
      countingOpen:
        new Date() >= session.countingOpensAt &&
        session.status !== MealSessionStatus.RASCUNHO &&
        session.status !== MealSessionStatus.ENCERRADA,
    };
  }

  private async findSession(id: string) {
    const session = await this.prisma.mealSession.findUnique({
      where: { id },
      include: SESSION_INCLUDE,
    });
    if (!session) throw new NotFoundException("Sessão não encontrada");
    return session;
  }

  private async findEditableSession(id: string) {
    const session = await this.findSession(id);
    if (
      session.status !== MealSessionStatus.RASCUNHO &&
      session.status !== MealSessionStatus.PUBLICADA
    ) {
      throw new BadRequestException(
        "Edite ordem e horários antes de iniciar a sessão",
      );
    }
    return session;
  }

  private async assertCountingWindow(
    id: string,
    actorRole: UserRole,
  ): Promise<void> {
    const session = await this.prisma.mealSession.findUnique({
      where: { id },
      select: { status: true, date: true, countingOpensAt: true },
    });
    if (!session) throw new NotFoundException("Sessão não encontrada");
    if (session.status === MealSessionStatus.ENCERRADA) {
      throw new BadRequestException("A previsão desta sessão já foi encerrada");
    }
    if (actorRole === UserRole.GESTOR) return;
    if (session.status === MealSessionStatus.RASCUNHO) {
      throw new BadRequestException("A sessão ainda não foi publicada");
    }
    const timezone = this.config.get<string>(
      "SCHOOL_TIMEZONE",
      "America/Sao_Paulo",
    );
    const now = new Date();
    if (
      dateInTimeZone(now, timezone) !== session.date.toISOString().slice(0, 10)
    ) {
      throw new BadRequestException(
        "A contagem só pode ser feita no dia desta sessão",
      );
    }
    if (now < session.countingOpensAt) {
      const time = new Intl.DateTimeFormat("pt-BR", {
        timeZone: timezone,
        hour: "2-digit",
        minute: "2-digit",
      }).format(session.countingOpensAt);
      throw new ForbiddenException(`A contagem abre às ${time}`);
    }
  }

  private async recalculateSchedule(
    tx: Prisma.TransactionClient,
    sessionId: string,
    firstReleaseAt: Date,
  ): Promise<void> {
    const releases = await tx.classRelease.findMany({
      where: { sessionId },
      orderBy: { effectivePosition: "asc" },
    });
    let scheduledAt = firstReleaseAt;
    for (const release of releases) {
      await tx.classRelease.update({
        where: { id: release.id },
        data: { scheduledAt },
      });
      scheduledAt = addSeconds(scheduledAt, release.intervalAfterSeconds);
    }
  }
}
