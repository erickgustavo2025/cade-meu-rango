import { Module } from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { JwtModule } from "@nestjs/jwt";
import type { SignOptions } from "jsonwebtoken";
import { AuthController } from "./auth.controller";
import { AuthService } from "./auth.service";
import { LoginAttempts } from "./login-attempts";

@Module({
  imports: [
    JwtModule.registerAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        secret: config.getOrThrow<string>("JWT_SECRET"),
        signOptions: {
          expiresIn: config.get<string>(
            "JWT_EXPIRES_IN",
            "8h",
          ) as SignOptions["expiresIn"],
          issuer: "cade-meu-rango-api",
          audience: "cade-meu-rango-app",
        },
      }),
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, LoginAttempts],
  exports: [JwtModule],
})
export class AuthModule {}
