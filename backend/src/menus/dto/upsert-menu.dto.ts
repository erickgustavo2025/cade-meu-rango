import { MenuStatus } from "@prisma/client";
import {
  IsDateString,
  IsEnum,
  IsOptional,
  IsString,
  Length,
} from "class-validator";

export class UpsertMenuDto {
  @IsDateString({ strict: true })
  weekStart!: string;

  @IsOptional()
  @IsString()
  @Length(0, 500)
  note?: string;

  @IsOptional()
  @IsEnum(MenuStatus)
  status?: MenuStatus;
}
