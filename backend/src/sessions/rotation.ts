import { createHash } from "node:crypto";

export interface RotationClassroom {
  id: string;
  baseOrder: number;
}

export interface RotationEntry<T extends RotationClassroom> {
  classroom: T;
  basePosition: number;
  effectivePosition: number;
  punished: boolean;
}

function stableRandomScore(seed: string, classroomId: string): string {
  return createHash("sha256").update(`${seed}:${classroomId}`).digest("hex");
}

export function buildRotation<T extends RotationClassroom>(
  classrooms: T[],
  completedSessionCount: number,
  punishedClassroomIds: ReadonlySet<string>,
  seed: string,
): RotationEntry<T>[] {
  if (classrooms.length === 0) return [];

  const sorted = [...classrooms].sort((a, b) => a.baseOrder - b.baseOrder);
  const shift = completedSessionCount % sorted.length;
  const rotated = [...sorted.slice(shift), ...sorted.slice(0, shift)];
  const basePositions = new Map(
    rotated.map((classroom, index) => [classroom.id, index + 1]),
  );

  const regular = rotated.filter(
    (classroom) => !punishedClassroomIds.has(classroom.id),
  );
  const punished = rotated
    .filter((classroom) => punishedClassroomIds.has(classroom.id))
    .sort((a, b) =>
      stableRandomScore(seed, a.id).localeCompare(
        stableRandomScore(seed, b.id),
      ),
    );

  return [...regular, ...punished].map((classroom, index) => ({
    classroom,
    basePosition: basePositions.get(classroom.id) ?? index + 1,
    effectivePosition: index + 1,
    punished: punishedClassroomIds.has(classroom.id),
  }));
}
