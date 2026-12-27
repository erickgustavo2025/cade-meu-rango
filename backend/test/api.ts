import { JwtService } from "@nestjs/jwt";
import { NestExpressApplication } from "@nestjs/platform-express";
import { Test } from "@nestjs/testing";
import type { User } from "@prisma/client";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { AddressInfo } from "node:net";
import { isLocalDatabase } from "../prisma/seed-passwords";

export interface Reply {
  status: number;
  // As respostas são conferidas campo a campo em cada teste.
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  body: any;
}

/** Sobe a API de verdade em uma porta livre, sempre em banco de teste. */
export async function startApi() {
  if (!isLocalDatabase(process.env)) {
    throw new Error("Os testes só rodam com DATABASE_URL da própria máquina");
  }
  process.env.JWT_SECRET = "chave-de-teste-com-mais-de-32-caracteres";
  process.env.UPLOAD_DIR = mkdtempSync(join(tmpdir(), "rango-"));
  const { AppModule } = await import("../src/app.module");
  const { configureApp } = await import("../src/app.setup");
  const { PrismaService } = await import("../src/prisma/prisma.service");
  const module = await Test.createTestingModule({
    imports: [AppModule],
  }).compile();
  const app = module.createNestApplication<NestExpressApplication>();
  configureApp(app);
  await app.listen(0, "127.0.0.1");
  const { port } = app.getHttpServer().address() as AddressInfo;
  const url = `http://127.0.0.1:${port}`;
  const jwt = app.get(JwtService, { strict: false });

  return {
    app,
    url,
    prisma: app.get(PrismaService),
    uploads: process.env.UPLOAD_DIR,
    tokenOf: (user: Pick<User, "id">, purpose = "ACCESS") =>
      jwt.sign({ sub: user.id, purpose }),
    async call(
      method: string,
      path: string,
      token?: string,
      body?: unknown,
    ): Promise<Reply> {
      const form = body instanceof FormData;
      const response = await fetch(`${url}/api${path}`, {
        method,
        headers: {
          ...(token ? { authorization: `Bearer ${token}` } : {}),
          ...(body && !form ? { "content-type": "application/json" } : {}),
        },
        body: form ? body : body ? JSON.stringify(body) : undefined,
      });
      const text = await response.text();
      return {
        status: response.status,
        body: text ? (JSON.parse(text) as unknown) : null,
      };
    },
  };
}

export type Api = Awaited<ReturnType<typeof startApi>>;

export function today(): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: process.env.SCHOOL_TIMEZONE ?? "America/Sao_Paulo",
  }).format(new Date());
}

/** Cria o almoço de hoje já aberto, para o teste não depender da hora. */
export async function openToday(api: Api, token: string) {
  await api.prisma.mealSession.deleteMany({
    where: { date: new Date(`${today()}T00:00:00.000Z`) },
  });
  const reply = await api.call("POST", "/sessions", token, {
    date: today(),
    countingOpensAt: `${today()}T00:00:00-03:00`,
    firstReleaseAt: `${today()}T00:00:00-03:00`,
    defaultIntervalSeconds: 30,
    automaticRelease: false,
  });
  if (reply.status !== 201) throw new Error(JSON.stringify(reply.body));
  return reply.body as {
    id: string;
    releases: Array<{ classroomId: string; effectivePosition: number }>;
  };
}
