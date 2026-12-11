-- Preserve the existing admission rows while aligning the table with
-- @@map("admission_applications") in the current Prisma schema.
DO $$
BEGIN
  IF to_regclass('public."AdmissionApplication"') IS NOT NULL
     AND to_regclass('public.admission_applications') IS NULL THEN
    ALTER TABLE "AdmissionApplication" RENAME TO admission_applications;
  END IF;
END
$$;

ALTER TABLE public.admission_applications
  ALTER COLUMN email DROP NOT NULL,
  ALTER COLUMN status SET DEFAULT 'PENDING',
  ADD COLUMN IF NOT EXISTS "alternatePhone" TEXT,
  ADD COLUMN IF NOT EXISTS "fatherPhone" TEXT,
  ADD COLUMN IF NOT EXISTS "motherPhone" TEXT,
  ADD COLUMN IF NOT EXISTS "district" TEXT,
  ADD COLUMN IF NOT EXISTS "transferCertificateNo" TEXT,
  ADD COLUMN IF NOT EXISTS "admissionType" TEXT,
  ADD COLUMN IF NOT EXISTS "academicGroup" TEXT,
  ADD COLUMN IF NOT EXISTS "medicalInformation" TEXT,
  ADD COLUMN IF NOT EXISTS "documents" JSONB;
