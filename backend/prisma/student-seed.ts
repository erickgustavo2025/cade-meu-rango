export interface StudentSeed {
  enrollment: string;
  name: string;
  birthDate: string;
  classroomCode: string;
}

const EXPECTED_FIELDS = ["birthDate", "classroomCode", "enrollment", "name"];

export function parseStudentSeed(
  value: unknown,
  classroomCodes: ReadonlySet<string>,
): StudentSeed[] {
  if (!Array.isArray(value) || value.length === 0) {
    throw new Error("Base sanitizada de alunos ausente ou vazia");
  }

  const enrollments = new Set<string>();
  return value.map((item, index) => {
    if (item === null || typeof item !== "object" || Array.isArray(item)) {
      throw new Error(`Registro de aluno inválido na linha ${index + 1}`);
    }
    const student = item as Record<string, unknown>;
    if (
      JSON.stringify(Object.keys(student).sort()) !==
      JSON.stringify(EXPECTED_FIELDS)
    ) {
      throw new Error(`Campos inválidos no registro de aluno ${index + 1}`);
    }
    const { enrollment, name, birthDate, classroomCode } = student;
    if (
      typeof enrollment !== "string" ||
      !/^\d+$/.test(enrollment) ||
      enrollments.has(enrollment)
    ) {
      throw new Error(`Matrícula inválida ou repetida na linha ${index + 1}`);
    }
    if (typeof name !== "string" || name.trim().length === 0) {
      throw new Error(`Nome inválido na linha ${index + 1}`);
    }
    if (
      typeof birthDate !== "string" ||
      !/^\d{4}-\d{2}-\d{2}$/.test(birthDate) ||
      Number.isNaN(Date.parse(`${birthDate}T00:00:00.000Z`)) ||
      new Date(`${birthDate}T00:00:00.000Z`).toISOString().slice(0, 10) !==
        birthDate
    ) {
      throw new Error(`Data de nascimento inválida na linha ${index + 1}`);
    }
    if (
      typeof classroomCode !== "string" ||
      !classroomCodes.has(classroomCode)
    ) {
      throw new Error(`Turma inválida na linha ${index + 1}`);
    }
    enrollments.add(enrollment);
    return { enrollment, name: name.trim(), birthDate, classroomCode };
  });
}
