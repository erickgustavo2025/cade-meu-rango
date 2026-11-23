import {
  IsBoolean,
  IsInt,
  IsISO8601,
  IsOptional,
  Max,
  Min,
} from "class-validator";

export class UpdateSessionSettingsDto {
  @IsOptional()
  @IsISO8601()
  countingOpensAt?: string;

  @IsOptional()
  @IsISO8601()
  firstReleaseAt?: string;

  @IsOptional()
  @IsInt()
  @Min(10)
  @Max(3600)
  defaultIntervalSeconds?: number;

  @IsOptional()
  @IsBoolean()
  automaticRelease?: boolean;
}
