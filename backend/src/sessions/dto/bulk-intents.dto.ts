import { Type } from "class-transformer";
import { MealIntentStatus } from "@prisma/client";
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsEnum,
  IsUUID,
  ValidateNested,
} from "class-validator";

export class StudentIntentDto {
  @IsUUID()
  studentId!: string;

  @IsEnum(MealIntentStatus)
  status!: MealIntentStatus;
}

export class BulkIntentsDto {
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => StudentIntentDto)
  intents!: StudentIntentDto[];
}
