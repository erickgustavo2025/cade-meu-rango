import { Logger, OnModuleDestroy } from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import {
  OnGatewayConnection,
  WebSocketGateway,
  WebSocketServer,
} from "@nestjs/websockets";
import { Server, Socket } from "socket.io";
import { PrismaService } from "../prisma/prisma.service";
import { SESSION_INCLUDE } from "./session-include";

const ANSWERS_DELAY_MS = 3_000;

interface LiveTokenPayload {
  sub: string;
  role: string;
  purpose?: "ACCESS" | "ACCOUNT_SETUP";
}

@WebSocketGateway({
  namespace: "/live",
  cors: { origin: true, credentials: false },
  transports: ["websocket", "polling"],
})
export class LiveGateway implements OnGatewayConnection, OnModuleDestroy {
  private readonly logger = new Logger(LiveGateway.name);
  private readonly answers = new Map<
    string,
    { classroomIds: Set<string>; timer: NodeJS.Timeout }
  >();
  private readonly broadcasting = new Map<string, { again: boolean }>();

  @WebSocketServer()
  private readonly server!: Server;

  constructor(
    private readonly jwt: JwtService,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket): Promise<void> {
    const authToken = client.handshake.auth?.token;
    const header = client.handshake.headers.authorization;
    const token =
      typeof authToken === "string"
        ? authToken
        : typeof header === "string" && header.startsWith("Bearer ")
          ? header.slice(7)
          : undefined;
    if (!token) {
      client.disconnect(true);
      return;
    }

    try {
      const payload = await this.jwt.verifyAsync<LiveTokenPayload>(token, {
        issuer: "cade-meu-rango-api",
        audience: "cade-meu-rango-app",
      });
      // O acesso temporário do primeiro cadastro serve só para criar a senha.
      if (payload.purpose === "ACCOUNT_SETUP") throw new Error("setup");
      // Entra na sala da conta antes da consulta: se ela for desativada neste
      // instante, a desconexão também alcança este aparelho.
      await client.join(`conta:${payload.sub}`);
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
        select: { active: true, classroomId: true, role: true },
      });
      if (!user?.active) throw new Error("inactive");
      await client.join(`role:${user.role}`);
      if (user.classroomId) {
        await client.join(`classroom:${user.classroomId}`);
        if (user.role === "REPRESENTANTE") {
          await client.join(`representante:${user.classroomId}`);
        }
      }
    } catch {
      client.disconnect(true);
    }
  }

  onModuleDestroy(): void {
    for (const { timer } of this.answers.values()) clearTimeout(timer);
    this.answers.clear();
  }

  /** Conta desativada sai na hora, em todos os aparelhos. */
  disconnectUser(userId: string): void {
    this.server.in(`conta:${userId}`).disconnectSockets(true);
  }

  /** Mudou a fila: todo mundo recebe, já com os dados, sem precisar buscar. */
  sessionUpdated(sessionId: string): void {
    const running = this.broadcasting.get(sessionId);
    if (running) {
      running.again = true;
      return;
    }
    void this.broadcast(sessionId);
  }

  /** Mudou uma resposta: só a gestão e a representação da sala recebem. */
  answersChanged(
    sessionId: string,
    classroomIds: ReadonlyArray<string | null>,
  ): void {
    let entry = this.answers.get(sessionId);
    if (!entry) {
      const timer = setTimeout(
        () => this.sendAnswers(sessionId),
        ANSWERS_DELAY_MS,
      );
      entry = { classroomIds: new Set(), timer };
      this.answers.set(sessionId, entry);
    }
    for (const id of classroomIds) if (id) entry.classroomIds.add(id);
  }

  private sendAnswers(sessionId: string): void {
    const entry = this.answers.get(sessionId);
    this.answers.delete(sessionId);
    if (!entry) return;
    const rooms = [...entry.classroomIds].map((id) => `representante:${id}`);
    this.server.to(["role:GESTOR", ...rooms]).emit("session.updated", {
      sessionId,
      scope: "answers",
      at: new Date().toISOString(),
    });
  }

  private async broadcast(sessionId: string): Promise<void> {
    const state = { again: false };
    this.broadcasting.set(sessionId, state);
    try {
      do {
        state.again = false;
        const session = await this.prisma.mealSession.findUnique({
          where: { id: sessionId },
          include: SESSION_INCLUDE,
        });
        // Mudou durante a leitura: lê de novo e manda só a última versão.
        if (state.again) continue;
        this.server.emit("session.updated", {
          sessionId,
          scope: "session",
          session,
          at: new Date().toISOString(),
        });
      } while (state.again);
    } catch (error) {
      this.logger.error(`Aviso da sessão ${sessionId} não saiu`, error);
    } finally {
      this.broadcasting.delete(sessionId);
    }
  }

  classroomReleased(sessionId: string, classroomId: string): void {
    const payload = { sessionId, classroomId, at: new Date().toISOString() };
    this.server
      .to(`classroom:${classroomId}`)
      .emit("classroom.released", payload);
    this.server.to("role:GESTOR").emit("classroom.released", payload);
    this.server.to("role:COZINHA").emit("classroom.released", payload);
    this.server.to("role:FUNCIONARIO").emit("classroom.released", payload);
    this.server.to("role:MONITORIA_GERAL").emit("classroom.released", payload);
    this.server.to("role:LIDER_MONITORIA").emit("classroom.released", payload);
  }
}
