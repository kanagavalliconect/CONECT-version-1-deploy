-- CreateEnum
CREATE TYPE "AnnouncementAudience" AS ENUM (
    'STUDENTS',
    'TEACHERS',
    'BOTH'
);

-- CreateTable
CREATE TABLE "institution_announcements" (
    "id" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "message" TEXT NOT NULL,
    "audience" "AnnouncementAudience" NOT NULL,
    "institutionId" TEXT NOT NULL,
    "targetClassIds" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "institution_announcements_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "institution_announcements_institutionId_createdAt_idx"
ON "institution_announcements"("institutionId", "createdAt");

-- AddForeignKey
ALTER TABLE "institution_announcements"
ADD CONSTRAINT "institution_announcements_institutionId_fkey"
FOREIGN KEY ("institutionId")
REFERENCES "School"("id")
ON DELETE CASCADE
ON UPDATE CASCADE;