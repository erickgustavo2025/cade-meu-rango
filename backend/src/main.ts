import { BadRequestException, ValidationPipe } from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { NestFactory } from "@nestjs/core";
import { NestExpressApplication } from "@nestjs/platform-express";
import rateLimit from "express-rate-limit";
import helmet from "helmet";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";
import { AppModule } from "./app.module";

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  const config = app.get(ConfigService);
  const uploadDir = resolve(config.get<string>("UPLOAD_DIR", "uploads"));
  mkdirSync(uploadDir, { recursive: true });

  app.setGlobalPrefix("api");
  app.use(helmet({ crossOriginResourcePolicy: { policy: "cross-origin" } }));
  app.use(
    [
      "/api/auth/login",
      "/api/auth/first-access",
      "/api/auth/complete-registration",
    ],
    rateLimit({
      windowMs: 15 * 60_000,
      limit: 20,
      standardHeaders: "draft-8",
      legacyHeaders: false,
      message: {
        statusCode: 429,
        message: "Muitas tentativas. Aguarde antes de tentar novamente.",
      },
    }),
  );
  app.use(
    rateLimit({
      windowMs: 60_000,
      limit: 180,
      standardHeaders: "draft-8",
      legacyHeaders: false,
    }),
  );
  app.useGlobalPipes(
    new ValidationPipe({
      exceptionFactory: () =>
        new BadRequestException(
          "Dados inválidos. Revise os campos e tente novamente.",
        ),
      transform: true,
      whitelist: true,
      forbidNonWhitelisted: true,
      transformOptions: { enableImplicitConversion: true },
    }),
  );

  const configuredOrigins = config.get<string>("CORS_ORIGINS", "*");
  app.enableCors({
    origin:
      configuredOrigins === "*"
        ? true
        : configuredOrigins.split(",").map((origin) => origin.trim()),
    credentials: configuredOrigins !== "*",
  });
  app.useStaticAssets(uploadDir, { prefix: "/uploads/" });
  app.enableShutdownHooks();

  await app.listen(config.get<number>("PORT", 3000), "0.0.0.0");
}

void bootstrap();
