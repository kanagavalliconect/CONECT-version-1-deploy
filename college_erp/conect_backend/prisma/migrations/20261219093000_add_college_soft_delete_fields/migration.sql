-- Add soft-delete fields to College model
-- isActive: whether the college is active (soft-delete flag)
-- deletedAt: timestamp when the college was soft-deleted
-- deletedBy: user ID who performed the soft delete

ALTER TABLE "College" ADD COLUMN "isActive" BOOLEAN NOT NULL DEFAULT true;
ALTER TABLE "College" ADD COLUMN "deletedAt" TIMESTAMP(3);
ALTER TABLE "College" ADD COLUMN "deletedBy" TEXT;

-- Index for efficient active-college queries
CREATE INDEX "College_isActive_idx" ON "College"("isActive");
