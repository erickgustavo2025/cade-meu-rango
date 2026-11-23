import { Module } from "@nestjs/common";
import { SessionsModule } from "../sessions/sessions.module";
import { PunishmentsController } from "./punishments.controller";
import { PunishmentsService } from "./punishments.service";

@Module({
  imports: [SessionsModule],
  controllers: [PunishmentsController],
  providers: [PunishmentsService],
})
export class PunishmentsModule {}
