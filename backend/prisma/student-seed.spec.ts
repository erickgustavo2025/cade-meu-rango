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
});
