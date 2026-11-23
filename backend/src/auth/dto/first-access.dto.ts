import { IsDateString, IsString, Length, Matches } from "class-validator";

export class FirstAccessDto {
  @IsString()
  @Length(3, 30)
  @Matches(/^[A-Za-z0-9._-]+$/)
  enrollment!: string;

  @IsDateString({ strict: true })
  birthDate!: string;
}
