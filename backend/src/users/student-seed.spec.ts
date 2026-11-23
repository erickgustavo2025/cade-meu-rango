import { readFileSync } from "node:fs";
import { resolve } from "node:path";

interface StudentSeed {
  enrollment: string;
  name: string;
  birthDate: string;
  classroomCode: string;
}

const students = JSON.parse(
  readFileSync(resolve(process.cwd(), "prisma/data/students.json"), "utf8"),
) as StudentSeed[];

describe("base sanitizada de alunos", () => {
  it("contém os 517 alunos sem matrícula duplicada", () => {
    expect(students).toHaveLength(517);
    expect(new Set(students.map((student) => student.enrollment)).size).toBe(
      517,
    );
  });

  it("contém apenas os quatro campos necessários", () => {
    for (const student of students) {
      expect(Object.keys(student).sort()).toEqual([
        "birthDate",
        "classroomCode",
        "enrollment",
        "name",
      ]);
      expect(student.birthDate).toMatch(/^\d{4}-\d{2}-\d{2}$/);
      expect(student.enrollment).toMatch(/^\d+$/);
    }
  });

  it("distribui os alunos pelas 12 turmas esperadas", () => {
    const counts = students.reduce<Record<string, number>>(
      (result, student) => {
        result[student.classroomCode] =
          (result[student.classroomCode] ?? 0) + 1;
        return result;
      },
      {},
    );
    expect(counts).toEqual({
      "1A-ADM": 45,
      "1A-DS": 45,
      "1B-ADM": 45,
      "1B-DS": 45,
      "2A-ADM": 43,
      "2A-DS": 46,
      "2B-ADM": 42,
      "2B-DS": 43,
      "3A-ADM": 45,
      "3A-DS": 41,
      "3B-ADM": 40,
      "3B-DS": 37,
    });
  });
});
