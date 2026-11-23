import { Type } from "class-transformer";
import {
  ArrayMinSize,
  IsArray,
  IsInt,
  IsUUID,
  Max,
  Min,
  ValidateNested,
} from "class-validator";

export class ReleaseIntervalDto {
  @IsUUID()
  classroomId!: string;

  @IsInt()
  @Min(10)
  @Max(3600)
  intervalAfterSeconds!: number;
}

export class UpdateIntervalsDto {
  @IsArray()
  @ArrayMinSize(1)
  @ValidateNested({ each: true })
  @Type(() => ReleaseIntervalDto)
  releases!: ReleaseIntervalDto[];
}
