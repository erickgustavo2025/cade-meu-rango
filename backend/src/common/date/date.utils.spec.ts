import { BadRequestException } from "@nestjs/common";
import {
  dateAtTimeInTimeZone,
  dateInTimeZone,
  parseDateOnly,
  weekStartFor,
} from "./date.utils";

describe("date utils", () => {
  it("creates noon in the configured school timezone", () => {
    expect(
      dateAtTimeInTimeZone(
        "2026-08-30",
        12,
        0,
        "America/Sao_Paulo",
      ).toISOString(),
    ).toBe("2026-08-30T15:00:00.000Z");
  });

  it("rejects impossible calendar dates", () => {
    expect(() => parseDateOnly("2026-02-30")).toThrow(BadRequestException);
  });

  it("finds Monday even when the input is Sunday", () => {
    expect(
      weekStartFor(parseDateOnly("2026-08-30")).toISOString().slice(0, 10),
    ).toBe("2026-08-24");
  });

  it("uses the school timezone instead of the server timezone", () => {
    expect(
      dateInTimeZone(new Date("2026-08-30T01:00:00.000Z"), "America/Sao_Paulo"),
    ).toBe("2026-08-29");
  });
});
