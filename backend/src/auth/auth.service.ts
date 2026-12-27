import {
  BadRequestException,
  ConflictException,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import { UserRole } from "@prisma/client";
import { compare, hash } from "bcrypt";
import { parseDateOnly } from "../common/date/date.utils";
import { PrismaService } from "../prisma/prisma.service";
import { CompleteRegistrationDto } from "./dto/complete-registration.dto";
import { FirstAccessDto } from "./dto/first-access.dto";
import { LoginDto } from "./dto/login.dto";
import { LoginAttempts } from "./login-attempts";

const AUTH_USER_INCLUDE = {
  classroom: {
    select: { id: true, name: true, code: true, color: true, logoUrl: true },
  },
} as const;

const PERSONAL_STUDENT_ROLES: UserRole[] = [
  UserRole.ALUNO,
  UserRole.MONITORIA_GERAL,
  UserRole.LIDER_MONITORIA,
];

interface SetupTokenPayload {
  sub: string;
  purpose: "ACCOUNT_SETUP";
}

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    private readonly attempts: LoginAttempts,
  ) {}

  async login(dto: LoginDto) {
    const identifier = (dto.identifier ?? dto.enrollment)?.trim();
    if (!identifier) {
      throw new BadRequestException("Informe a matrícula, usuário ou e-mail");
    }
    const user = await this.prisma.user.findFirst({
      where: {
        OR: [{ enrollment: identifier }, { email: identifier.toLowerCase() }],
      },
      include: AUTH_USER_INCLUDE,
    });

    const attemptKey = `login:${user?.id ?? identifier.toLowerCase()}`;
    this.attempts.assertAllowed(attemptKey);
    const valid =
      user?.active &&
      user.passwordHash &&
      user.activatedAt &&
      (await compare(dto.password, user.passwordHash));
    if (!valid) {
      this.attempts.fail(attemptKey);
      throw new UnauthorizedException("Usuário/e-mail ou senha inválida");
    }
    this.attempts.succeed(attemptKey);

    return this.createLoginResponse(user);
  }

  async firstAccess(dto: FirstAccessDto) {
    const enrollment = dto.enrollment.trim();
    const attemptKey = `primeiro-acesso:${enrollment}`;
    this.attempts.assertAllowed(attemptKey);
    const birthDate = parseDateOnly(dto.birthDate, "data de nascimento");
    const user = await this.prisma.user.findUnique({
      where: { enrollment },
      include: AUTH_USER_INCLUDE,
    });
    const validStudent =
      user?.active &&
      user.birthDate &&
      PERSONAL_STUDENT_ROLES.includes(user.role) &&
      user.birthDate.getTime() === birthDate.getTime();
    if (!validStudent) {
      this.attempts.fail(attemptKey);
      throw new UnauthorizedException(
        "Matrícula ou data de nascimento inválida",
      );
    }
    if (user.activatedAt || user.passwordHash || user.email) {
      throw new ConflictException(
        "Esta conta já foi cadastrada. Entre com e-mail ou matrícula e senha.",
      );
    }

    const setupToken = await this.jwt.signAsync(
      { sub: user.id, purpose: "ACCOUNT_SETUP" },
      { expiresIn: "10m" },
    );
    return {
      setupToken,
      expiresInSeconds: 600,
      student: this.safeUser(user),
    };
  }

  async completeRegistration(dto: CompleteRegistrationDto) {
    let payload: SetupTokenPayload;
    try {
      payload = await this.jwt.verifyAsync<SetupTokenPayload>(dto.setupToken, {
        issuer: "cade-meu-rango-api",
        audience: "cade-meu-rango-app",
      });
    } catch {
      throw new UnauthorizedException(
        "A confirmação expirou. Refaça o primeiro acesso.",
      );
    }
    if (payload.purpose !== "ACCOUNT_SETUP") {
      throw new UnauthorizedException("Confirmação de cadastro inválida");
    }

    const email = dto.email.trim().toLowerCase();
    const [user, emailOwner] = await Promise.all([
      this.prisma.user.findUnique({
        where: { id: payload.sub },
        include: AUTH_USER_INCLUDE,
      }),
      this.prisma.user.findUnique({ where: { email }, select: { id: true } }),
    ]);
    if (
      !user?.active ||
      !user.birthDate ||
      !PERSONAL_STUDENT_ROLES.includes(user.role)
    ) {
      throw new UnauthorizedException("Cadastro não autorizado");
    }
    if (user.activatedAt || user.passwordHash || user.email) {
      throw new ConflictException("Esta conta já foi cadastrada");
    }
    if (emailOwner && emailOwner.id !== user.id) {
      throw new ConflictException("Este e-mail já está em uso");
    }

    const result = await this.prisma.user.updateMany({
      where: {
        id: user.id,
        activatedAt: null,
        email: null,
        passwordHash: null,
      },
      data: {
        email,
        passwordHash: await hash(dto.password, 12),
        activatedAt: new Date(),
      },
    });
    if (result.count !== 1) {
      throw new ConflictException("Esta conta já foi cadastrada");
    }
    const activated = await this.prisma.user.findUniqueOrThrow({
      where: { id: user.id },
      include: AUTH_USER_INCLUDE,
    });
    return this.createLoginResponse(activated);
  }

  private async createLoginResponse(user: {
    id: string;
    enrollment: string;
    email: string | null;
    name: string;
    role: UserRole;
    classroomId: string | null;
    classroom: {
      id: string;
      name: string;
      code: string;
      color: string | null;
      logoUrl: string | null;
    } | null;
  }) {
    const accessToken = await this.jwt.signAsync({
      sub: user.id,
      enrollment: user.enrollment,
      role: user.role,
      purpose: "ACCESS",
    });

    return {
      accessToken,
      tokenType: "Bearer",
      user: this.safeUser(user),
    };
  }

  private safeUser(user: {
    id: string;
    enrollment: string;
    email: string | null;
    name: string;
    role: UserRole;
    classroomId: string | null;
    classroom: unknown;
  }) {
    return {
      id: user.id,
      enrollment: user.enrollment,
      email: user.email,
      name: user.name,
      role: user.role,
      classroomId: user.classroomId,
      classroom: user.classroom,
    };
  }
}
