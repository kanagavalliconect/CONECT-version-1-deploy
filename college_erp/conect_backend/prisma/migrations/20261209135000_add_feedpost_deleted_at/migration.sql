-- Keep the deployed college database in sync with the FeedPost Prisma model.
ALTER TABLE "FeedPost"
ADD COLUMN IF NOT EXISTS "deletedAt" TIMESTAMP(3);

CREATE INDEX IF NOT EXISTS "FeedPost_deletedAt_idx"
ON "FeedPost"("deletedAt");
