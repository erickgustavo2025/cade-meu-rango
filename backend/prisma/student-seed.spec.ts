import { parseStudentSeed } from "./student-seed";

const rooms = new Set(["1A-ADM", "1A-DS"]);
const validStudents = [
  {
    enrollment: "9000001",
    name: "Aluno Sintético Um",
    birthDate: "2008-01-12",
    classroomCode: "1A-ADM",
  },
  {
    enrollment: "9000002",
    name: "Aluna Sintética Dois",
    birthDate: "2008-09-30",
    classroomCode: "1A-DS",
  },
];

const expectedClassroomCounts = {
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
};

const syntheticSeed = Object.entries(expectedClassroomCounts).flatMap(
  ([classroomCode, count], roomIndex) =>
    Array.from({ length: count }, (_, studentIndex) => ({
      enrollment: String(90000000 + roomIndex * 1000 + studentIndex),
      name: `Pessoa sintética ${roomIndex}-${studentIndex}`,
      birthDate: "2008-01-12",
      classroomCode,
    })),
);

describe("parseStudentSeed", () => {
  it("aceita registros sintéticos com os quatro campos necessários", () => {
    expect(parseStudentSeed(validStudents, rooms)).toEqual(validStudents);
  });

  it("recusa matrículas repetidas", () => {
    expect(() =>
      parseStudentSeed([validStudents[0], validStudents[0]], rooms),
    ).toThrow("Matrícula inválida ou repetida");
  });

  it("recusa data de nascimento impossível", () => {
    expect(() =>
      parseStudentSeed(
        [{ ...validStudents[0], birthDate: "2008-02-30" }],
        rooms,
      ),
    ).toThrow("Data de nascimento inválida");
  });

  it("recusa turma desconhecida e campos extras", () => {
    expect(() =>
      parseStudentSeed(
        [{ ...validStudents[0], classroomCode: "9Z-DS" }],
        rooms,
      ),
    ).toThrow("Turma inválida");
    expect(() =>
      parseStudentSeed(
        [{ ...validStudents[0], phone: "não armazenar" }],
        rooms,
      ),
    ).toThrow("Campos inválidos");
  });

  it("preserva os 517 registros sintéticos e a distribuição das 12 turmas", () => {
    const parsed = parseStudentSeed(
      syntheticSeed,
      new Set(Object.keys(expectedClassroomCounts)),
    );
    const counts = parsed.reduce<Record<string, number>>((result, student) => {
      result[student.classroomCode] = (result[student.classroomCode] ?? 0) + 1;
      return result;
    }, {});

    expect(parsed).toHaveLength(517);
    expect(counts).toEqual(expectedClassroomCounts);
  });
});
