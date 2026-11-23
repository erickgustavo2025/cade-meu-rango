import {
  IsBoolean,
  IsHexColor,
  IsOptional,
  IsString,
  Length,
} from "class-validator";

export class UpdateClassroomDto {
  @IsOptional()
  @IsString()
  @Length(2, 100)
  name?: string;

  @IsOptional()
  @IsHexColor()
  color?: string;

  @IsOptional()
  @IsBoolean()
  active?: boolean;
}
