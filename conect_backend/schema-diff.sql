-- CreateEnum
CREATE TYPE "AdmissionApplicationStatus" AS ENUM ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'DOCUMENTS_PENDING', 'DOCUMENTS_VERIFIED', 'ENTRANCE_TEST_SCHEDULED', 'INTERVIEW_SCHEDULED', 'SELECTED', 'WAITLISTED', 'REJECTED', 'APPROVED', 'FEE_PENDING', 'ADMITTED');

-- CreateEnum
CREATE TYPE "AdmissionEnquiryStatus" AS ENUM ('NEW', 'CONTACTED', 'FOLLOW_UP', 'CONVERTED', 'CLOSED');

-- CreateEnum
CREATE TYPE "AdmissionDocumentStatus" AS ENUM ('PENDING', 'VERIFIED', 'REJECTED', 'REUPLOAD_REQUIRED');

-- CreateEnum
CREATE TYPE "AdmissionEvaluationType" AS ENUM ('ENTRANCE_TEST', 'INTERVIEW', 'ACADEMIC_REVIEW');

-- CreateEnum
CREATE TYPE "AdmissionDecision" AS ENUM ('PENDING', 'RECOMMENDED', 'NOT_RECOMMENDED', 'SELECTED', 'REJECTED');

-- CreateEnum
CREATE TYPE "AdmissionExamStatus" AS ENUM ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'PUBLISHED');

-- CreateEnum
CREATE TYPE "AdmissionSupportStatus" AS ENUM ('OPEN', 'IN_PROGRESS', 'WAITING_FOR_STUDENT', 'RESOLVED', 'CLOSED');

-- CreateEnum
CREATE TYPE "AdmissionSupportPriority" AS ENUM ('LOW', 'NORMAL', 'HIGH', 'URGENT');

-- AlterTable
ALTER TABLE "StudentProfile" ADD COLUMN     "admissionApplicationId" TEXT;

