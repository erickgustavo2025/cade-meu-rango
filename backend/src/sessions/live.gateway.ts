import { JwtService } from "@nestjs/jwt";
import {
  OnGatewayConnection,
  WebSocketGateway,
  WebSocketServer,
} from "@nestjs/websockets";
import { Server, Socket } from "socket.io";
import { PrismaService } from "../prisma/prisma.service";

interface LiveTokenPayload {
  sub: string;
  role: string;
}

@WebSocketGateway({
  namespace: "/live",
  cors: { origin: true, credentials: false },
  transports: ["websocket", "polling"],
})
export class LiveGateway implements OnGatewayConnection {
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
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
        select: { active: true, classroomId: true, role: true },
      });
      if (!user?.active) throw new Error("inactive");
      await client.join(`role:${user.role}`);
      if (user.classroomId) await client.join(`classroom:${user.classroomId}`);
    } catch {
      client.disconnect(true);
    }
  }

  sessionUpdated(sessionId: string): void {
    this.server.emit("session.updated", {
      sessionId,
      at: new Date().toISOString(),
    });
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
