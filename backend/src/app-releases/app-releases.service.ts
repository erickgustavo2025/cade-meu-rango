import { BadRequestException, Injectable } from "@nestjs/common";
import { Platform } from "@prisma/client";
import { AuditService } from "../audit/audit.service";
import { PrismaService } from "../prisma/prisma.service";
import { CheckUpdateDto } from "./dto/check-update.dto";
import { CreateAppReleaseDto } from "./dto/create-app-release.dto";

@Injectable()
export class AppReleasesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
  ) {}

  async check(dto: CheckUpdateDto) {
    const latest = await this.prisma.appRelease.findFirst({
      where: { platform: dto.platform, active: true },
      orderBy: { versionCode: "desc" },
      select: {
        platform: true,
        versionCode: true,
        versionName: true,
        minimumSupportedVersion: true,
        downloadUrl: true,
        sha256: true,
        releaseNotes: true,
        publishedAt: true,
      },
    });
    return {
      updateAvailable: Boolean(latest && latest.versionCode > dto.versionCode),
      required: Boolean(
        latest && dto.versionCode < latest.minimumSupportedVersion,
      ),
      currentVersionCode: dto.versionCode,
      latest,
    };
  }

  list() {
    return this.prisma.appRelease.findMany({
      orderBy: [{ platform: "asc" }, { versionCode: "desc" }],
    });
  }

  async create(dto: CreateAppReleaseDto, actorId: string) {
    if (dto.minimumSupportedVersion > dto.versionCode) {
      throw new BadRequestException(
        "A versão mínima não pode superar a versão publicada",
      );
    }
    let parsed: URL;
    try {
      parsed = new URL(dto.downloadUrl);
    } catch {
      throw new BadRequestException("URL de download inválida");
    }
    if (!["http:", "https:"].includes(parsed.protocol)) {
      throw new BadRequestException(
        "A URL de download deve usar HTTP ou HTTPS",
      );
    }
    const release = await this.prisma.appRelease.create({
      data: {
        platform: dto.platform ?? Platform.ANDROID,
        versionCode: dto.versionCode,
        versionName: dto.versionName.trim(),
        minimumSupportedVersion: dto.minimumSupportedVersion,
        downloadUrl: dto.downloadUrl,
        sha256: dto.sha256?.toLowerCase(),
        releaseNotes: dto.releaseNotes.trim(),
        createdById: actorId,
      },
    });
    await this.audit.record({
      actorId,
      action: "APP_RELEASE_CREATED",
      entityType: "AppRelease",
      entityId: release.id,
      after: release,
    });
    return release;
  }
}
