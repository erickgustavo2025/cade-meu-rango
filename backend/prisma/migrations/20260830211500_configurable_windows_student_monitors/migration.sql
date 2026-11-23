ALTER TABLE "meal_sessions"
  ADD COLUMN "counting_opens_at" TIMESTAMPTZ(3);

UPDATE "meal_sessions"
SET "counting_opens_at" =
  (("date" + TIME '10:20:00') AT TIME ZONE 'America/Sao_Paulo');

ALTER TABLE "meal_sessions"
  ALTER COLUMN "counting_opens_at" SET NOT NULL;
