CREATE TABLE "CommunityEventRsvp" (
    "id" TEXT NOT NULL,
    "eventKey" TEXT NOT NULL,
    "actorKey" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "CommunityEventRsvp_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "CommunityEventRsvp_eventKey_actorKey_key"
    ON "CommunityEventRsvp"("eventKey", "actorKey");

CREATE INDEX "CommunityEventRsvp_eventKey_createdAt_idx"
    ON "CommunityEventRsvp"("eventKey", "createdAt");

CREATE INDEX "CommunityEventRsvp_actorKey_createdAt_idx"
    ON "CommunityEventRsvp"("actorKey", "createdAt");
