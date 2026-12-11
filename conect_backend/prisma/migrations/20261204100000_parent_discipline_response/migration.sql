DO $$
BEGIN
  CREATE TYPE "DisciplineStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END
$$;

DO $$
BEGIN
  CREATE TYPE "DisciplineParentResponseStatus" AS ENUM ('SOLVED', 'NOT_SOLVED');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END
$$;

CREATE TABLE IF NOT EXISTS "discipline_reports" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentId" TEXT NOT NULL,
  "teacherId" TEXT NOT NULL,
  "photoUrl" TEXT NOT NULL,
  "photoPublicId" TEXT,
  "reason" TEXT NOT NULL,
  "description" TEXT,
  "status" "DisciplineStatus" NOT NULL DEFAULT 'PENDING',
  "reviewedById" TEXT,
  "adminRemarks" TEXT,
  "reviewedAt" TIMESTAMP(3),
  "parentResponseStatus" "DisciplineParentResponseStatus",
  "parentResponseMessage" TEXT,
  "parentRespondedAt" TIMESTAMP(3),
  "parentRespondedById" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "discipline_reports_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "discipline_reports_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "discipline_reports_studentId_fkey" FOREIGN KEY ("studentId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "discipline_reports_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "discipline_reports_reviewedById_fkey" FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "discipline_reports_parentRespondedById_fkey" FOREIGN KEY ("parentRespondedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS "discipline_reports_schoolId_status_createdAt_idx" ON "discipline_reports"("schoolId", "status", "createdAt");
CREATE INDEX IF NOT EXISTS "discipline_reports_studentId_status_idx" ON "discipline_reports"("studentId", "status");
CREATE INDEX IF NOT EXISTS "discipline_reports_teacherId_createdAt_idx" ON "discipline_reports"("teacherId", "createdAt");
CREATE INDEX IF NOT EXISTS "discipline_reports_reviewedById_idx" ON "discipline_reports"("reviewedById");
CREATE INDEX IF NOT EXISTS "discipline_reports_parentRespondedById_idx" ON "discipline_reports"("parentRespondedById");
