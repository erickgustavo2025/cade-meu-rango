import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { MealSessionStatus, ReleaseSource } from "@prisma/client";
import { createHash } from "node:crypto";
import { AuditService } from "../audit/audit.service";
import { addSeconds, parseDateOnly } from "../common/date/date.utils";
import { PrismaService } from "../prisma/prisma.service";
import { LiveGateway } from "../sessions/live.gateway";
import { CreatePunishmentDto } from "./dto/create-punishment.dto";

@Injectable()
export class PunishmentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly live: LiveGateway,
  ) {}

  list() {
    return this.prisma.classPunishment.findMany({
      include: {
        classroom: {
          select: { id: true, name: true, code: true, color: true },
        },
        createdBy: { select: { id: true, name: true } },
      },
      orderBy: [{ startsOn: "desc" }, { createdAt: "desc" }],
    });
  }

  async create(dto: CreatePunishmentDto, actorId: string) {
    const startsOn = parseDateOnly(dto.startsOn, "startsOn");
    const endsOn = parseDateOnly(dto.endsOn, "endsOn");
    if (endsOn < startsOn) {
      throw new BadRequestException(
        "A data final deve ser igual ou posterior à inicial",
      );
    }
    const classroom = await this.prisma.classroom.findUnique({
      where: { id: dto.classroomId },
    });
    if (!classroom) throw new NotFoundException("Sala não encontrada");

    const punishment = await this.prisma.classPunishment.create({
      data: {
        classroomId: dto.classroomId,
        startsOn,
        endsOn,
        reason: dto.reason.trim(),
        createdById: actorId,
      },
      include: { classroom: true },
    });
    await this.audit.record({
      actorId,
      action: "PUNISHMENT_CREATED",
      entityType: "ClassPunishment",
      entityId: punishment.id,
      after: punishment,
    });
    await this.rebuildEditableSessions(startsOn, endsOn, actorId);
    return punishment;
  }

  async cancel(id: string, actorId: string) {
    const before = await this.prisma.classPunishment.findUnique({
      where: { id },
    });
    if (!before) throw new NotFoundException("Punição não encontrada");
    if (before.canceledAt)
      throw new BadRequestException("Punição já cancelada");
    const punishment = await this.prisma.classPunishment.update({
      where: { id },
      data: { canceledAt: new Date(), canceledById: actorId },
      include: { classroom: true },
    });
    await this.audit.record({
      actorId,
      action: "PUNISHMENT_CANCELED",
      entityType: "ClassPunishment",
      entityId: id,
      before,
      after: punishment,
    });
    await this.rebuildEditableSessions(before.startsOn, before.endsOn, actorId);
    return punishment;
  }

  private async rebuildEditableSessions(
    startsOn: Date,
    endsOn: Date,
    actorId: string,
  ): Promise<void> {
    const sessions = await this.prisma.mealSession.findMany({
      where: {
        date: { gte: startsOn, lte: endsOn },
        status: {
          in: [MealSessionStatus.RASCUNHO, MealSessionStatus.PUBLICADA],
        },
      },
      include: { releases: true },
    });

    for (const session of sessions) {
      const activePunishments = await this.prisma.classPunishment.findMany({
        where: {
          startsOn: { lte: session.date },
          endsOn: { gte: session.date },
          canceledAt: null,
        },
        select: { classroomId: true },
      });
      const punishedIds = new Set(
        activePunishments.map((item) => item.classroomId),
      );
      const baseOrder = [...session.releases].sort(
        (a, b) => a.basePosition - b.basePosition,
      );
      const regular = baseOrder.filter(
        (release) => !punishedIds.has(release.classroomId),
      );
      const punished = baseOrder
        .filter((release) => punishedIds.has(release.classroomId))
        .sort((a, b) => {
          const left = createHash("sha256")
            .update(`${session.date.toISOString()}:${a.classroomId}`)
            .digest("hex");
          const right = createHash("sha256")
            .update(`${session.date.toISOString()}:${b.classroomId}`)
            .digest("hex");
          return left.localeCompare(right);
        });
      const effectiveOrder = [...regular, ...punished];

      await this.prisma.$transaction(async (tx) => {
        for (const [index, release] of effectiveOrder.entries()) {
          await tx.classRelease.update({
            where: { id: release.id },
            data: { effectivePosition: 20_000 + index },
          });
        }
        let scheduledAt = session.firstReleaseAt;
        for (const [index, release] of effectiveOrder.entries()) {
          await tx.classRelease.update({
            where: { id: release.id },
            data: {
              effectivePosition: index + 1,
              scheduledAt,
              source: punishedIds.has(release.classroomId)
                ? ReleaseSource.PUNICAO
                : release.source === ReleaseSource.PUNICAO
                  ? ReleaseSource.RODIZIO
                  : release.source,
              updatedById: actorId,
            },
          });
          scheduledAt = addSeconds(scheduledAt, release.intervalAfterSeconds);
        }
      });
      this.live.sessionUpdated(session.id);
    }
  }
}
