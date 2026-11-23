import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { MenuStatus } from "@prisma/client";
import { mkdir, writeFile } from "node:fs/promises";
import { extname, join, resolve } from "node:path";
import { randomUUID } from "node:crypto";
import { AuditService } from "../audit/audit.service";
import {
  dateInTimeZone,
  parseDateOnly,
  weekStartFor,
} from "../common/date/date.utils";
import { PrismaService } from "../prisma/prisma.service";
import { UpdateMenuDto } from "./dto/update-menu.dto";
import { UpsertMenuDto } from "./dto/upsert-menu.dto";

@Injectable()
export class MenusService {
  private readonly uploadRoot: string;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
    private readonly audit: AuditService,
  ) {
    this.uploadRoot = resolve(this.config.get<string>("UPLOAD_DIR", "uploads"));
  }

  list() {
    return this.prisma.weeklyMenu.findMany({ orderBy: { weekStart: "desc" } });
  }

  async current(now = new Date()) {
    const timeZone = this.config.get<string>(
      "SCHOOL_TIMEZONE",
      "America/Sao_Paulo",
    );
    const localDate = dateInTimeZone(now, timeZone);
    const weekStart = weekStartFor(parseDateOnly(localDate));
    return this.prisma.weeklyMenu.findUnique({ where: { weekStart } });
  }

  async upsert(
    dto: UpsertMenuDto,
    file: Express.Multer.File | undefined,
    actorId: string,
  ) {
    const weekStart = weekStartFor(parseDateOnly(dto.weekStart, "weekStart"));
    const before = await this.prisma.weeklyMenu.findUnique({
      where: { weekStart },
    });
    if (!file && !before?.imageUrl) {
      throw new BadRequestException("Envie uma imagem do cardápio");
    }

    const imageUrl = file ? await this.saveImage(file) : before?.imageUrl;
    const status = dto.status ?? MenuStatus.PUBLICADO;
    const menu = await this.prisma.weeklyMenu.upsert({
      where: { weekStart },
      create: {
        weekStart,
        imageUrl,
        note: dto.note?.trim(),
        status,
        createdById: actorId,
        updatedById: actorId,
      },
      update: {
        imageUrl,
        note: dto.note?.trim(),
        status,
        updatedById: actorId,
      },
    });
    await this.audit.record({
      actorId,
      action: before ? "MENU_UPDATED" : "MENU_CREATED",
      entityType: "WeeklyMenu",
      entityId: menu.id,
      before,
      after: menu,
    });
    return menu;
  }

  async update(id: string, dto: UpdateMenuDto, actorId: string) {
    const before = await this.prisma.weeklyMenu.findUnique({ where: { id } });
    if (!before) throw new NotFoundException("Cardápio não encontrado");
    const menu = await this.prisma.weeklyMenu.update({
      where: { id },
      data: { ...dto, note: dto.note?.trim(), updatedById: actorId },
    });
    await this.audit.record({
      actorId,
      action: "MENU_UPDATED",
      entityType: "WeeklyMenu",
      entityId: id,
      before,
      after: menu,
    });
    return menu;
  }

  private async saveImage(file: Express.Multer.File): Promise<string> {
    if (!this.hasValidImageSignature(file.buffer, file.mimetype)) {
      throw new BadRequestException(
        "O conteúdo do arquivo não corresponde a uma imagem válida",
      );
    }
    const menuDirectory = join(this.uploadRoot, "menus");
    await mkdir(menuDirectory, { recursive: true });
    const extensions: Record<string, string> = {
      "image/jpeg": ".jpg",
      "image/png": ".png",
      "image/webp": ".webp",
    };
    const extension =
      extensions[file.mimetype] ?? extname(file.originalname).toLowerCase();
    const fileName = `${randomUUID()}${extension}`;
    await writeFile(join(menuDirectory, fileName), file.buffer, { flag: "wx" });
    return `/uploads/menus/${fileName}`;
  }

  private hasValidImageSignature(buffer: Buffer, mimetype: string): boolean {
    if (mimetype === "image/jpeg") {
      return (
        buffer.length >= 3 &&
        buffer[0] === 0xff &&
        buffer[1] === 0xd8 &&
        buffer[2] === 0xff
      );
    }
    if (mimetype === "image/png") {
      const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
      return signature.every((byte, index) => buffer[index] === byte);
    }
    if (mimetype === "image/webp") {
      return (
        buffer.length >= 12 &&
        buffer.subarray(0, 4).toString("ascii") === "RIFF" &&
        buffer.subarray(8, 12).toString("ascii") === "WEBP"
      );
    }
    return false;
  }
}
