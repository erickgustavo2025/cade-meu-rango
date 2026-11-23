import { Module } from "@nestjs/common";
import { AuthModule } from "../auth/auth.module";
import { LiveGateway } from "./live.gateway";
import { SessionsController } from "./sessions.controller";
import { SessionsService } from "./sessions.service";

@Module({
  imports: [AuthModule],
  controllers: [SessionsController],
  providers: [SessionsService, LiveGateway],
  exports: [LiveGateway],
})
export class SessionsModule {}
