-- Remove the global unique constraint on Subject.code
-- so different colleges can reuse the same subject code (tenant isolation).
-- The tenant-scoped compound constraint @@unique([collegeId, code]) remains.

DROP INDEX "Subject_code_key";
