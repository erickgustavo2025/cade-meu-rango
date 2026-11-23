import { Injectable, NotFoundException } from "@nestjs/common";
import { AuditService } from "../audit/audit.service";
import { PrismaService } from "../prisma/prisma.service";
import { CreateClassroomDto } from "./dto/create-classroom.dto";
import { UpdateClassroomDto } from "./dto/update-classroom.dto";

@Injectable()
export class ClassroomsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
  ) {}

  list(includeInactive = false) {
    return this.prisma.classroom.findMany({
      where: includeInactive ? {} : { active: true },
      orderBy: { baseOrder: "asc" },
    });
  }

  async create(dto: CreateClassroomDto, actorId: string) {
    const classroom = await this.prisma.classroom.create({
      data: { ...dto, code: dto.code.trim().toUpperCase() },
    });
    await this.audit.record({
      actorId,
      action: "CLASSROOM_CREATED",
      entityType: "Classroom",
      entityId: classroom.id,
      after: classroom,
    });
    return classroom;
  }

  async update(id: string, dto: UpdateClassroomDto, actorId: string) {
    const before = await this.prisma.classroom.findUnique({ where: { id } });
    if (!before) throw new NotFoundException("Sala não encontrada");
    const classroom = await this.prisma.classroom.update({
      where: { id },
      data: dto,
    });
    await this.audit.record({
      actorId,
      action: "CLASSROOM_UPDATED",
      entityType: "Classroom",
      entityId: id,
      before,
      after: classroom,
    });
    return classroom;
  }
}
