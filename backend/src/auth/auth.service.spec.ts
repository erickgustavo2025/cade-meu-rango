import { UnauthorizedException } from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import { UserRole } from "@prisma/client";
import { PrismaService } from "../prisma/prisma.service";
import { LoginAttempts } from "./login-attempts";
import { AuthService } from "./auth.service";

const classroom = {
  id: "c9551bb7-3161-4c88-a6ee-f832771806db",
  name: "Spartta — 2º A ADM",
  code: "2A-ADM",
  color: "#ff5b0a",
  logoUrl: null,
};

const pendingStudent = {
  id: "cc1a6ef1-489a-42fc-bb51-4d2f65c254ed",
  enrollment: "3868334",
  email: null,
  name: "ALUNA DE TESTE",
  birthDate: new Date("2010-02-10T00:00:00.000Z"),
  passwordHash: null,
  activatedAt: null,
  role: UserRole.ALUNO,
  classroomId: classroom.id,
  classroom,
  active: true,
};

describe("AuthService: primeiro acesso", () => {
  const jwt = {
    signAsync: jest.fn().mockResolvedValue("token-assinado"),
    verifyAsync: jest.fn(),
  };
  const user = {
    findUnique: jest.fn(),
    findFirst: jest.fn(),
    updateMany: jest.fn(),
    findUniqueOrThrow: jest.fn(),
  };
  const service = new AuthService(
    { user } as unknown as PrismaService,
    jwt as unknown as JwtService,
    new LoginAttempts(),
  );

  beforeEach(() => jest.clearAllMocks());

  it("confirma matrícula e nascimento sem devolver a data sensível", async () => {
    user.findUnique.mockResolvedValue(pendingStudent);

    const result = await service.firstAccess({
      enrollment: "3868334",
      birthDate: "2010-02-10",
    });

    expect(result.setupToken).toBe("token-assinado");
    expect(result.student).toMatchObject({
      enrollment: "3868334",
      name: "ALUNA DE TESTE",
      classroom,
    });
    expect(result.student).not.toHaveProperty("birthDate");
    expect(jwt.signAsync).toHaveBeenCalledWith(
      { sub: pendingStudent.id, purpose: "ACCOUNT_SETUP" },
      { expiresIn: "10m" },
    );
  });

  it("recusa nascimento incorreto", async () => {
    user.findUnique.mockResolvedValue(pendingStudent);

    await expect(
      service.firstAccess({
        enrollment: "3868334",
        birthDate: "2010-02-11",
      }),
    ).rejects.toBeInstanceOf(UnauthorizedException);
  });

  it("normaliza o e-mail e ativa a conta uma única vez", async () => {
    jwt.verifyAsync.mockResolvedValue({
      sub: pendingStudent.id,
      purpose: "ACCOUNT_SETUP",
    });
    user.findUnique.mockImplementation(({ where }: { where: object }) =>
      "email" in where
        ? Promise.resolve(null)
        : Promise.resolve(pendingStudent),
    );
    user.updateMany.mockResolvedValue({ count: 1 });
    user.findUniqueOrThrow.mockResolvedValue({
      ...pendingStudent,
      email: "aluna@escola.com",
      passwordHash: "hash",
      activatedAt: new Date(),
    });

    const result = await service.completeRegistration({
      setupToken: "token-de-configuracao-valido",
      email: "  ALUNA@ESCOLA.COM ",
      password: "Senha123",
    });

    expect(user.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          id: pendingStudent.id,
          activatedAt: null,
        }),
        data: expect.objectContaining({ email: "aluna@escola.com" }),
      }),
    );
    expect(result.accessToken).toBe("token-assinado");
  });
});
