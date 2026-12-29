CREATE TABLE "SchoolFeedback" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "submittedById" TEXT NOT NULL,
    "submittedByRole" "Role" NOT NULL,
    "relatedStudentId" TEXT,
    "assignedToId" TEXT,
    "category" TEXT NOT NULL,
    "subject" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "rating" INTEGER,
    "anonymous" BOOLEAN NOT NULL DEFAULT false,
    "priority" TEXT NOT NULL DEFAULT 'NORMAL',
    "status" TEXT NOT NULL DEFAULT 'NEW',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolFeedback_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolFeedbackMessage" (
    "id" TEXT NOT NULL,
    "feedbackId" TEXT NOT NULL,
    "authorId" TEXT NOT NULL,
    "body" TEXT NOT NULL,
    "internal" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolFeedbackMessage_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolFeedbackHistory" (
    "id" TEXT NOT NULL,
    "feedbackId" TEXT NOT NULL,
    "actorId" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "details" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolFeedbackHistory_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "SchoolFeedback_schoolId_status_createdAt_idx" ON "SchoolFeedback"("schoolId", "status", "createdAt");
CREATE INDEX "SchoolFeedback_schoolId_submittedById_createdAt_idx" ON "SchoolFeedback"("schoolId", "submittedById", "createdAt");
CREATE INDEX "SchoolFeedback_schoolId_assignedToId_status_idx" ON "SchoolFeedback"("schoolId", "assignedToId", "status");
CREATE INDEX "SchoolFeedback_relatedStudentId_idx" ON "SchoolFeedback"("relatedStudentId");
CREATE INDEX "SchoolFeedbackMessage_feedbackId_createdAt_idx" ON "SchoolFeedbackMessage"("feedbackId", "createdAt");
CREATE INDEX "SchoolFeedbackHistory_feedbackId_createdAt_idx" ON "SchoolFeedbackHistory"("feedbackId", "createdAt");

ALTER TABLE "SchoolFeedback" ADD CONSTRAINT "SchoolFeedback_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedback" ADD CONSTRAINT "SchoolFeedback_submittedById_fkey" FOREIGN KEY ("submittedById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedback" ADD CONSTRAINT "SchoolFeedback_relatedStudentId_fkey" FOREIGN KEY ("relatedStudentId") REFERENCES "StudentProfile"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedback" ADD CONSTRAINT "SchoolFeedback_assignedToId_fkey" FOREIGN KEY ("assignedToId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedbackMessage" ADD CONSTRAINT "SchoolFeedbackMessage_feedbackId_fkey" FOREIGN KEY ("feedbackId") REFERENCES "SchoolFeedback"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedbackMessage" ADD CONSTRAINT "SchoolFeedbackMessage_authorId_fkey" FOREIGN KEY ("authorId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedbackHistory" ADD CONSTRAINT "SchoolFeedbackHistory_feedbackId_fkey" FOREIGN KEY ("feedbackId") REFERENCES "SchoolFeedback"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolFeedbackHistory" ADD CONSTRAINT "SchoolFeedbackHistory_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
