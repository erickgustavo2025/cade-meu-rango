import { buildRotation } from "./rotation";

const rooms = [
  { id: "a", baseOrder: 1 },
  { id: "b", baseOrder: 2 },
  { id: "c", baseOrder: 3 },
  { id: "d", baseOrder: 4 },
];

describe("buildRotation", () => {
  it("moves the first classroom to the end on the next completed session", () => {
    expect(
      buildRotation(rooms, 1, new Set(), "2026-08-31").map(
        (item) => item.classroom.id,
      ),
    ).toEqual(["b", "c", "d", "a"]);
  });

  it("always appends punished classrooms and keeps their random order stable", () => {
    const punished = new Set(["b", "d"]);
    const first = buildRotation(rooms, 0, punished, "2026-08-31");
    const second = buildRotation(rooms, 0, punished, "2026-08-31");
    expect(first.slice(0, 2).map((item) => item.classroom.id)).toEqual([
      "a",
      "c",
    ]);
    expect(first.map((item) => item.classroom.id)).toEqual(
      second.map((item) => item.classroom.id),
    );
    expect(first.slice(-2).every((item) => item.punished)).toBe(true);
  });

  it("does not mutate the configured base order", () => {
    const snapshot = JSON.stringify(rooms);
    buildRotation(rooms, 3, new Set(["a"]), "2026-09-01");
    expect(JSON.stringify(rooms)).toBe(snapshot);
  });
});
