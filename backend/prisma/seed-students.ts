import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { resolve } from "node:path";

export interface StudentSeed {
  enrollment: string;
  name: string;
  birthDate: string;
  classroomCode: string;
}

const REAL_FILE = "prisma/data/students.json";
const EXAMPLE_FILE = "prisma/data/students.example.json";

// A lista da escola fica fora do Git. Em um clone novo só existe a de exemplo,
// com pessoas inventadas, e ela só pode entrar em um banco de teste.
export function studentsFile(
  local: boolean,
  exists: (path: string) => boolean = existsSync,
): string {
  const real = resolve(process.cwd(), REAL_FILE);
  if (exists(real)) return real;
  if (local) return resolve(process.cwd(), EXAMPLE_FILE);
  throw new Error(
    `Coloque a lista de alunos em ${REAL_FILE}. A lista de exemplo só entra em banco de teste.`,
  );
}

export async function loadStudents(local: boolean): Promise<StudentSeed[]> {
  const parsed: unknown = JSON.parse(
    await readFile(studentsFile(local), "utf8"),
  );
  if (!Array.isArray(parsed) || parsed.length === 0) {
    throw new Error("Lista de alunos vazia");
  }
  return parsed as StudentSeed[];
}
