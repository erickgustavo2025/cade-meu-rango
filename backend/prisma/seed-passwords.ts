export const LOCAL_PASSWORD = "almoco-teste-1";

const LOCAL_HOSTS = new Set(["localhost", "127.0.0.1", "[::1]", "database"]);

type Environment = Record<string, string | undefined>;

/** Banco de teste é o que roda na própria máquina ou no compose, fora de produção. */
export function isLocalDatabase(env: Environment): boolean {
  if (env.NODE_ENV === "production" || !env.DATABASE_URL) return false;
  return LOCAL_HOSTS.has(new URL(env.DATABASE_URL).hostname);
}

export interface SeedPasswords {
  manager?: string;
  representatives: Record<string, string>;
}

export function readPasswords(
  env: Environment,
  classroomCodes: readonly string[],
): SeedPasswords {
  if (isLocalDatabase(env)) {
    const password = env.DEMO_PASSWORD || LOCAL_PASSWORD;
    return {
      manager: password,
      representatives: Object.fromEntries(
        classroomCodes.map((code) => [code, password]),
      ),
    };
  }

  const representatives = parseRepresentatives(env.REPRESENTATIVE_PASSWORDS);
  const unknown = Object.keys(representatives).filter(
    (code) => !classroomCodes.includes(code),
  );
  if (unknown.length > 0) {
    throw new Error(`Turmas desconhecidas: ${unknown.join(", ")}`);
  }
  const manager = env.MANAGER_PASSWORD || undefined;
  const given = [
    ...(manager ? [["gestão", manager] as const] : []),
    ...Object.entries(representatives),
  ];
  for (const [owner, password] of given) assertStrong(owner, password);
  if (new Set(given.map(([, password]) => password)).size !== given.length) {
    throw new Error("Cada conta precisa de uma senha diferente");
  }
  return { manager, representatives };
}

/** Só pede senha para conta que ainda vai ser criada. */
export function assertPasswordsFor(
  missing: { manager: boolean; classroomCodes: string[] },
  passwords: SeedPasswords,
): void {
  const codes = missing.classroomCodes.filter(
    (code) => !passwords.representatives[code],
  );
  const problems = [
    ...(missing.manager && !passwords.manager ? ["MANAGER_PASSWORD"] : []),
    ...(codes.length > 0
      ? [`REPRESENTATIVE_PASSWORDS para ${codes.join(", ")}`]
      : []),
  ];
  if (problems.length > 0) {
    throw new Error(`Defina ${problems.join(" e ")} antes de criar as contas`);
  }
}

function parseRepresentatives(raw: string | undefined): Record<string, string> {
  if (!raw) return {};
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    parsed = null;
  }
  const valid =
    typeof parsed === "object" &&
    parsed !== null &&
    !Array.isArray(parsed) &&
    Object.values(parsed).every((value) => typeof value === "string");
  if (!valid) {
    throw new Error(
      'REPRESENTATIVE_PASSWORDS precisa ser um JSON com turma e senha, como {"1A-DS":"..."}',
    );
  }
  return parsed as Record<string, string>;
}

function assertStrong(owner: string, password: string): void {
  const standard = password === LOCAL_PASSWORD || /^rango/i.test(password);
  if (
    standard ||
    password.length < 10 ||
    !/[a-z]/i.test(password) ||
    !/\d/.test(password)
  ) {
    throw new Error(
      `A senha de ${owner} precisa ter 10 caracteres ou mais, com letra e número, e não pode ser a de demonstração`,
    );
  }
}
