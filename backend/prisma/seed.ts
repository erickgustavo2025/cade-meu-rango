import "dotenv/config";
import { PrismaPg } from "@prisma/adapter-pg";
import {
  MealSessionStatus,
  PrismaClient,
  ReleaseSource,
  UserRole,
} from "@prisma/client";
import { hash } from "bcrypt";
import { dateAtTimeInTimeZone } from "./seed-date";
import {
  LOCAL_PASSWORD,
  assertPasswordsFor,
  isLocalDatabase,
  readPasswords,
} from "./seed-passwords";
import { loadStudents } from "./seed-students";

const databaseUrl = process.env.DATABASE_URL;
if (!databaseUrl) throw new Error("DATABASE_URL não configurada");

const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: databaseUrl }),
});

const classrooms = [
  {
    name: "Spartta — 2º A ADM",
    code: "2A-ADM",
    color: "#ff5b0a",
    baseOrder: 1,
  },
  { name: "Monarcas — 3º A DS", code: "3A-DS", color: "#ffad0a", baseOrder: 2 },
  { name: "Olympus — 1º A DS", code: "1A-DS", color: "#e0a800", baseOrder: 3 },
  {
    name: "Wardens — 1º A ADM",
    code: "1A-ADM",
    color: "#7f42a8",
    baseOrder: 4,
  },
  {
    name: "Electra — 2º B ADM",
    code: "2B-ADM",
    color: "#d7266b",
    baseOrder: 5,
  },
  {
    name: "Midgard — 3º A ADM",
    code: "3A-ADM",
    color: "#3159a7",
    baseOrder: 6,
  },
  {
    name: "Atlantis — 3º B ADM",
    code: "3B-ADM",
    color: "#0788ba",
    baseOrder: 7,
  },
  { name: "Ragnarok — 1º B DS", code: "1B-DS", color: "#323232", baseOrder: 8 },
  { name: "Arcania — 2º A DS", code: "2A-DS", color: "#267f4f", baseOrder: 9 },
  {
    name: "Valhalla — 2º B DS",
    code: "2B-DS",
    color: "#417d8a",
    baseOrder: 10,
  },
  {
    name: "Ardharia — 3º B DS",
    code: "3B-DS",
    color: "#8a3d3f",
    baseOrder: 11,
  },
  {
    name: "Zenith — 1º B ADM",
    code: "1B-ADM",
    color: "#ef5479",
    baseOrder: 12,
  },
] as const;

function schoolDate(timeZone: string): string {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date());
  const value = (type: Intl.DateTimeFormatPartTypes) =>
    parts.find((part) => part.type === type)?.value;
  return `${value("year")}-${value("month")}-${value("day")}`;
}

function representativeOf(room: { code: string }): string {
  return `rep.${room.code.toLowerCase()}`;
}

