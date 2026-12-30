-- CreateEnum
CREATE TYPE "LessonPlanApprovalStatus" AS ENUM ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'APPROVED', 'REVISION_REQUESTED', 'REJECTED');

-- CreateEnum
CREATE TYPE "LessonPlanExecutionStatus" AS ENUM ('NOT_STARTED', 'IN_PROGRESS', 'COMPLETED', 'OVERDUE');

-- CreateTable
CREATE TABLE "LessonPlan" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "academicYearId" TEXT NOT NULL,
    "termId" TEXT,
    "courseOfferingId" TEXT NOT NULL,
    "semesterId" TEXT NOT NULL,
    "subjectId" TEXT NOT NULL,
    "staffId" TEXT NOT NULL,
    "batchDivision" TEXT NOT NULL,
    "unit" TEXT,
    "chapter" TEXT,
    "topic" TEXT NOT NULL,
    "lessonTitle" TEXT,
    "learningObjectives" TEXT,
    "previousKnowledge" TEXT,
    "teachingMethodology" TEXT,
    "teachingAids" TEXT,
    "learningMaterials" TEXT,
    "classroomActivities" TEXT,
    "studentActivities" TEXT,
    "homework" TEXT,
    "assessmentMethod" TEXT,
    "expectedLearningOutcomes" TEXT,
    "plannedStartDate" TIMESTAMP(3) NOT NULL,
    "plannedEndDate" TIMESTAMP(3) NOT NULL,
    "numberOfPeriods" INTEGER,
    "referenceMaterials" TEXT,
    "submissionDate" TIMESTAMP(3),
    "approvalStatus" "LessonPlanApprovalStatus" NOT NULL DEFAULT 'DRAFT',
    "executionStatus" "LessonPlanExecutionStatus" NOT NULL DEFAULT 'NOT_STARTED',
    "adminComments" TEXT,
    "facultyComments" TEXT,
    "revisionCount" INTEGER NOT NULL DEFAULT 0,
    "submissionDeadline" TIMESTAMP(3),
    "actualCompletionDate" TIMESTAMP(3),
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "LessonPlan_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanObjective" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "order" INTEGER NOT NULL DEFAULT 1,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanObjective_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanResource" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "type" TEXT,
    "url" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanResource_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanActivity" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "order" INTEGER NOT NULL DEFAULT 1,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanActivity_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanAssessment" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "type" TEXT,
    "description" TEXT,
    "marks" INTEGER,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanAssessment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanAttachment" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "fileName" TEXT NOT NULL,
    "fileUrl" TEXT NOT NULL,
    "fileSize" INTEGER,
    "mimeType" TEXT,
    "uploadedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanAttachment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanApproval" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "status" "LessonPlanApprovalStatus" NOT NULL,
    "remarks" TEXT,
    "reviewedBy" TEXT,
    "reviewedByName" TEXT,
    "reviewedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanApproval_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanProgress" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "status" "LessonPlanExecutionStatus" NOT NULL DEFAULT 'NOT_STARTED',
    "startedAt" TIMESTAMP(3),
    "completedAt" TIMESTAMP(3),
    "actualCompletionDate" TIMESTAMP(3),
    "teachingNotes" TEXT,
    "studentUnderstanding" TEXT,
    "learningDifficulties" TEXT,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "LessonPlanProgress_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "LessonPlanHistory" (
    "id" TEXT NOT NULL,
    "lessonPlanId" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "actorId" TEXT,
    "actorName" TEXT,
    "actorRole" TEXT,
    "metadata" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "LessonPlanHistory_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "LessonPlan_collegeId_idx" ON "LessonPlan"("collegeId");
CREATE INDEX "LessonPlan_collegeId_staffId_idx" ON "LessonPlan"("collegeId", "staffId");
CREATE INDEX "LessonPlan_collegeId_subjectId_idx" ON "LessonPlan"("collegeId", "subjectId");
CREATE INDEX "LessonPlan_collegeId_semesterId_idx" ON "LessonPlan"("collegeId", "semesterId");
CREATE INDEX "LessonPlan_collegeId_courseOfferingId_idx" ON "LessonPlan"("collegeId", "courseOfferingId");
CREATE INDEX "LessonPlan_collegeId_approvalStatus_idx" ON "LessonPlan"("collegeId", "approvalStatus");
CREATE INDEX "LessonPlan_collegeId_executionStatus_idx" ON "LessonPlan"("collegeId", "executionStatus");
CREATE INDEX "LessonPlan_collegeId_plannedStartDate_idx" ON "LessonPlan"("collegeId", "plannedStartDate");

CREATE INDEX "LessonPlanObjective_lessonPlanId_idx" ON "LessonPlanObjective"("lessonPlanId");
CREATE INDEX "LessonPlanResource_lessonPlanId_idx" ON "LessonPlanResource"("lessonPlanId");
CREATE INDEX "LessonPlanActivity_lessonPlanId_idx" ON "LessonPlanActivity"("lessonPlanId");
CREATE INDEX "LessonPlanAssessment_lessonPlanId_idx" ON "LessonPlanAssessment"("lessonPlanId");
CREATE INDEX "LessonPlanAttachment_lessonPlanId_idx" ON "LessonPlanAttachment"("lessonPlanId");
CREATE INDEX "LessonPlanApproval_lessonPlanId_idx" ON "LessonPlanApproval"("lessonPlanId");
CREATE INDEX "LessonPlanHistory_lessonPlanId_idx" ON "LessonPlanHistory"("lessonPlanId");

-- CreateIndex
CREATE UNIQUE INDEX "LessonPlanProgress_lessonPlanId_key" ON "LessonPlanProgress"("lessonPlanId");

-- AddForeignKey
ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_collegeId_fkey" FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_academicYearId_fkey" FOREIGN KEY ("academicYearId") REFERENCES "AcademicYear"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_termId_fkey" FOREIGN KEY ("termId") REFERENCES "Term"("id") ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_courseOfferingId_fkey" FOREIGN KEY ("courseOfferingId") REFERENCES "CourseOffering"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_semesterId_fkey" FOREIGN KEY ("semesterId") REFERENCES "Semester"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlan" ADD CONSTRAINT "LessonPlan_staffId_fkey" FOREIGN KEY ("staffId") REFERENCES "Staff"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanObjective" ADD CONSTRAINT "LessonPlanObjective_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanResource" ADD CONSTRAINT "LessonPlanResource_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanActivity" ADD CONSTRAINT "LessonPlanActivity_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanAssessment" ADD CONSTRAINT "LessonPlanAssessment_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanAttachment" ADD CONSTRAINT "LessonPlanAttachment_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanApproval" ADD CONSTRAINT "LessonPlanApproval_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanProgress" ADD CONSTRAINT "LessonPlanProgress_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "LessonPlanHistory" ADD CONSTRAINT "LessonPlanHistory_lessonPlanId_fkey" FOREIGN KEY ("lessonPlanId") REFERENCES "LessonPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- Seed lesson_plan module catalog row (idempotent)
INSERT INTO "Module" ("id", "key", "name", "description", "category", "icon", "defaultPrice", "isCore", "displayOrder", "createdAt")
VALUES (gen_random_uuid()::text, 'lesson_plan', 'Lesson Plan', 'Teacher lesson planning, review, approval and progress tracking', 'College', 'menu_book', 0, false, 25, CURRENT_TIMESTAMP)
ON CONFLICT ("key") DO NOTHING;
