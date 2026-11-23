import { IsDateString, IsString, IsUUID, Length } from "class-validator";

export class CreatePunishmentDto {
  @IsUUID()
  classroomId!: string;

  @IsDateString({ strict: true })
  startsOn!: string;

  @IsDateString({ strict: true })
  endsOn!: string;

  @IsString()
  @Length(3, 500)
  reason!: string;
}
