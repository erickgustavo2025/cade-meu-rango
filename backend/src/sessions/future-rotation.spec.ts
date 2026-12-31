import { ConfigService } from "@nestjs/config";
import { MealSessionStatus, ReleaseSource, Prisma } from "@prisma/client";
import { AuditService } from "../audit/audit.service";
import { PrismaService } from "../prisma/prisma.service";
import { LiveGateway } from "./live.gateway";
import { SessionsService } from "./sessions.service";

const classrooms = ["a", "b", "c", "d"].map((id, index) => ({
  id,
  baseOrder: index + 1,
  name: id,
  code: id.toUpperCase(),
  color: null,
  logoUrl: null,
}));

function futureSession(id: string, day: number) {
  const date = new Date(
    `2026-12-${String(day).padStart(2, "0")}T00:00:00.000Z`,
  );
  const firstReleaseAt = new Date(
    `2026-12-${String(day).padStart(2, "0")}T15:00:00.000Z`,
  );
  const releases = classrooms.map((classroom, index) => ({
    id: `${id}-${classroom.id}`,
    sessionId: id,
    classroomId: classroom.id,
    classroom,
    basePosition: index + 1,
    effectivePosition: index + 1,
    scheduledAt: new Date(firstReleaseAt.getTime() + index * 30_000),
    intervalAfterSeconds: 30,
    releasedAt: null,
    source: ReleaseSource.RODIZIO,
  }));
  return {
    id,
    date,
    firstReleaseAt,
    status: MealSessionStatus.PUBLICADA,
    releases,
  };
}

describe("future published session rotation", () => {
  it("recalculates pre-created days as earlier lunches are released", async () => {
    const dayTwo = futureSession("day-two", 2);
    const dayThree = futureSession("day-three", 3);
    const sessions = [dayTwo, dayThree];
    const update = jest.fn(async ({ where, data }: any) => {
      const release = sessions
        .flatMap((session) => session.releases)
        .find(
          (item) =>
            item.id === where.id ||
            (item.sessionId === where.sessionId_classroomId?.sessionId &&
              item.classroomId === where.sessionId_classroomId?.classroomId),
        );
      if (release) Object.assign(release, data);
      return release;
    });
    const tx = {
      mealSession: {
        findMany: jest.fn(async () => sessions),
        count: jest.fn(async ({ where }: any) =>
          where.date.lt.getUTCDate() === 2 ? 1 : 2,
        ),
      },
      classRelease: {
        update,
        findMany: jest.fn(async ({ where }: any) =>
          sessions
            .find((session) => session.id === where.sessionId)!
            .releases.toSorted(
              (a, b) => a.effectivePosition - b.effectivePosition,
            ),
        ),
      },
    } as unknown as Prisma.TransactionClient;
    const service = new SessionsService(
      {} as PrismaService,
      {} as ConfigService,
      {} as AuditService,
      { sessionUpdated: jest.fn() } as unknown as LiveGateway,
    );

    await (service as any).refreshFutureRotation(
      tx,
      new Date("2026-12-01T00:00:00.000Z"),
    );

    const order = (session: ReturnType<typeof futureSession>) =>
      [...session.releases]
        .sort((a, b) => a.effectivePosition - b.effectivePosition)
        .map((release) => release.classroomId);
    expect(order(dayTwo)).toEqual(["b", "c", "d", "a"]);
    expect(order(dayThree)).toEqual(["c", "d", "a", "b"]);
  });
});
