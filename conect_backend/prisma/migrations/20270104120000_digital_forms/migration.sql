CREATE TABLE "digital_forms" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "category" TEXT NOT NULL DEFAULT 'General',
  "status" TEXT NOT NULL DEFAULT 'DRAFT',
  "targetRoles" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "classRoomIds" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "targetUserIds" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "questions" JSONB NOT NULL,
  "allowMultiple" BOOLEAN NOT NULL DEFAULT false,
  "allowEdit" BOOLEAN NOT NULL DEFAULT false,
  "maxResponses" INTEGER,
  "startsAt" TIMESTAMP(3),
  "deadline" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "digital_forms_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "digital_form_submissions" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "formId" TEXT NOT NULL,
  "submittedById" TEXT NOT NULL,
  "studentId" TEXT,
  "answers" JSONB NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'SUBMITTED',
  "internalNote" TEXT,
  "reviewedById" TEXT,
  "reviewedAt" TIMESTAMP(3),
  "submittedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "digital_form_submissions_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "digital_forms_schoolId_status_createdAt_idx" ON "digital_forms"("schoolId", "status", "createdAt");
CREATE INDEX "digital_forms_createdById_status_idx" ON "digital_forms"("createdById", "status");
CREATE INDEX "digital_form_submissions_schoolId_formId_status_idx" ON "digital_form_submissions"("schoolId", "formId", "status");
CREATE INDEX "digital_form_submissions_submittedById_submittedAt_idx" ON "digital_form_submissions"("submittedById", "submittedAt");
CREATE INDEX "digital_form_submissions_studentId_submittedAt_idx" ON "digital_form_submissions"("studentId", "submittedAt");
ALTER TABLE "digital_forms" ADD CONSTRAINT "digital_forms_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "digital_forms" ADD CONSTRAINT "digital_forms_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "digital_form_submissions" ADD CONSTRAINT "digital_form_submissions_formId_fkey" FOREIGN KEY ("formId") REFERENCES "digital_forms"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "digital_form_submissions" ADD CONSTRAINT "digital_form_submissions_submittedById_fkey" FOREIGN KEY ("submittedById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "digital_form_submissions" ADD CONSTRAINT "digital_form_submissions_reviewedById_fkey" FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
