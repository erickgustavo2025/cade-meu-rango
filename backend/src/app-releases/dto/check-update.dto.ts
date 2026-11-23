import { Type } from "class-transformer";
import { Platform } from "@prisma/client";
import { IsEnum, IsInt, Max, Min } from "class-validator";

export class CheckUpdateDto {
  @IsEnum(Platform)
  platform: Platform = Platform.ANDROID;

  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  versionCode!: number;
}
