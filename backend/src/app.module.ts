import { Module } from "@nestjs/common";
import { ConfigModule } from "@nestjs/config";
import { APP_FILTER, APP_GUARD } from "@nestjs/core";
import { ScheduleModule } from "@nestjs/schedule";
import { AppReleasesModule } from "./app-releases/app-releases.module";
import { AuditModule } from "./audit/audit.module";
import { AuthModule } from "./auth/auth.module";
import { JwtAuthGuard } from "./auth/jwt-auth.guard";
import { RolesGuard } from "./auth/roles.guard";
import { ClassroomsModule } from "./classrooms/classrooms.module";
import { PrismaExceptionFilter } from "./common/filters/prisma-exception.filter";
import { validateEnvironment } from "./config/env.validation";
import { HealthController } from "./health/health.controller";
import { MenusModule } from "./menus/menus.module";
import { PrismaModule } from "./prisma/prisma.module";
import { PunishmentsModule } from "./punishments/punishments.module";
import { SessionsModule } from "./sessions/sessions.module";
import { UsersModule } from "./users/users.module";

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      cache: true,
      validate: validateEnvironment,
    }),
    ScheduleModule.forRoot(),
    PrismaModule,
    AuditModule,
    AuthModule,
    ClassroomsModule,
    UsersModule,
    MenusModule,
    PunishmentsModule,
    SessionsModule,
    AppReleasesModule,
  ],
  controllers: [HealthController],
  providers: [
    { provide: APP_FILTER, useClass: PrismaExceptionFilter },
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
  ],
})
export class AppModule {}
