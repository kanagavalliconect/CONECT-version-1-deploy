CREATE TYPE "DisciplineParentResponseStatus" AS ENUM ('SOLVED', 'NOT_SOLVED');

ALTER TABLE "discipline_reports"
  ADD COLUMN "parentResponseStatus" "DisciplineParentResponseStatus",
  ADD COLUMN "parentResponseMessage" TEXT,
  ADD COLUMN "parentRespondedAt" TIMESTAMP(3),
  ADD COLUMN "parentRespondedById" TEXT;

ALTER TABLE "discipline_reports"
  ADD CONSTRAINT "discipline_reports_parentRespondedById_fkey"
  FOREIGN KEY ("parentRespondedById") REFERENCES "User"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;

CREATE INDEX "discipline_reports_parentRespondedById_idx"
  ON "discipline_reports"("parentRespondedById");
