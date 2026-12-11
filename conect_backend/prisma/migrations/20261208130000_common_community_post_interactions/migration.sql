CREATE TABLE "CommunityPostClap" (
    "id" TEXT NOT NULL,
    "postKey" TEXT NOT NULL,
    "actorKey" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "CommunityPostClap_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "CommunityPostClap_postKey_actorKey_key"
    ON "CommunityPostClap"("postKey", "actorKey");
CREATE INDEX "CommunityPostClap_postKey_createdAt_idx"
    ON "CommunityPostClap"("postKey", "createdAt");

CREATE TABLE "CommunityPostCirculation" (
    "id" TEXT NOT NULL,
    "postKey" TEXT NOT NULL,
    "actorKey" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "CommunityPostCirculation_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "CommunityPostCirculation_postKey_actorKey_key"
    ON "CommunityPostCirculation"("postKey", "actorKey");
CREATE INDEX "CommunityPostCirculation_postKey_createdAt_idx"
    ON "CommunityPostCirculation"("postKey", "createdAt");

CREATE TABLE "CommunityPostComment" (
    "id" TEXT NOT NULL,
    "postKey" TEXT NOT NULL,
    "actorKey" TEXT NOT NULL,
    "content" TEXT NOT NULL,
    "parentId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "CommunityPostComment_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "CommunityPostComment_postKey_createdAt_idx"
    ON "CommunityPostComment"("postKey", "createdAt");
CREATE INDEX "CommunityPostComment_actorKey_createdAt_idx"
    ON "CommunityPostComment"("actorKey", "createdAt");
CREATE INDEX "CommunityPostComment_parentId_idx"
    ON "CommunityPostComment"("parentId");
