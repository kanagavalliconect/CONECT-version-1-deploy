ALTER TABLE "CommunityFollow"
ADD COLUMN "status" TEXT NOT NULL DEFAULT 'ACCEPTED';

CREATE INDEX "CommunityFollow_followingKey_status_createdAt_idx"
ON "CommunityFollow"("followingKey", "status", "createdAt");
