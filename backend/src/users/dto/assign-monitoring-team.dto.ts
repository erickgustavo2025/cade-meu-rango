import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsUUID,
} from "class-validator";

export class AssignMonitoringTeamDto {
  @IsUUID("4")
  leaderId!: string;

  @IsArray()
  @ArrayMinSize(3)
  @ArrayMaxSize(3)
  @ArrayUnique()
  @IsUUID("4", { each: true })
  monitorIds!: string[];
}
