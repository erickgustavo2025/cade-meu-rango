-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "UserRole" AS ENUM ('GESTOR', 'COZINHA', 'FUNCIONARIO', 'REPRESENTANTE', 'ALUNO');
CREATE TYPE "MenuStatus" AS ENUM ('RASCUNHO', 'PUBLICADO');
CREATE TYPE "MealSessionStatus" AS ENUM ('RASCUNHO', 'PUBLICADA', 'EM_ANDAMENTO', 'PAUSADA', 'ENCERRADA');
CREATE TYPE "MealIntentStatus" AS ENUM ('VAI_COMER', 'NAO_VAI_COMER');
CREATE TYPE "IntentSource" AS ENUM ('ALUNO', 'REPRESENTANTE', 'GESTOR');
CREATE TYPE "ReleaseStatus" AS ENUM ('AGUARDANDO', 'PROXIMA', 'LIBERADA', 'ENCERRADA', 'IGNORADA');
CREATE TYPE "ReleaseSource" AS ENUM ('RODIZIO', 'PUNICAO', 'MANUAL');
CREATE TYPE "Platform" AS ENUM ('ANDROID');

-- CreateTable
CREATE TABLE "classrooms" (
  "id" UUID NOT NULL,
  "name" VARCHAR(100) NOT NULL,
  "code" VARCHAR(30) NOT NULL,
  "color" VARCHAR(20),
  "logo_url" TEXT,
  "base_order" INTEGER NOT NULL,
  "active" BOOLEAN NOT NULL DEFAULT true,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "classrooms_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "users" (
  "id" UUID NOT NULL,
  "enrollment" VARCHAR(30) NOT NULL,
  "name" VARCHAR(160) NOT NULL,
  "password_hash" TEXT NOT NULL,
  "role" "UserRole" NOT NULL,
  "classroom_id" UUID,
  "active" BOOLEAN NOT NULL DEFAULT true,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "classroom_representatives" (
  "id" UUID NOT NULL,
  "classroom_id" UUID NOT NULL,
  "user_id" UUID NOT NULL,
  "starts_on" DATE NOT NULL,
  "ends_on" DATE,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "classroom_representatives_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "weekly_menus" (
  "id" UUID NOT NULL,
  "week_start" DATE NOT NULL,
  "image_url" TEXT,
  "note" VARCHAR(500),
  "status" "MenuStatus" NOT NULL DEFAULT 'RASCUNHO',
  "created_by_id" UUID NOT NULL,
  "updated_by_id" UUID NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "weekly_menus_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "meal_sessions" (
  "id" UUID NOT NULL,
  "date" DATE NOT NULL,
  "first_release_at" TIMESTAMPTZ(3) NOT NULL,
  "default_interval_minutes" INTEGER NOT NULL DEFAULT 5,
  "automatic_release" BOOLEAN NOT NULL DEFAULT true,
  "status" "MealSessionStatus" NOT NULL DEFAULT 'RASCUNHO',
  "paused_at" TIMESTAMPTZ(3),
  "created_by_id" UUID NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "meal_sessions_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "meal_intents" (
  "id" UUID NOT NULL,
  "session_id" UUID NOT NULL,
  "student_id" UUID NOT NULL,
  "status" "MealIntentStatus" NOT NULL,
  "source" "IntentSource" NOT NULL,
  "updated_by_id" UUID NOT NULL,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "meal_intents_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "class_punishments" (
  "id" UUID NOT NULL,
  "classroom_id" UUID NOT NULL,
  "starts_on" DATE NOT NULL,
  "ends_on" DATE NOT NULL,
  "reason" VARCHAR(500) NOT NULL,
  "created_by_id" UUID NOT NULL,
  "canceled_at" TIMESTAMPTZ(3),
  "canceled_by_id" UUID,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "class_punishments_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "class_releases" (
  "id" UUID NOT NULL,
  "session_id" UUID NOT NULL,
  "classroom_id" UUID NOT NULL,
  "base_position" INTEGER NOT NULL,
  "effective_position" INTEGER NOT NULL,
  "scheduled_at" TIMESTAMPTZ(3) NOT NULL,
  "released_at" TIMESTAMPTZ(3),
  "closed_at" TIMESTAMPTZ(3),
  "interval_after_minutes" INTEGER NOT NULL,
  "status" "ReleaseStatus" NOT NULL DEFAULT 'AGUARDANDO',
  "source" "ReleaseSource" NOT NULL DEFAULT 'RODIZIO',
  "updated_by_id" UUID,
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "class_releases_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "app_releases" (
  "id" UUID NOT NULL,
  "platform" "Platform" NOT NULL DEFAULT 'ANDROID',
  "version_code" INTEGER NOT NULL,
  "version_name" VARCHAR(30) NOT NULL,
  "minimum_supported_version" INTEGER NOT NULL,
  "download_url" TEXT NOT NULL,
  "sha256" VARCHAR(64),
  "release_notes" TEXT NOT NULL,
  "active" BOOLEAN NOT NULL DEFAULT true,
  "created_by_id" UUID NOT NULL,
  "published_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "app_releases_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "push_devices" (
  "id" UUID NOT NULL,
  "user_id" UUID NOT NULL,
  "token" TEXT NOT NULL,
  "platform" "Platform" NOT NULL DEFAULT 'ANDROID',
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "push_devices_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "audit_logs" (
  "id" UUID NOT NULL,
  "actor_id" UUID,
  "action" VARCHAR(100) NOT NULL,
  "entity_type" VARCHAR(100) NOT NULL,
  "entity_id" VARCHAR(100),
  "before" JSONB,
  "after" JSONB,
  "ip_address" VARCHAR(64),
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "classrooms_code_key" ON "classrooms"("code");
CREATE UNIQUE INDEX "classrooms_base_order_key" ON "classrooms"("base_order");
CREATE UNIQUE INDEX "users_enrollment_key" ON "users"("enrollment");
CREATE INDEX "users_classroom_id_role_idx" ON "users"("classroom_id", "role");
CREATE INDEX "classroom_representatives_user_id_starts_on_ends_on_idx" ON "classroom_representatives"("user_id", "starts_on", "ends_on");
CREATE UNIQUE INDEX "classroom_representatives_classroom_id_user_id_starts_on_key" ON "classroom_representatives"("classroom_id", "user_id", "starts_on");
CREATE UNIQUE INDEX "weekly_menus_week_start_key" ON "weekly_menus"("week_start");
CREATE UNIQUE INDEX "meal_sessions_date_key" ON "meal_sessions"("date");
CREATE INDEX "meal_sessions_status_date_idx" ON "meal_sessions"("status", "date");
CREATE INDEX "meal_intents_session_id_status_idx" ON "meal_intents"("session_id", "status");
CREATE UNIQUE INDEX "meal_intents_session_id_student_id_key" ON "meal_intents"("session_id", "student_id");
CREATE INDEX "class_punishments_classroom_id_starts_on_ends_on_idx" ON "class_punishments"("classroom_id", "starts_on", "ends_on");
CREATE INDEX "class_releases_session_id_status_scheduled_at_idx" ON "class_releases"("session_id", "status", "scheduled_at");
CREATE UNIQUE INDEX "class_releases_session_id_classroom_id_key" ON "class_releases"("session_id", "classroom_id");
CREATE UNIQUE INDEX "class_releases_session_id_effective_position_key" ON "class_releases"("session_id", "effective_position");
CREATE INDEX "app_releases_platform_active_version_code_idx" ON "app_releases"("platform", "active", "version_code");
CREATE UNIQUE INDEX "app_releases_platform_version_code_key" ON "app_releases"("platform", "version_code");
CREATE UNIQUE INDEX "push_devices_token_key" ON "push_devices"("token");
CREATE INDEX "push_devices_user_id_idx" ON "push_devices"("user_id");
CREATE INDEX "audit_logs_entity_type_entity_id_created_at_idx" ON "audit_logs"("entity_type", "entity_id", "created_at");
CREATE INDEX "audit_logs_actor_id_created_at_idx" ON "audit_logs"("actor_id", "created_at");

-- AddForeignKey
ALTER TABLE "users" ADD CONSTRAINT "users_classroom_id_fkey" FOREIGN KEY ("classroom_id") REFERENCES "classrooms"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "classroom_representatives" ADD CONSTRAINT "classroom_representatives_classroom_id_fkey" FOREIGN KEY ("classroom_id") REFERENCES "classrooms"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "classroom_representatives" ADD CONSTRAINT "classroom_representatives_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "weekly_menus" ADD CONSTRAINT "weekly_menus_created_by_id_fkey" FOREIGN KEY ("created_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "weekly_menus" ADD CONSTRAINT "weekly_menus_updated_by_id_fkey" FOREIGN KEY ("updated_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "meal_sessions" ADD CONSTRAINT "meal_sessions_created_by_id_fkey" FOREIGN KEY ("created_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "meal_intents" ADD CONSTRAINT "meal_intents_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "meal_sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "meal_intents" ADD CONSTRAINT "meal_intents_student_id_fkey" FOREIGN KEY ("student_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "meal_intents" ADD CONSTRAINT "meal_intents_updated_by_id_fkey" FOREIGN KEY ("updated_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "class_punishments" ADD CONSTRAINT "class_punishments_classroom_id_fkey" FOREIGN KEY ("classroom_id") REFERENCES "classrooms"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "class_punishments" ADD CONSTRAINT "class_punishments_created_by_id_fkey" FOREIGN KEY ("created_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "class_punishments" ADD CONSTRAINT "class_punishments_canceled_by_id_fkey" FOREIGN KEY ("canceled_by_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "class_releases" ADD CONSTRAINT "class_releases_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "meal_sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "class_releases" ADD CONSTRAINT "class_releases_classroom_id_fkey" FOREIGN KEY ("classroom_id") REFERENCES "classrooms"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "class_releases" ADD CONSTRAINT "class_releases_updated_by_id_fkey" FOREIGN KEY ("updated_by_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "app_releases" ADD CONSTRAINT "app_releases_created_by_id_fkey" FOREIGN KEY ("created_by_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "push_devices" ADD CONSTRAINT "push_devices_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_actor_id_fkey" FOREIGN KEY ("actor_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;
