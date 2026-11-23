import { MealIntentStatus } from "@prisma/client";
import { IsEnum } from "class-validator";

export class SetIntentDto {
  @IsEnum(MealIntentStatus)
  status!: MealIntentStatus;
}
