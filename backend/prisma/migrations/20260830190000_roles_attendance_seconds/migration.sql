ALTER TYPE "UserRole" ADD VALUE IF NOT EXISTS 'MONITORIA_GERAL';
ALTER TYPE "UserRole" ADD VALUE IF NOT EXISTS 'LIDER_MONITORIA';

CREATE TYPE "AttendanceStatus" AS ENUM (
  'PRESENTE_VAI_COMER',
  'PRESENTE_NAO_VAI_COMER',
  'AUSENTE'
);
CREATE TYPE "AttendanceSource" AS ENUM ('REPRESENTANTE', 'GESTOR');

ALTER TABLE "meal_sessions"
  RENAME COLUMN "default_interval_minutes" TO "default_interval_seconds";
UPDATE "meal_sessions"
  SET "default_interval_seconds" = "default_interval_seconds" * 60;
ALTER TABLE "meal_sessions"
  ALTER COLUMN "default_interval_seconds" SET DEFAULT 30;

ALTER TABLE "class_releases"
  RENAME COLUMN "interval_after_minutes" TO "interval_after_seconds";
UPDATE "class_releases"
  SET "interval_after_seconds" = "interval_after_seconds" * 60;

CREATE TABLE "student_attendances" (
  "id" UUID NOT NULL,
  "session_id" UUID NOT NULL,
  "student_id" UUID NOT NULL,
  "status" "AttendanceStatus" NOT NULL,
  "source" "AttendanceSource" NOT NULL,
  "updated_by_id" UUID NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "student_attendances_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "student_attendances_session_id_student_id_key"
  ON "student_attendances"("session_id", "student_id");
CREATE INDEX "student_attendances_session_id_status_idx"
  ON "student_attendances"("session_id", "status");

ALTER TABLE "student_attendances"
  ADD CONSTRAINT "student_attendances_session_id_fkey"
  FOREIGN KEY ("session_id") REFERENCES "meal_sessions"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "student_attendances"
  ADD CONSTRAINT "student_attendances_student_id_fkey"
  FOREIGN KEY ("student_id") REFERENCES "users"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "student_attendances"
  ADD CONSTRAINT "student_attendances_updated_by_id_fkey"
  FOREIGN KEY ("updated_by_id") REFERENCES "users"("id")
  ON DELETE RESTRICT ON UPDATE CASCADE;
