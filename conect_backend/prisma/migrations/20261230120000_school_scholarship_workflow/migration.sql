ALTER TABLE "scholarships"
  ADD COLUMN "status" TEXT NOT NULL DEFAULT 'ACTIVE';

UPDATE "scholarships"
SET "status" = CASE WHEN "isActive" THEN 'ACTIVE' ELSE 'INACTIVE' END;

ALTER TABLE "scholarship_applications"
  ADD COLUMN "parentConsent" BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN "teacherVerificationStatus" TEXT NOT NULL DEFAULT 'PENDING',
  ADD COLUMN "teacherRemarks" TEXT,
  ADD COLUMN "teacherVerifiedById" TEXT,
  ADD COLUMN "teacherVerifiedAt" TIMESTAMP(3);
