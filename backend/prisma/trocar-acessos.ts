import "dotenv/config";
import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaClient } from "@prisma/client";
import { hash } from "bcrypt";
import { readPasswords } from "./seed-passwords";

// Troca a senha da gestão e das turmas que já existem. Nenhuma senha aparece
// na tela: só o nome das contas que mudaram.
const databaseUrl = process.env.DATABASE_URL;
if (!databaseUrl) throw new Error("DATABASE_URL não configurada");
const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: databaseUrl }),
});

async function main(): Promise<void> {
  const rooms = await prisma.classroom.findMany({ select: { code: true } });
  const passwords = readPasswords(
    process.env,
    rooms.map((room) => room.code),
  );
  const changes = [
    ...(passwords.manager ? [["gestor", passwords.manager] as const] : []),
    ...Object.entries(passwords.representatives).map(
      ([code, password]) => [`rep.${code.toLowerCase()}`, password] as const,
    ),
  ];
  if (changes.length === 0) {
    throw new Error("Informe MANAGER_PASSWORD ou REPRESENTATIVE_PASSWORDS");
  }
  for (const [enrollment, password] of changes) {
    const { count } = await prisma.user.updateMany({
      where: { enrollment },
      data: { passwordHash: await hash(password, 12) },
    });
    console.log(
      `${enrollment}: ${count === 1 ? "senha trocada" : "conta não existe"}`,
    );
  }
}

main()
  .catch((error: unknown) => {
    console.error(error instanceof Error ? error.message : error);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
