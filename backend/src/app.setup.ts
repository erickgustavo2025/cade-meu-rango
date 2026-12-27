import { ValidationPipe } from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { JwtService } from "@nestjs/jwt";
import { NestExpressApplication } from "@nestjs/platform-express";
import rateLimit, { ipKeyGenerator } from "express-rate-limit";
import type { Request } from "express";
import helmet from "helmet";
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";

// 12 turmas de 45 alunos abrindo o app no mesmo minuto dão 540 aparelhos, e
// todos chegam com o mesmo endereço: o da escola.
const ANONYMOUS_PER_MINUTE = 1_500;
const LOGINS_PER_15_MINUTES = 1_500;
const PER_ACCOUNT_PER_MINUTE = 180;

export function configureApp(app: NestExpressApplication): void {
  const config = app.get(ConfigService);
  const jwt = app.get(JwtService, { strict: false });
  const uploadDir = resolve(config.get<string>("UPLOAD_DIR", "uploads"));
  mkdirSync(uploadDir, { recursive: true });

  app.set("trust proxy", config.get<number>("TRUST_PROXY_HOPS", 0));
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
      limit: LOGINS_PER_15_MINUTES,
      standardHeaders: "draft-8",
      legacyHeaders: false,
      message: {
        statusCode: 429,
        message: "Muitas tentativas. Aguarde antes de tentar novamente.",
      },
    }),
  );

  // Quem já entrou é contado pela conta; quem não entrou, pelo endereço.
  const accountOf = (request: Request): string | undefined => {
    const [type, token] = request.headers.authorization?.split(" ") ?? [];
    if (type !== "Bearer" || !token) return undefined;
    try {
      return jwt.verify<{ sub: string }>(token).sub;
    } catch {
      return undefined;
    }
  };
  app.use(
    rateLimit({
      windowMs: 60_000,
      limit: (request) =>
        accountOf(request) ? PER_ACCOUNT_PER_MINUTE : ANONYMOUS_PER_MINUTE,
      keyGenerator: (request) => {
        const account = accountOf(request);
        return account
          ? `conta:${account}`
          : `endereço:${ipKeyGenerator(request.ip ?? "")}`;
      },
      standardHeaders: "draft-8",
      legacyHeaders: false,
      message: {
        statusCode: 429,
        message: "Muitos pedidos seguidos. Aguarde um minuto.",
      },
    }),
  );

  app.useGlobalPipes(
    new ValidationPipe({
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
}
