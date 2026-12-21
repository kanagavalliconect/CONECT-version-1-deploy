CREATE TABLE "LessonPlan" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "classRoomId" TEXT NOT NULL,
    "subjectId" TEXT NOT NULL,
    "teacherId" TEXT NOT NULL,
    "academicYear" TEXT NOT NULL,
    "term" TEXT,
    "unitName" TEXT,
    "chapterName" TEXT,
    "topic" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "content" JSONB NOT NULL,
    "attachmentUrls" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "plannedStartDate" TIMESTAMP(3) NOT NULL,
    "plannedEndDate" TIMESTAMP(3) NOT NULL,
    "periods" INTEGER NOT NULL DEFAULT 1,
    "approvalStatus" TEXT NOT NULL DEFAULT 'DRAFT',
    "executionStatus" TEXT NOT NULL DEFAULT 'NOT_STARTED',
    "submittedAt" TIMESTAMP(3),
    "reviewedAt" TIMESTAMP(3),
    "reviewedById" TEXT,
    "reviewRemarks" TEXT,
    "actualCompletedAt" TIMESTAMP(3),
    "teachingNotes" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "LessonPlan_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "LessonPlanHistory" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "actorId" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "remarks" TEXT,
    "snapshot" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "LessonPlanHistory_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "LessonPlan_schoolId_academicYear_approvalStatus_idx" ON "LessonPlan"("schoolId", "academicYear", "approvalStatus");
CREATE INDEX "LessonPlan_schoolId_classRoomId_plannedStartDate_idx" ON "LessonPlan"("schoolId", "classRoomId", "plannedStartDate");
CREATE INDEX "LessonPlan_schoolId_subjectId_plannedStartDate_idx" ON "LessonPlan"("schoolId", "subjectId", "plannedStartDate");
CREATE INDEX "LessonPlan_teacherId_approvalStatus_idx" ON "LessonPlan"("teacherId", "approvalStatus");
CREATE INDEX "LessonPlanHistory_lessonPlanId_createdAt_idx" ON "LessonPlanHistory"("lessonPlanId", "createdAt");
CREATE INDEX "LessonPlanHistory_actorId_createdAt_idx" ON "LessonPlanHistory"("actorId", "createdAt");

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanHistory" ADD CONSTRAINT "LessonPlanHistory_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanHistory" ADD CONSTRAINT "LessonPlanHistory_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "LessonPlanTerm" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "academicYear" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "startDate" TIMESTAMP(3) NOT NULL,
    "endDate" TIMESTAMP(3) NOT NULL,
    "submissionDeadline" TIMESTAMP(3),
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "LessonPlanTerm_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "LessonPlanTerm_schoolId_academicYear_name_key" ON "LessonPlanTerm"("schoolId", "academicYear", "name");
CREATE INDEX "LessonPlanTerm_schoolId_academicYear_isActive_idx" ON "LessonPlanTerm"("schoolId", "academicYear", "isActive");
ALTER TABLE "LessonPlanTerm" ADD CONSTRAINT "LessonPlanTerm_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "LessonPlanTemplate" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "content" JSONB NOT NULL,
    "createdById" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "LessonPlanTemplate_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "LessonPlanTemplate_schoolId_name_key" ON "LessonPlanTemplate"("schoolId", "name");
CREATE INDEX "LessonPlanTemplate_schoolId_createdAt_idx" ON "LessonPlanTemplate"("schoolId", "createdAt");
ALTER TABLE "LessonPlanTemplate" ADD CONSTRAINT "LessonPlanTemplate_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanTemplate" ADD CONSTRAINT "LessonPlanTemplate_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "LessonPlanObjective" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "description" TEXT NOT NULL,
    "sortOrder" INTEGER NOT NULL DEFAULT 0, CONSTRAINT "LessonPlanObjective_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "LessonPlanResource" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "kind" TEXT NOT NULL,
    "title" TEXT NOT NULL, "url" TEXT, "sortOrder" INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT "LessonPlanResource_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "LessonPlanActivity" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "category" TEXT NOT NULL,
    "description" TEXT NOT NULL, "sortOrder" INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT "LessonPlanActivity_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "LessonPlanAssessment" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "method" TEXT NOT NULL,
    "description" TEXT, "sortOrder" INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT "LessonPlanAssessment_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "LessonPlanApproval" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "reviewerId" TEXT NOT NULL,
    "decision" TEXT NOT NULL, "remarks" TEXT, "decidedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "LessonPlanApproval_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "LessonPlanProgress" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "teacherId" TEXT NOT NULL,
    "status" TEXT NOT NULL, "actualCompletedAt" TIMESTAMP(3), "teachingNotes" TEXT,
    "studentUnderstanding" TEXT, "learningDifficulties" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "LessonPlanProgress_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "LessonPlanAttachment" (
    "id" TEXT NOT NULL, "lessonPlanId" TEXT NOT NULL, "uploaderId" TEXT NOT NULL,
    "fileName" TEXT NOT NULL, "fileUrl" TEXT NOT NULL, "mimeType" TEXT, "fileSize" INTEGER,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "LessonPlanAttachment_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "LessonPlanObjective_lessonPlanId_sortOrder_idx" ON "LessonPlanObjective"("lessonPlanId", "sortOrder");
CREATE INDEX "LessonPlanResource_lessonPlanId_kind_sortOrder_idx" ON "LessonPlanResource"("lessonPlanId", "kind", "sortOrder");
CREATE INDEX "LessonPlanActivity_lessonPlanId_category_sortOrder_idx" ON "LessonPlanActivity"("lessonPlanId", "category", "sortOrder");
CREATE INDEX "LessonPlanAssessment_lessonPlanId_sortOrder_idx" ON "LessonPlanAssessment"("lessonPlanId", "sortOrder");
CREATE INDEX "LessonPlanApproval_lessonPlanId_decidedAt_idx" ON "LessonPlanApproval"("lessonPlanId", "decidedAt");
CREATE INDEX "LessonPlanProgress_lessonPlanId_createdAt_idx" ON "LessonPlanProgress"("lessonPlanId", "createdAt");
CREATE INDEX "LessonPlanAttachment_lessonPlanId_createdAt_idx" ON "LessonPlanAttachment"("lessonPlanId", "createdAt");

ALTER TABLE "LessonPlanObjective" ADD CONSTRAINT "LessonPlanObjective_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanResource" ADD CONSTRAINT "LessonPlanResource_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanActivity" ADD CONSTRAINT "LessonPlanActivity_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanAssessment" ADD CONSTRAINT "LessonPlanAssessment_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanApproval" ADD CONSTRAINT "LessonPlanApproval_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanApproval" ADD CONSTRAINT "LessonPlanApproval_reviewerId_fkey" FOREIGN KEY ("reviewerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanProgress" ADD CONSTRAINT "LessonPlanProgress_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanProgress" ADD CONSTRAINT "LessonPlanProgress_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanAttachment" ADD CONSTRAINT "LessonPlanAttachment_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "LessonPlanAttachment" ADD CONSTRAINT "LessonPlanAttachment_uploaderId_fkey" FOREIGN KEY ("uploaderId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "HomeworkAssignment" ADD COLUMN "lessonPlanId" TEXT;
CREATE INDEX "HomeworkAssignment_lessonPlanId_idx" ON "HomeworkAssignment"("lessonPlanId");
ALTER TABLE "HomeworkAssignment" ADD CONSTRAINT "HomeworkAssignment_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE SET NULL ON UPDATE CASCADE;
