-- Remove the global unique constraint on Subject.code
-- so different colleges can reuse the same subject code (tenant isolation).
-- The tenant-scoped compound constraint @@unique([collegeId, code]) remains.

ALTER TABLE "Subject" DROP CONSTRAINT "Subject_code_key";
