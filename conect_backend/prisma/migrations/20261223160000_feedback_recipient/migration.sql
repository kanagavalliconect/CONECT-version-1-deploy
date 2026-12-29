ALTER TABLE "SchoolFeedback" ADD COLUMN "recipientId" TEXT;

CREATE INDEX "SchoolFeedback_schoolId_recipientId_status_idx"
ON "SchoolFeedback"("schoolId", "recipientId", "status");

ALTER TABLE "SchoolFeedback"
ADD CONSTRAINT "SchoolFeedback_recipientId_fkey"
FOREIGN KEY ("recipientId") REFERENCES "User"("id")
ON DELETE SET NULL ON UPDATE CASCADE;
