CREATE TABLE "school_tasks" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "taskCode" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT NOT NULL,
  "category" TEXT NOT NULL DEFAULT 'GENERAL',
  "taskType" TEXT NOT NULL DEFAULT 'GENERAL',
  "priority" TEXT NOT NULL DEFAULT 'MEDIUM',
  "status" TEXT NOT NULL DEFAULT 'ASSIGNED',
  "subject" TEXT,
  "academicYear" TEXT,
  "classRoomIds" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "startAt" TIMESTAMP(3),
  "dueAt" TIMESTAMP(3),
  "instructions" TEXT,
  "attachmentData" JSONB,
  "checklist" JSONB,
  "target" JSONB,
  "allowSubmission" BOOLEAN NOT NULL DEFAULT true,
  "allowComments" BOOLEAN NOT NULL DEFAULT true,
  "enableReminder" BOOLEAN NOT NULL DEFAULT true,
  "visibility" TEXT NOT NULL DEFAULT 'ASSIGNEES',
  "recurringRule" TEXT,
  "recurrenceNextCreatedAt" TIMESTAMP(3),
  "dependencyIds" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "createdById" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "school_tasks_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_tasks_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "school_tasks_schoolId_taskCode_key" ON "school_tasks"("schoolId", "taskCode");
CREATE INDEX "school_tasks_schoolId_status_dueAt_idx" ON "school_tasks"("schoolId", "status", "dueAt");
CREATE INDEX "school_tasks_schoolId_createdAt_idx" ON "school_tasks"("schoolId", "createdAt");

CREATE TABLE "school_task_assignments" (
  "id" TEXT NOT NULL,
  "taskId" TEXT NOT NULL,
  "assigneeId" TEXT NOT NULL,
  "studentProfileId" TEXT,
  "classRoomId" TEXT,
  "status" TEXT NOT NULL DEFAULT 'ASSIGNED',
  "progress" INTEGER NOT NULL DEFAULT 0,
  "acknowledgedAt" TIMESTAMP(3),
  "startedAt" TIMESTAMP(3),
  "submittedAt" TIMESTAMP(3),
  "completedAt" TIMESTAMP(3),
  "dueAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "school_task_assignments_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_task_assignments_taskId_fkey" FOREIGN KEY ("taskId") REFERENCES "school_tasks"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "school_task_assignments_taskId_assigneeId_key" ON "school_task_assignments"("taskId", "assigneeId");
CREATE INDEX "school_task_assignments_assigneeId_status_dueAt_idx" ON "school_task_assignments"("assigneeId", "status", "dueAt");
CREATE INDEX "school_task_assignments_classRoomId_status_idx" ON "school_task_assignments"("classRoomId", "status");

CREATE TABLE "school_task_submissions" (
  "id" TEXT NOT NULL,
  "taskId" TEXT NOT NULL,
  "assignmentId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'SUBMITTED',
  "files" JSONB,
  "comment" TEXT,
  "feedback" TEXT,
  "marks" DOUBLE PRECISION,
  "revision" INTEGER NOT NULL DEFAULT 1,
  "submittedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "reviewedAt" TIMESTAMP(3),
  "reviewedById" TEXT,
  CONSTRAINT "school_task_submissions_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_task_submissions_taskId_fkey" FOREIGN KEY ("taskId") REFERENCES "school_tasks"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "school_task_submissions_assignmentId_fkey" FOREIGN KEY ("assignmentId") REFERENCES "school_task_assignments"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "school_task_submissions_taskId_status_submittedAt_idx" ON "school_task_submissions"("taskId", "status", "submittedAt");
CREATE INDEX "school_task_submissions_assignmentId_submittedAt_idx" ON "school_task_submissions"("assignmentId", "submittedAt");

CREATE TABLE "school_task_attachments" (
  "id" TEXT NOT NULL,
  "taskId" TEXT NOT NULL,
  "assignmentId" TEXT,
  "uploadedById" TEXT NOT NULL,
  "fileKey" TEXT NOT NULL,
  "fileName" TEXT NOT NULL,
  "contentType" TEXT NOT NULL,
  "sizeBytes" INTEGER NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "school_task_attachments_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_task_attachments_taskId_fkey" FOREIGN KEY ("taskId") REFERENCES "school_tasks"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "school_task_attachments_assignmentId_fkey" FOREIGN KEY ("assignmentId") REFERENCES "school_task_assignments"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "school_task_attachments_taskId_createdAt_idx" ON "school_task_attachments"("taskId", "createdAt");
CREATE INDEX "school_task_attachments_assignmentId_createdAt_idx" ON "school_task_attachments"("assignmentId", "createdAt");

CREATE TABLE "school_task_comments" (
  "id" TEXT NOT NULL,
  "taskId" TEXT NOT NULL,
  "assignmentId" TEXT,
  "authorId" TEXT NOT NULL,
  "body" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "school_task_comments_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_task_comments_taskId_fkey" FOREIGN KEY ("taskId") REFERENCES "school_tasks"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "school_task_comments_assignmentId_fkey" FOREIGN KEY ("assignmentId") REFERENCES "school_task_assignments"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "school_task_comments_taskId_createdAt_idx" ON "school_task_comments"("taskId", "createdAt");

CREATE TABLE "school_task_activities" (
  "id" TEXT NOT NULL,
  "taskId" TEXT NOT NULL,
  "actorId" TEXT NOT NULL,
  "action" TEXT NOT NULL,
  "details" JSONB,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "school_task_activities_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_task_activities_taskId_fkey" FOREIGN KEY ("taskId") REFERENCES "school_tasks"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "school_task_activities_taskId_createdAt_idx" ON "school_task_activities"("taskId", "createdAt");

CREATE TABLE "school_task_templates" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT NOT NULL,
  "category" TEXT NOT NULL DEFAULT 'GENERAL',
  "taskType" TEXT NOT NULL DEFAULT 'GENERAL',
  "priority" TEXT NOT NULL DEFAULT 'MEDIUM',
  "subject" TEXT,
  "instructions" TEXT,
  "checklist" JSONB,
  "createdById" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "school_task_templates_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_task_templates_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "school_task_templates_schoolId_name_idx" ON "school_task_templates"("schoolId", "name");
