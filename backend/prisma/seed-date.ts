export function dateAtTimeInTimeZone(
  date: string,
  hour: number,
  minute: number,
  timeZone: string,
): Date {
  const parts = date.split("-");
  const year = Number(parts[0]);
  const month = Number(parts[1]);
  const day = Number(parts[2]);
  const desiredAsUtc = Date.UTC(year, month - 1, day, hour, minute);
  let candidate = new Date(desiredAsUtc);

  for (let attempt = 0; attempt < 2; attempt += 1) {
    const representedParts = new Intl.DateTimeFormat("en-US", {
      timeZone,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    }).formatToParts(candidate);
    const value = (type: Intl.DateTimeFormatPartTypes) =>
      Number(representedParts.find((part) => part.type === type)?.value ?? 0);
    const representedAsUtc = Date.UTC(
      value("year"),
      value("month") - 1,
      value("day"),
      value("hour"),
      value("minute"),
    );
    candidate = new Date(candidate.getTime() + desiredAsUtc - representedAsUtc);
  }

  return candidate;
}
