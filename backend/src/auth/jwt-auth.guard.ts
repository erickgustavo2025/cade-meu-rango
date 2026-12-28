import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import { Reflector } from "@nestjs/core";
import { Request } from "express";
import { IS_PUBLIC_KEY } from "../common/decorators/public.decorator";
import { AuthorizedUser } from "../common/types/authorized-user";
import { PrismaService } from "../prisma/prisma.service";

interface TokenPayload {
  sub: string;
  enrollment: string;
  role: string;
  purpose?: "ACCESS" | "ACCOUNT_SETUP";
}

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwt: JwtService,
    private readonly prisma: PrismaService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    const request = context.switchToHttp().getRequest<Request>();
    const token = this.extractToken(request);
    if (!token) throw new UnauthorizedException("Token não informado");

    let payload: TokenPayload;
    try {
      payload = await this.jwt.verifyAsync<TokenPayload>(token, {
        issuer: "cade-meu-rango-api",
        audience: "cade-meu-rango-app",
      });
    } catch {
      throw new UnauthorizedException("Token inválido ou expirado");
    }
    if (payload.purpose === "ACCOUNT_SETUP") {
      throw new UnauthorizedException(
        "Token de primeiro acesso não é uma sessão",
      );
    }
    // Fora do try de propósito: banco fora do ar não é sessão vencida, e o
    // aplicativo apaga o login guardado quando recebe 401.
    const user = await this.prisma.user.findUnique({
      where: { id: payload.sub },
      select: {
        id: true,
        enrollment: true,
        email: true,
        name: true,
        role: true,
        classroomId: true,
        active: true,
        classroom: {
          select: {
            id: true,
            name: true,
            code: true,
            color: true,
            logoUrl: true,
          },
        },
      },
    });
    if (!user?.active) throw new UnauthorizedException("Usuário inativo");
    const authorizedUser: AuthorizedUser = {
      id: user.id,
      enrollment: user.enrollment,
      email: user.email,
      name: user.name,
      role: user.role,
      classroomId: user.classroomId,
      classroom: user.classroom,
    };
    (request as Request & { user: AuthorizedUser }).user = authorizedUser;
    return true;
  }

  private extractToken(request: Request): string | undefined {
    const [type, token] = request.headers.authorization?.split(" ") ?? [];
    return type === "Bearer" ? token : undefined;
  }
}
