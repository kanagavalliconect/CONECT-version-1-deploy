CREATE TABLE "CommunityMessage" (
    "id" TEXT NOT NULL,
    "senderKey" TEXT NOT NULL,
    "recipientKey" TEXT NOT NULL,
    "content" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "readAt" TIMESTAMP(3),
    CONSTRAINT "CommunityMessage_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "CommunityMessage_sender_recipient_created_idx"
    ON "CommunityMessage"("senderKey", "recipientKey", "createdAt");
CREATE INDEX "CommunityMessage_recipient_read_created_idx"
    ON "CommunityMessage"("recipientKey", "readAt", "createdAt");
