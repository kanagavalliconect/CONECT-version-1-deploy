CREATE TABLE "scholarships" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "code" TEXT NOT NULL,
  "category" TEXT NOT NULL,
  "description" TEXT NOT NULL,
  "provider" TEXT,
  "academicYear" TEXT NOT NULL,
  "classRoomIds" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "eligibleCategories" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "amount" DOUBLE PRECISION NOT NULL,
  "isFullScholarship" BOOLEAN NOT NULL DEFAULT false,
  "applicationStart" TIMESTAMP(3) NOT NULL,
  "deadline" TIMESTAMP(3) NOT NULL,
  "eligibility" JSONB,
  "requiredDocuments" JSONB,
  "seats" INTEGER,
  "terms" TEXT,
  "contact" TEXT,
  "isActive" BOOLEAN NOT NULL DEFAULT true,
  "createdById" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "scholarships_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "scholarship_applications" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "scholarshipId" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "applicantUserId" TEXT NOT NULL,
  "submittedById" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'DRAFT',
  "academicPercentage" DOUBLE PRECISION,
  "familyAnnualIncome" DOUBLE PRECISION,
  "attendancePercent" DOUBLE PRECISION,
  "studentCategory" TEXT,
  "answers" JSONB,
  "documents" JSONB,
  "reviewRemarks" TEXT,
  "rejectionReason" TEXT,
  "disbursedAmount" DOUBLE PRECISION,
  "disbursedAt" TIMESTAMP(3),
  "reviewedById" TEXT,
  "submittedAt" TIMESTAMP(3),
  "reviewedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "scholarship_applications_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "scholarship_recommendations" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "scholarshipId" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "teacherId" TEXT NOT NULL,
  "remarks" TEXT,
  "status" TEXT NOT NULL DEFAULT 'RECOMMENDED',
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "scholarship_recommendations_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "scholarship_audits" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "scholarshipId" TEXT,
  "applicationId" TEXT,
  "actorId" TEXT NOT NULL,
  "action" TEXT NOT NULL,
  "details" JSONB,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "scholarship_audits_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "scholarships_schoolId_code_key" ON "scholarships"("schoolId", "code");
CREATE INDEX "scholarships_schoolId_academicYear_isActive_idx" ON "scholarships"("schoolId", "academicYear", "isActive");
CREATE INDEX "scholarships_schoolId_deadline_idx" ON "scholarships"("schoolId", "deadline");
CREATE UNIQUE INDEX "scholarship_applications_scholarshipId_studentProfileId_key" ON "scholarship_applications"("scholarshipId", "studentProfileId");
CREATE INDEX "scholarship_applications_schoolId_status_createdAt_idx" ON "scholarship_applications"("schoolId", "status", "createdAt");
CREATE INDEX "scholarship_applications_studentProfileId_status_idx" ON "scholarship_applications"("studentProfileId", "status");
CREATE UNIQUE INDEX "scholarship_recommendations_scholarshipId_studentProfileId_teacherId_key" ON "scholarship_recommendations"("scholarshipId", "studentProfileId", "teacherId");
CREATE INDEX "scholarship_recommendations_schoolId_teacherId_createdAt_idx" ON "scholarship_recommendations"("schoolId", "teacherId", "createdAt");
CREATE INDEX "scholarship_audits_schoolId_createdAt_idx" ON "scholarship_audits"("schoolId", "createdAt");
CREATE INDEX "scholarship_audits_applicationId_createdAt_idx" ON "scholarship_audits"("applicationId", "createdAt");
ALTER TABLE "scholarships" ADD CONSTRAINT "scholarships_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarships" ADD CONSTRAINT "scholarships_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "scholarship_applications" ADD CONSTRAINT "scholarship_applications_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_applications" ADD CONSTRAINT "scholarship_applications_scholarshipId_fkey" FOREIGN KEY ("scholarshipId") REFERENCES "scholarships"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_applications" ADD CONSTRAINT "scholarship_applications_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_applications" ADD CONSTRAINT "scholarship_applications_applicantUserId_fkey" FOREIGN KEY ("applicantUserId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_applications" ADD CONSTRAINT "scholarship_applications_submittedById_fkey" FOREIGN KEY ("submittedById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_applications" ADD CONSTRAINT "scholarship_applications_reviewedById_fkey" FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "scholarship_recommendations" ADD CONSTRAINT "scholarship_recommendations_scholarshipId_fkey" FOREIGN KEY ("scholarshipId") REFERENCES "scholarships"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_recommendations" ADD CONSTRAINT "scholarship_recommendations_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_recommendations" ADD CONSTRAINT "scholarship_recommendations_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_audits" ADD CONSTRAINT "scholarship_audits_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_audits" ADD CONSTRAINT "scholarship_audits_scholarshipId_fkey" FOREIGN KEY ("scholarshipId") REFERENCES "scholarships"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_audits" ADD CONSTRAINT "scholarship_audits_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "scholarship_applications"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "scholarship_audits" ADD CONSTRAINT "scholarship_audits_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
