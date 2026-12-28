import { UnauthorizedException, type ExecutionContext } from "@nestjs/common";
import type { Reflector } from "@nestjs/core";
import type { JwtService } from "@nestjs/jwt";
import type { PrismaService } from "../prisma/prisma.service";
import { JwtAuthGuard } from "./jwt-auth.guard";

const context = {
  getHandler: () => null,
  getClass: () => null,
  switchToHttp: () => ({
    getRequest: () => ({ headers: { authorization: "Bearer token" } }),
  }),
} as unknown as ExecutionContext;

function guard(verifyAsync: jest.Mock, findUnique: jest.Mock) {
  return new JwtAuthGuard(
    { getAllAndOverride: () => false } as unknown as Reflector,
    { verifyAsync } as unknown as JwtService,
    { user: { findUnique } } as unknown as PrismaService,
  );
}

describe("sessão do aplicativo", () => {
  const valido = jest.fn().mockResolvedValue({ sub: "1" });

  it("responde 401 para token vencido", async () => {
    const vencido = jest.fn().mockRejectedValue(new Error("jwt expired"));
    await expect(
      guard(vencido, jest.fn()).canActivate(context),
    ).rejects.toBeInstanceOf(UnauthorizedException);
  });

  it("responde 401 para conta desativada", async () => {
    const inativa = jest.fn().mockResolvedValue({ active: false });
    await expect(guard(valido, inativa).canActivate(context)).rejects.toThrow(
      "Usuário inativo",
    );
  });

  it("não chama de sessão vencida uma falha do banco", async () => {
    const fora = jest.fn().mockRejectedValue(new Error("banco fora do ar"));
    await expect(guard(valido, fora).canActivate(context)).rejects.toThrow(
      "banco fora do ar",
    );
  });
});
