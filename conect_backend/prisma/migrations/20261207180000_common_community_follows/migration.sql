CREATE TABLE "CommunityFollow" (
    "id" TEXT NOT NULL,
    "followerKey" TEXT NOT NULL,
    "followingKey" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "CommunityFollow_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "CommunityFollow_followerKey_followingKey_key"
ON "CommunityFollow"("followerKey", "followingKey");

CREATE INDEX "CommunityFollow_followerKey_createdAt_idx"
ON "CommunityFollow"("followerKey", "createdAt");

CREATE INDEX "CommunityFollow_followingKey_createdAt_idx"
ON "CommunityFollow"("followingKey", "createdAt");
