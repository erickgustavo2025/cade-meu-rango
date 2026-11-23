import { MealSessionStatus } from "@prisma/client";
import {
  IsBoolean,
  IsDateString,
  IsEnum,
  IsInt,
  IsISO8601,
  IsOptional,
  Max,
  Min,
} from "class-validator";

export class CreateSessionDto {
  @IsDateString({ strict: true })
  date!: string;

  @IsOptional()
  @IsISO8601()
  countingOpensAt?: string;

  @IsISO8601()
  firstReleaseAt!: string;

  @IsInt()
  @Min(10)
  @Max(3600)
  defaultIntervalSeconds: number = 30;

  @IsOptional()
  @IsBoolean()
  automaticRelease?: boolean;

  @IsOptional()
  @IsEnum(MealSessionStatus)
  status?: MealSessionStatus;
}
