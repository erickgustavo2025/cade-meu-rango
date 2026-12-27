import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { UserRole } from "@prisma/client";
import { hash } from "bcrypt";
import { AuditService } from "../audit/audit.service";
import { AuthorizedUser } from "../common/types/authorized-user";
import { PrismaService } from "../prisma/prisma.service";
import { LiveGateway } from "../sessions/live.gateway";
import { AssignMonitoringTeamDto } from "./dto/assign-monitoring-team.dto";
import { CreateUserDto } from "./dto/create-user.dto";
import { UpdateUserDto } from "./dto/update-user.dto";

const SAFE_USER_SELECT = {
  id: true,
  enrollment: true,
  email: true,
  name: true,
  role: true,
  classroomId: true,
  active: true,
  activatedAt: true,
  createdAt: true,
  classroom: { select: { id: true, name: true, code: true, color: true } },
} as const;

const STUDENT_ROLES: UserRole[] = [
  UserRole.ALUNO,
  UserRole.MONITORIA_GERAL,
  UserRole.LIDER_MONITORIA,
];

const CLASSROOM_ROLES: UserRole[] = [...STUDENT_ROLES, UserRole.REPRESENTANTE];

@Injectable()
export class UsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly live: LiveGateway,
  ) {}

  async listStudents(classroomId: string, actor: AuthorizedUser) {
    if (
      actor.role === UserRole.REPRESENTANTE &&
      actor.classroomId !== classroomId
    ) {
      throw new ForbiddenException(
        "Representante só pode consultar sua própria sala",
      );
    }
    return this.prisma.user.findMany({
      where: {
        classroomId,
        role: { in: STUDENT_ROLES },
        active: true,
      },
      select: SAFE_USER_SELECT,
      orderBy: { name: "asc" },
    });
  }

  listAll() {
    return this.prisma.user.findMany({
      select: SAFE_USER_SELECT,
      orderBy: [{ role: "asc" }, { name: "asc" }],
    });
  }

  async monitoringTeam(withCandidates = true) {
    const candidates = await this.prisma.user.findMany({
      where: {
        active: true,
        birthDate: { not: null },
        classroomId: { not: null },
        role: {
          in: withCandidates
            ? STUDENT_ROLES
            : [UserRole.LIDER_MONITORIA, UserRole.MONITORIA_GERAL],
        },
      },
      select: SAFE_USER_SELECT,
      orderBy: [{ classroom: { baseOrder: "asc" } }, { name: "asc" }],
    });
    return {
      leader:
        candidates.find(
          (candidate) => candidate.role === UserRole.LIDER_MONITORIA,
        ) ?? null,
      monitors: candidates.filter(
        (candidate) => candidate.role === UserRole.MONITORIA_GERAL,
      ),
      ...(withCandidates ? { candidates } : {}),
    };
  }

  async assignMonitoringTeam(dto: AssignMonitoringTeamDto, actorId: string) {
    const selectedIds = [dto.leaderId, ...dto.monitorIds];
    if (new Set(selectedIds).size !== 4) {
      throw new BadRequestException(
        "Escolha quatro alunos diferentes para a equipe",
      );
    }
    const selected = await this.prisma.user.findMany({
      where: {
        id: { in: selectedIds },
        active: true,
        birthDate: { not: null },
        classroomId: { not: null },
        role: { in: STUDENT_ROLES },
      },
      select: SAFE_USER_SELECT,
    });
    if (selected.length !== 4) {
      throw new BadRequestException(
        "A liderança e os três monitores precisam ser alunos ativos",
      );
    }
    const before = await this.prisma.user.findMany({
      where: {
        role: { in: [UserRole.LIDER_MONITORIA, UserRole.MONITORIA_GERAL] },
        active: true,
      },
      select: SAFE_USER_SELECT,
    });

    await this.prisma.$transaction(async (tx) => {
      await tx.user.updateMany({
        where: {
          role: {
            in: [UserRole.LIDER_MONITORIA, UserRole.MONITORIA_GERAL],
          },
        },
        data: { role: UserRole.ALUNO },
      });
      await tx.user.update({
        where: { id: dto.leaderId },
        data: { role: UserRole.LIDER_MONITORIA },
      });
      await tx.user.updateMany({
        where: { id: { in: dto.monitorIds } },
        data: { role: UserRole.MONITORIA_GERAL },
      });
    });
    const after = await this.monitoringTeam();
    await this.audit.record({
      actorId,
      action: "MONITORING_TEAM_ASSIGNED",
      entityType: "MonitoringTeam",
      before,
      after: { leader: after.leader, monitors: after.monitors },
    });
    return after;
  }

  async create(dto: CreateUserDto, actorId: string) {
    if (dto.role === UserRole.REPRESENTANTE) {
      throw new BadRequestException(
        "Os acessos compartilhados de representante são gerados por turma",
      );
    }
    this.validateRoleClassroom(dto.role, dto.classroomId ?? null);
    await this.assertSingleMonitorLeader(dto.role);
    const user = await this.prisma.user.create({
      data: {
        enrollment: dto.enrollment.trim(),
        name: dto.name.trim(),
        passwordHash: await hash(dto.password, 12),
        activatedAt: new Date(),
        role: dto.role,
        classroomId: dto.classroomId,
      },
      select: SAFE_USER_SELECT,
    });
    await this.audit.record({
      actorId,
      action: "USER_CREATED",
      entityType: "User",
      entityId: user.id,
      after: user,
    });
    return user;
  }

  async update(id: string, dto: UpdateUserDto, actorId: string) {
    const before = await this.prisma.user.findUnique({
      where: { id },
      select: SAFE_USER_SELECT,
    });
    if (!before) throw new NotFoundException("Usuário não encontrado");
    const { password, ...fields } = dto;
    const nextRole = dto.role ?? before.role;
    const nextClassroomId =
      dto.classroomId === undefined ? before.classroomId : dto.classroomId;
    this.validateRoleClassroom(nextRole, nextClassroomId);
    if (
      nextRole === UserRole.REPRESENTANTE &&
      before.role !== UserRole.REPRESENTANTE
    ) {
      throw new BadRequestException(
        "O acesso de representante é uma conta compartilhada da turma",
      );
    }
    if (
      before.role === UserRole.REPRESENTANTE &&
      dto.role !== undefined &&
      dto.role !== UserRole.REPRESENTANTE
    ) {
      throw new BadRequestException(
        "O acesso compartilhado de representante não pode mudar de papel",
      );
    }
    await this.assertSingleMonitorLeader(nextRole, id);
    const user = await this.prisma.user.update({
      where: { id },
      data: {
        ...fields,
        ...(password
          ? { passwordHash: await hash(password, 12), activatedAt: new Date() }
          : {}),
      },
      select: SAFE_USER_SELECT,
    });
    await this.audit.record({
      actorId,
      action: "USER_UPDATED",
      entityType: "User",
      entityId: id,
      before,
      after: user,
    });
    if (!user.active) this.live.disconnectUser(id);
    return user;
  }

  private validateRoleClassroom(
    role: UserRole,
    classroomId: string | null,
  ): void {
    const isClassroomProfile = CLASSROOM_ROLES.includes(role);
    if (isClassroomProfile && !classroomId) {
      throw new BadRequestException(
        "Alunos, representantes e integrantes da monitoria precisam estar vinculados a uma sala",
      );
    }
    if (!isClassroomProfile && classroomId) {
      throw new BadRequestException(
        "O perfil da gestão não pertence a uma sala",
      );
    }
  }

  private async assertSingleMonitorLeader(
    role: UserRole,
    exceptUserId?: string,
  ): Promise<void> {
    if (role !== UserRole.LIDER_MONITORIA) return;
    const existing = await this.prisma.user.count({
      where: {
        role: UserRole.LIDER_MONITORIA,
        active: true,
        ...(exceptUserId ? { id: { not: exceptUserId } } : {}),
      },
    });
    if (existing > 0) {
      throw new BadRequestException(
        "Já existe um login ativo para a liderança da monitoria",
      );
    }
  }
}
