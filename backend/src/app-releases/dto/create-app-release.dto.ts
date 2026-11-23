import { Type } from "class-transformer";
import { Platform } from "@prisma/client";
import {
  IsEnum,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Matches,
  Max,
  Min,
} from "class-validator";

export class CreateAppReleaseDto {
  @IsOptional()
  @IsEnum(Platform)
  platform?: Platform;

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  versionCode!: number;

  @IsString()
  @Length(1, 30)
  @Matches(/^[0-9]+(?:\.[0-9]+){1,3}(?:[-+][A-Za-z0-9.-]+)?$/)
  versionName!: string;

  @Type(() => Number)
  @IsInt()
  @Min(1)
  minimumSupportedVersion!: number;

  @IsString()
  @Length(8, 2000)
  downloadUrl!: string;

  @IsOptional()
  @Matches(/^[a-fA-F0-9]{64}$/)
  sha256?: string;

  @IsString()
  @Length(1, 5000)
  releaseNotes!: string;
}
