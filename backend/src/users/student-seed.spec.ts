import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { studentsFile, type StudentSeed } from "../../prisma/seed-students";

const CODES = ["1A", "1B", "2A", "2B", "3A", "3B"].flatMap((room) => [
  `${room}-ADM`,
  `${room}-DS`,
]);
const real = resolve(process.cwd(), "prisma/data/students.json");
const example = resolve(process.cwd(), "prisma/data/students.example.json");
const read = (path: string) =>
  JSON.parse(readFileSync(path, "utf8")) as StudentSeed[];

// A lista da escola não vai para o Git; quem tem o arquivo confere as duas.
describe.each([example, real].filter((path) => existsSync(path)))(
  "lista de alunos %s",
  (path) => {
    const students = read(path);

    it("não repete matrícula", () => {
      expect(new Set(students.map((item) => item.enrollment)).size).toBe(
        students.length,
      );
    });

    it("tem só os quatro campos necessários", () => {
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

    it("tem alunos nas 12 turmas", () => {
      expect(
        [...new Set(students.map((item) => item.classroomCode))].sort(),
      ).toEqual([...CODES].sort());
    });
  },
);

describe("escolha da lista", () => {
  it("usa a da escola quando ela existe", () => {
    expect(studentsFile(true, () => true)).toBe(real);
  });

  it("usa a de exemplo só em banco de teste", () => {
    expect(studentsFile(true, () => false)).toBe(example);
    expect(() => studentsFile(false, () => false)).toThrow("banco de teste");
  });

  it("marca todo mundo da lista de exemplo como inventado", () => {
    for (const student of read(example)) {
      expect(student.name).toMatch(/ Exemplo$/);
      expect(student.enrollment).toMatch(/^9000\d{3}$/);
    }
  });
});
