import { UserRole } from "@prisma/client";
import {
  IsEnum,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
} from "class-validator";

export class CreateUserDto {
  @IsString()
  @Length(3, 30)
  @Matches(/^[A-Za-z0-9._-]+$/)
  enrollment!: string;

  @IsString()
  @Length(3, 160)
  name!: string;

  @IsString()
  @Length(8, 128)
  password!: string;

  @IsEnum(UserRole)
  role!: UserRole;

  @IsOptional()
  @IsUUID()
  classroomId?: string;
}
