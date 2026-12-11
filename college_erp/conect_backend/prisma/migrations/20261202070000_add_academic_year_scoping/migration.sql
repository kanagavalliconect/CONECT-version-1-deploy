-- Academic Year & Semester data scoping (non-destructive, additive only)
-- Adds nullable academicYearId FKs to attendance/fee/result/enrollment tables,
-- backfills them from existing string labels + date ranges, and reports (does not
-- force-assign) records that cannot be mapped. No tables are dropped or recreated.

-- AlterTable
ALTER TABLE "PeriodAttendance" ADD COLUMN     "academicYearId" TEXT;

-- AlterTable
ALTER TABLE "ResultSummary" ADD COLUMN     "academicYearId" TEXT;

-- AlterTable
ALTER TABLE "StudentAttendance" ADD COLUMN     "academicYearId" TEXT;

-- AlterTable
ALTER TABLE "StudentEnrollment" ADD COLUMN     "academicYearId" TEXT,
ADD COLUMN     "courseOfferingId" TEXT;

-- AlterTable
ALTER TABLE "StudentFee" ADD COLUMN     "academicYearId" TEXT;

-- CreateIndex
CREATE INDEX "PeriodAttendance_collegeId_academicYearId_idx" ON "PeriodAttendance"("collegeId", "academicYearId");

-- CreateIndex
CREATE INDEX "PeriodAttendance_academicYearId_idx" ON "PeriodAttendance"("academicYearId");

-- CreateIndex
CREATE INDEX "ResultSummary_collegeId_academicYearId_idx" ON "ResultSummary"("collegeId", "academicYearId");

-- CreateIndex
CREATE INDEX "ResultSummary_academicYearId_idx" ON "ResultSummary"("academicYearId");

-- CreateIndex
CREATE INDEX "StudentAttendance_collegeId_academicYearId_idx" ON "StudentAttendance"("collegeId", "academicYearId");

-- CreateIndex
CREATE INDEX "StudentAttendance_academicYearId_idx" ON "StudentAttendance"("academicYearId");

-- CreateIndex
CREATE INDEX "StudentEnrollment_collegeId_academicYearId_idx" ON "StudentEnrollment"("collegeId", "academicYearId");

-- CreateIndex
CREATE INDEX "StudentEnrollment_academicYearId_idx" ON "StudentEnrollment"("academicYearId");

-- CreateIndex
CREATE INDEX "StudentFee_collegeId_academicYearId_idx" ON "StudentFee"("collegeId", "academicYearId");

-- CreateIndex
CREATE INDEX "StudentFee_academicYearId_idx" ON "StudentFee"("academicYearId");

-- ── Backfill (data only; safe to re-run) ──────────────────────────────────
-- Enrollments: map by (collegeId, academicYear string) -> AcademicYear.id.
UPDATE "StudentEnrollment" e
SET "academicYearId" = ay.id
FROM "AcademicYear" ay
WHERE ay."collegeId" = e."collegeId" AND ay.name = e."academicYear"
  AND e."academicYearId" IS NULL;

-- Fees: map by (collegeId, academicYear string) -> AcademicYear.id.
-- Unmatched rows (e.g. "2099-2100") are intentionally left NULL and reported below.
UPDATE "StudentFee" f
SET "academicYearId" = ay.id
FROM "AcademicYear" ay
WHERE ay."collegeId" = f."collegeId" AND ay.name = f."academicYear"
  AND f."academicYearId" IS NULL;

-- Results: map by (collegeId, academicYear string) -> AcademicYear.id.
UPDATE "ResultSummary" r
SET "academicYearId" = ay.id
FROM "AcademicYear" ay
WHERE ay."collegeId" = r."collegeId" AND ay.name = r."academicYear"
  AND r."academicYearId" IS NULL;

-- Attendance: map by college + date falling inside the academic year window.
UPDATE "StudentAttendance" a
SET "academicYearId" = ay.id
FROM "AcademicYear" ay
WHERE ay."collegeId" = a."collegeId"
  AND a."date" >= ay."startDate" AND a."date" <= ay."endDate"
  AND a."academicYearId" IS NULL;

UPDATE "PeriodAttendance" p
SET "academicYearId" = ay.id
FROM "AcademicYear" ay
WHERE ay."collegeId" = p."collegeId"
  AND p."date" >= ay."startDate" AND p."date" <= ay."endDate"
  AND p."academicYearId" IS NULL;

-- Backfill courseOfferingId on enrollments that already carry a semester.
UPDATE "StudentEnrollment" e
SET "courseOfferingId" = s."courseOfferingId"
FROM "Semester" s
WHERE s.id = e."semesterId" AND e."courseOfferingId" IS NULL;

-- ── Report (not assign) records that could not be mapped ──────────────────
-- These are surfaced here for the operator; they remain NULL by design.
DO $$
DECLARE
  unmapped_count INTEGER;
BEGIN
  SELECT count(*) INTO unmapped_count FROM "StudentFee" WHERE "academicYearId" IS NULL;
  IF unmapped_count > 0 THEN
    RAISE WARNING 'ACADEMIC_YEAR_BACKFILL: % StudentFee row(s) could not be mapped and were left NULL (see log).', unmapped_count;
  END IF;
  SELECT count(*) INTO unmapped_count FROM "StudentEnrollment" WHERE "academicYearId" IS NULL;
  IF unmapped_count > 0 THEN
    RAISE WARNING 'ACADEMIC_YEAR_BACKFILL: % StudentEnrollment row(s) could not be mapped and were left NULL.', unmapped_count;
  END IF;
  SELECT count(*) INTO unmapped_count FROM "StudentAttendance" WHERE "academicYearId" IS NULL;
  IF unmapped_count > 0 THEN
    RAISE WARNING 'ACADEMIC_YEAR_BACKFILL: % StudentAttendance row(s) fell outside any academic year window and were left NULL.', unmapped_count;
  END IF;
END $$;

-- ── Referential integrity ─────────────────────────────────────────────────
-- AddForeignKey
ALTER TABLE "StudentEnrollment" ADD CONSTRAINT "StudentEnrollment_courseOfferingId_fkey" FOREIGN KEY ("courseOfferingId") REFERENCES "CourseOffering"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "StudentEnrollment" ADD CONSTRAINT "StudentEnrollment_academicYearId_fkey" FOREIGN KEY ("academicYearId") REFERENCES "AcademicYear"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "StudentAttendance" ADD CONSTRAINT "StudentAttendance_academicYearId_fkey" FOREIGN KEY ("academicYearId") REFERENCES "AcademicYear"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PeriodAttendance" ADD CONSTRAINT "PeriodAttendance_academicYearId_fkey" FOREIGN KEY ("academicYearId") REFERENCES "AcademicYear"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "StudentFee" ADD CONSTRAINT "StudentFee_academicYearId_fkey" FOREIGN KEY ("academicYearId") REFERENCES "AcademicYear"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ResultSummary" ADD CONSTRAINT "ResultSummary_academicYearId_fkey" FOREIGN KEY ("academicYearId") REFERENCES "AcademicYear"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- ── Prevent conflicting active enrollments per student ────────────────────
-- A student may have many historical enrollments, but at most one ACTIVE one.
CREATE UNIQUE INDEX "StudentEnrollment_one_active_per_student"
  ON "StudentEnrollment" ("studentId")
  WHERE "isActive" = true;