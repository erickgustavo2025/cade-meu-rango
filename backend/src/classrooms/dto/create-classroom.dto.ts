import {
  IsHexColor,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Min,
} from "class-validator";

export class CreateClassroomDto {
  @IsString()
  @Length(2, 100)
  name!: string;

  @IsString()
  @Length(2, 30)
  code!: string;

  @IsOptional()
  @IsHexColor()
  color?: string;

  @IsInt()
  @Min(1)
  baseOrder!: number;
}
