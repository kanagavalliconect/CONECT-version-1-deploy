-- Fields used by bulk fee assignment and assignment history.
ALTER TABLE "Fee"
ADD COLUMN IF NOT EXISTS "category" TEXT NOT NULL DEFAULT 'OTHER';

ALTER TABLE "Fee"
ADD COLUMN IF NOT EXISTS "assignmentBatchId" TEXT;

CREATE INDEX IF NOT EXISTS "Fee_schoolId_assignmentBatchId_idx"
ON "Fee"("schoolId", "assignmentBatchId");