async function main(): Promise<void> {
  const local = isLocalDatabase(process.env);
  const passwords = readPasswords(
    process.env,
    classrooms.map((room) => room.code),
  );
  const students = await loadStudents(local);
  const existing = new Set(
    (
      await prisma.user.findMany({
        where: {
          enrollment: { in: ["gestor", ...classrooms.map(representativeOf)] },
        },
        select: { enrollment: true },
      })
    ).map((user) => user.enrollment),
  );
  assertPasswordsFor(
    {
      manager: !existing.has("gestor"),
      classroomCodes: classrooms
        .filter((room) => !existing.has(representativeOf(room)))
        .map((room) => room.code),
    },
    passwords,
  );
  const roomRecords = [];

  for (const room of classrooms) {
    roomRecords.push(
      await prisma.classroom.upsert({
        where: { code: room.code },
        create: room,
        update: {
          name: room.name,
          color: room.color,
          baseOrder: room.baseOrder,
        },
      }),
    );
  }
  const roomByCode = new Map(roomRecords.map((room) => [room.code, room]));

  // Rodar de novo não troca senha nem religa conta desligada.
  const gestor =
    (await prisma.user.findUnique({ where: { enrollment: "gestor" } })) ??
    (await prisma.user.create({
      data: {
        enrollment: "gestor",
        name: "Gestão escolar",
        role: UserRole.GESTOR,
        passwordHash: await hash(passwords.manager!, 12),
        activatedAt: new Date(),
      },
    }));

  for (const room of roomRecords) {
    const enrollment = representativeOf(room);
    const name = `Representante e vice — ${room.name}`;
    const representative = existing.has(enrollment)
      ? await prisma.user.update({ where: { enrollment }, data: { name } })
      : await prisma.user.create({
          data: {
            enrollment,
            name,
            passwordHash: await hash(passwords.representatives[room.code]!, 12),
            activatedAt: new Date(),
            role: UserRole.REPRESENTANTE,
            classroomId: room.id,
          },
        });
    const startsOn = new Date("2026-01-01T00:00:00.000Z");
    await prisma.classroomRepresentative.upsert({
      where: {
        classroomId_userId_startsOn: {
          classroomId: room.id,
          userId: representative.id,
          startsOn,
        },
      },
      create: { classroomId: room.id, userId: representative.id, startsOn },
      update: {},
    });
  }

  const invalidClassrooms = [
    ...new Set(
      students
        .filter((student) => !roomByCode.has(student.classroomCode))
        .map((student) => student.classroomCode),
    ),
  ];
  if (invalidClassrooms.length > 0) {
    throw new Error(`Turmas desconhecidas: ${invalidClassrooms.join(", ")}`);
  }

  const batchSize = 40;
  for (let offset = 0; offset < students.length; offset += batchSize) {
    const batch = students.slice(offset, offset + batchSize);
    await prisma.$transaction(
      batch.map((student) => {
        const room = roomByCode.get(student.classroomCode)!;
        return prisma.user.upsert({
          where: { enrollment: student.enrollment },
          create: {
            enrollment: student.enrollment,
            name: student.name,
            birthDate: new Date(`${student.birthDate}T00:00:00.000Z`),
            role: UserRole.ALUNO,
            classroomId: room.id,
          },
          update: {
            name: student.name,
            birthDate: new Date(`${student.birthDate}T00:00:00.000Z`),
            classroomId: room.id,
          },
        });
      }),
      { timeout: 60_000, maxWait: 30_000 },
    );
  }

  const timeZone = process.env.SCHOOL_TIMEZONE ?? "America/Sao_Paulo";
  const dateText = schoolDate(timeZone);
  const date = new Date(`${dateText}T00:00:00.000Z`);
  const existingSession = await prisma.mealSession.findUnique({
    where: { date },
  });
  if (!existingSession) {
    const countingOpensAt = dateAtTimeInTimeZone(dateText, 10, 20, timeZone);
    const firstReleaseAt = dateAtTimeInTimeZone(dateText, 12, 0, timeZone);
    const session = await prisma.mealSession.create({
      data: {
        date,
        countingOpensAt,
        firstReleaseAt,
        defaultIntervalSeconds: 30,
        automaticRelease: true,
        status: MealSessionStatus.PUBLICADA,
        createdById: gestor.id,
      },
    });
    let scheduledAt = firstReleaseAt;
    for (const [index, room] of roomRecords.entries()) {
      await prisma.classRelease.create({
        data: {
          sessionId: session.id,
          classroomId: room.id,
          basePosition: index + 1,
          effectivePosition: index + 1,
          scheduledAt,
          intervalAfterSeconds: 30,
          source: ReleaseSource.RODIZIO,
        },
      });
      scheduledAt = new Date(scheduledAt.getTime() + 30_000);
    }
  }

  console.log(
    `Seed concluído: ${students.length} alunos e ${roomRecords.length} turmas.`,
  );
  if (local) {
    console.log(
      `Banco de teste: gestor e rep.<turma> entram com ${process.env.DEMO_PASSWORD ? "DEMO_PASSWORD" : LOCAL_PASSWORD}.`,
    );
  }
}

main()
  .catch((error: unknown) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