-- CreateTable
CREATE TABLE "AdmissionApplication" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "applicationNo" TEXT NOT NULL,
    "academicYear" TEXT NOT NULL,
    "status" "AdmissionApplicationStatus" NOT NULL DEFAULT 'DRAFT',
    "applicantUserId" TEXT,
    "reviewedById" TEXT,
    "firstName" TEXT NOT NULL,
    "lastName" TEXT,
    "email" TEXT NOT NULL,
    "phone" TEXT NOT NULL,
    "dateOfBirth" TIMESTAMP(3),
    "gender" TEXT,
    "bloodGroup" TEXT,
    "nationality" TEXT,
    "photoUrl" TEXT,
    "fatherName" TEXT,
    "motherName" TEXT,
    "fatherOccupation" TEXT,
    "motherOccupation" TEXT,
    "guardianOccupation" TEXT,
    "communicationAddressLine1" TEXT,
    "communicationAddressLine2" TEXT,
    "communicationCity" TEXT,
    "communicationState" TEXT,
    "communicationCountry" TEXT,
    "communicationPincode" TEXT,
    "previousAcademicYear" TEXT,
    "previousInstitutionAddress" TEXT,
    "transferCertificateNumber" TEXT,
    "guardianName" TEXT,
    "guardianRelation" TEXT,
    "guardianPhone" TEXT,
    "guardianEmail" TEXT,
    "addressLine1" TEXT,
    "addressLine2" TEXT,
    "city" TEXT,
    "state" TEXT,
    "country" TEXT NOT NULL DEFAULT 'India',
    "pincode" TEXT,
    "previousSchool" TEXT,
    "previousClass" TEXT,
    "previousBoard" TEXT,
    "previousPercentage" DOUBLE PRECISION,
    "applyingClass" TEXT NOT NULL,
    "applyingSection" TEXT,
    "courseName" TEXT,
    "department" TEXT,
    "additionalDetails" JSONB,
    "remarks" TEXT,
    "rejectionReason" TEXT,
    "submittedAt" TIMESTAMP(3),
    "reviewedAt" TIMESTAMP(3),
    "admittedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionApplication_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionEnquiryHistory" (
    "id" TEXT NOT NULL,
    "enquiryId" TEXT NOT NULL,
    "actorId" TEXT,
    "action" TEXT NOT NULL,
    "remarks" TEXT,
    "metadata" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AdmissionEnquiryHistory_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionEntranceExam" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "applicationId" TEXT NOT NULL,
    "examName" TEXT NOT NULL,
    "scheduledAt" TIMESTAMP(3) NOT NULL,
    "durationMinutes" INTEGER,
    "venue" TEXT,
    "meetingLink" TEXT,
    "instructions" TEXT,
    "maxMarks" DOUBLE PRECISION NOT NULL DEFAULT 100,
    "passMarks" DOUBLE PRECISION,
    "assignedTeacherId" TEXT,
    "marks" DOUBLE PRECISION,
    "remarks" TEXT,
    "evaluatedById" TEXT,
    "evaluatedAt" TIMESTAMP(3),
    "status" "AdmissionExamStatus" NOT NULL DEFAULT 'SCHEDULED',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionEntranceExam_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionSupportRequest" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "studentId" TEXT NOT NULL,
    "applicationId" TEXT,
    "assignedToId" TEXT,
    "subject" TEXT NOT NULL,
    "category" TEXT,
    "description" TEXT NOT NULL,
    "priority" "AdmissionSupportPriority" NOT NULL DEFAULT 'NORMAL',
    "status" "AdmissionSupportStatus" NOT NULL DEFAULT 'OPEN',
    "resolution" TEXT,
    "resolvedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionSupportRequest_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionEnquiry" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "studentName" TEXT NOT NULL,
    "parentName" TEXT,
    "email" TEXT,
    "phone" TEXT NOT NULL,
    "interestedClass" TEXT,
    "academicYear" TEXT NOT NULL,
    "source" TEXT,
    "status" "AdmissionEnquiryStatus" NOT NULL DEFAULT 'NEW',
    "assignedToId" TEXT,
    "followUpAt" TIMESTAMP(3),
    "remarks" TEXT,
    "convertedApplicationId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionEnquiry_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionDocument" (
    "id" TEXT NOT NULL,
    "applicationId" TEXT NOT NULL,
    "documentType" TEXT NOT NULL,
    "fileName" TEXT NOT NULL,
    "fileUrl" TEXT NOT NULL,
    "mimeType" TEXT,
    "fileSize" INTEGER,
    "status" "AdmissionDocumentStatus" NOT NULL DEFAULT 'PENDING',
    "remarks" TEXT,
    "verifiedById" TEXT,
    "verifiedAt" TIMESTAMP(3),
    "uploadedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AdmissionDocument_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionAssignment" (
    "id" TEXT NOT NULL,
    "applicationId" TEXT NOT NULL,
    "teacherId" TEXT NOT NULL,
    "assignedById" TEXT,
    "remarks" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AdmissionAssignment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionEvaluation" (
    "id" TEXT NOT NULL,
    "applicationId" TEXT NOT NULL,
    "teacherId" TEXT NOT NULL,
    "type" "AdmissionEvaluationType" NOT NULL,
    "score" DOUBLE PRECISION,
    "maxScore" DOUBLE PRECISION,
    "decision" "AdmissionDecision" NOT NULL DEFAULT 'PENDING',
    "remarks" TEXT,
    "evaluatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AdmissionEvaluation_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionInterview" (
    "id" TEXT NOT NULL,
    "applicationId" TEXT NOT NULL,
    "scheduledAt" TIMESTAMP(3) NOT NULL,
    "location" TEXT,
    "meetingLink" TEXT,
    "assignedTeacherId" TEXT,
    "status" TEXT NOT NULL DEFAULT 'SCHEDULED',
    "feedback" TEXT,
    "score" DOUBLE PRECISION,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionInterview_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionHistory" (
    "id" TEXT NOT NULL,
    "applicationId" TEXT NOT NULL,
    "actorId" TEXT,
    "action" TEXT NOT NULL,
    "fromStatus" "AdmissionApplicationStatus",
    "toStatus" "AdmissionApplicationStatus",
    "remarks" TEXT,
    "metadata" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AdmissionHistory_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionSetting" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "academicYear" TEXT NOT NULL,
    "applicationOpen" BOOLEAN NOT NULL DEFAULT true,
    "startDate" TIMESTAMP(3),
    "endDate" TIMESTAMP(3),
    "requiredDocuments" JSONB,
    "availableClasses" JSONB,
    "formConfiguration" JSONB,
    "entranceTestRequired" BOOLEAN NOT NULL DEFAULT false,
    "interviewRequired" BOOLEAN NOT NULL DEFAULT false,
    "applicationFee" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionSetting_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "AdmissionSeat" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "academicYear" TEXT NOT NULL,
    "className" TEXT NOT NULL,
    "section" TEXT,
    "capacity" INTEGER NOT NULL,
    "reservedCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AdmissionSeat_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "AdmissionApplication_schoolId_academicYear_status_idx" ON "AdmissionApplication"("schoolId", "academicYear", "status");

-- CreateIndex
CREATE INDEX "AdmissionApplication_schoolId_email_idx" ON "AdmissionApplication"("schoolId", "email");

-- CreateIndex
CREATE INDEX "AdmissionApplication_schoolId_phone_idx" ON "AdmissionApplication"("schoolId", "phone");

-- CreateIndex
CREATE INDEX "AdmissionApplication_applicantUserId_idx" ON "AdmissionApplication"("applicantUserId");

-- CreateIndex
CREATE UNIQUE INDEX "AdmissionApplication_schoolId_applicationNo_key" ON "AdmissionApplication"("schoolId", "applicationNo");

-- CreateIndex
CREATE INDEX "AdmissionEnquiryHistory_enquiryId_createdAt_idx" ON "AdmissionEnquiryHistory"("enquiryId", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionEnquiryHistory_actorId_createdAt_idx" ON "AdmissionEnquiryHistory"("actorId", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionEntranceExam_schoolId_scheduledAt_status_idx" ON "AdmissionEntranceExam"("schoolId", "scheduledAt", "status");

-- CreateIndex
CREATE INDEX "AdmissionEntranceExam_applicationId_scheduledAt_idx" ON "AdmissionEntranceExam"("applicationId", "scheduledAt");

-- CreateIndex
CREATE INDEX "AdmissionEntranceExam_assignedTeacherId_scheduledAt_idx" ON "AdmissionEntranceExam"("assignedTeacherId", "scheduledAt");

-- CreateIndex
CREATE INDEX "AdmissionSupportRequest_schoolId_status_createdAt_idx" ON "AdmissionSupportRequest"("schoolId", "status", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionSupportRequest_studentId_createdAt_idx" ON "AdmissionSupportRequest"("studentId", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionSupportRequest_assignedToId_status_idx" ON "AdmissionSupportRequest"("assignedToId", "status");

-- CreateIndex
CREATE INDEX "AdmissionSupportRequest_applicationId_idx" ON "AdmissionSupportRequest"("applicationId");

-- CreateIndex
CREATE INDEX "AdmissionEnquiry_schoolId_status_createdAt_idx" ON "AdmissionEnquiry"("schoolId", "status", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionEnquiry_schoolId_phone_idx" ON "AdmissionEnquiry"("schoolId", "phone");

-- CreateIndex
CREATE INDEX "AdmissionEnquiry_assignedToId_idx" ON "AdmissionEnquiry"("assignedToId");

-- CreateIndex
CREATE INDEX "AdmissionDocument_applicationId_status_idx" ON "AdmissionDocument"("applicationId", "status");

-- CreateIndex
CREATE INDEX "AdmissionAssignment_teacherId_createdAt_idx" ON "AdmissionAssignment"("teacherId", "createdAt");

-- CreateIndex
CREATE UNIQUE INDEX "AdmissionAssignment_applicationId_teacherId_key" ON "AdmissionAssignment"("applicationId", "teacherId");

-- CreateIndex
CREATE INDEX "AdmissionEvaluation_applicationId_type_idx" ON "AdmissionEvaluation"("applicationId", "type");

-- CreateIndex
CREATE INDEX "AdmissionEvaluation_teacherId_evaluatedAt_idx" ON "AdmissionEvaluation"("teacherId", "evaluatedAt");

-- CreateIndex
CREATE INDEX "AdmissionInterview_applicationId_scheduledAt_idx" ON "AdmissionInterview"("applicationId", "scheduledAt");

-- CreateIndex
CREATE INDEX "AdmissionInterview_assignedTeacherId_scheduledAt_idx" ON "AdmissionInterview"("assignedTeacherId", "scheduledAt");

-- CreateIndex
CREATE INDEX "AdmissionHistory_applicationId_createdAt_idx" ON "AdmissionHistory"("applicationId", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionHistory_actorId_createdAt_idx" ON "AdmissionHistory"("actorId", "createdAt");

-- CreateIndex
CREATE INDEX "AdmissionSetting_schoolId_idx" ON "AdmissionSetting"("schoolId");

-- CreateIndex
CREATE UNIQUE INDEX "AdmissionSetting_schoolId_academicYear_key" ON "AdmissionSetting"("schoolId", "academicYear");

-- CreateIndex
CREATE INDEX "AdmissionSeat_schoolId_academicYear_idx" ON "AdmissionSeat"("schoolId", "academicYear");

-- CreateIndex
CREATE UNIQUE INDEX "AdmissionSeat_schoolId_academicYear_className_section_key" ON "AdmissionSeat"("schoolId", "academicYear", "className", "section");

-- CreateIndex
CREATE UNIQUE INDEX "StudentProfile_admissionApplicationId_key" ON "StudentProfile"("admissionApplicationId");

-- AddForeignKey
ALTER TABLE "StudentProfile" ADD CONSTRAINT "StudentProfile_admissionApplicationId_fkey" FOREIGN KEY ("admissionApplicationId") REFERENCES "AdmissionApplication"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionApplication" ADD CONSTRAINT "AdmissionApplication_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionApplication" ADD CONSTRAINT "AdmissionApplication_applicantUserId_fkey" FOREIGN KEY ("applicantUserId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionApplication" ADD CONSTRAINT "AdmissionApplication_reviewedById_fkey" FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEnquiryHistory" ADD CONSTRAINT "AdmissionEnquiryHistory_enquiryId_fkey" FOREIGN KEY ("enquiryId") REFERENCES "AdmissionEnquiry"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEnquiryHistory" ADD CONSTRAINT "AdmissionEnquiryHistory_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEntranceExam" ADD CONSTRAINT "AdmissionEntranceExam_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEntranceExam" ADD CONSTRAINT "AdmissionEntranceExam_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEntranceExam" ADD CONSTRAINT "AdmissionEntranceExam_assignedTeacherId_fkey" FOREIGN KEY ("assignedTeacherId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEntranceExam" ADD CONSTRAINT "AdmissionEntranceExam_evaluatedById_fkey" FOREIGN KEY ("evaluatedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionSupportRequest" ADD CONSTRAINT "AdmissionSupportRequest_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionSupportRequest" ADD CONSTRAINT "AdmissionSupportRequest_studentId_fkey" FOREIGN KEY ("studentId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionSupportRequest" ADD CONSTRAINT "AdmissionSupportRequest_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionSupportRequest" ADD CONSTRAINT "AdmissionSupportRequest_assignedToId_fkey" FOREIGN KEY ("assignedToId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEnquiry" ADD CONSTRAINT "AdmissionEnquiry_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEnquiry" ADD CONSTRAINT "AdmissionEnquiry_assignedToId_fkey" FOREIGN KEY ("assignedToId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionDocument" ADD CONSTRAINT "AdmissionDocument_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionAssignment" ADD CONSTRAINT "AdmissionAssignment_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionAssignment" ADD CONSTRAINT "AdmissionAssignment_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEvaluation" ADD CONSTRAINT "AdmissionEvaluation_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionEvaluation" ADD CONSTRAINT "AdmissionEvaluation_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionInterview" ADD CONSTRAINT "AdmissionInterview_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionInterview" ADD CONSTRAINT "AdmissionInterview_assignedTeacherId_fkey" FOREIGN KEY ("assignedTeacherId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionHistory" ADD CONSTRAINT "AdmissionHistory_applicationId_fkey" FOREIGN KEY ("applicationId") REFERENCES "AdmissionApplication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionHistory" ADD CONSTRAINT "AdmissionHistory_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionSetting" ADD CONSTRAINT "AdmissionSetting_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AdmissionSeat" ADD CONSTRAINT "AdmissionSeat_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

