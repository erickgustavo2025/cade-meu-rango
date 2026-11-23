ALTER TABLE "users"
  ADD COLUMN "email" VARCHAR(254),
  ADD COLUMN "birth_date" DATE,
  ADD COLUMN "activated_at" TIMESTAMPTZ(3),
  ALTER COLUMN "password_hash" DROP NOT NULL;

CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- Contas que já possuíam senha continuam funcionando após a migração.
UPDATE "users"
SET "activated_at" = COALESCE("updated_at", NOW())
WHERE "password_hash" IS NOT NULL;
