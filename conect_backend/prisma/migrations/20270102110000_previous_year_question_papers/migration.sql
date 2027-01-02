CREATE TABLE "previous_year_question_papers" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "classRoomId" TEXT NOT NULL,
  "subjectId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "academicYear" TEXT NOT NULL,
  "examYear" INTEGER NOT NULL,
  "term" TEXT,
  "examType" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "maximumMarks" DOUBLE PRECISION,
  "fileKey" TEXT NOT NULL,
  "fileName" TEXT NOT NULL,
  "mimeType" TEXT NOT NULL,
  "fileSize" INTEGER NOT NULL,
  "isPublished" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "previous_year_question_papers_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "previous_year_question_papers_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "previous_year_question_papers_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "previous_year_question_papers_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "previous_year_question_papers_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "previous_year_question_papers_schoolId_classRoomId_subjectId_examYear_idx" ON "previous_year_question_papers"("schoolId", "classRoomId", "subjectId", "examYear");
CREATE INDEX "previous_year_question_papers_schoolId_isPublished_createdAt_idx" ON "previous_year_question_papers"("schoolId", "isPublished", "createdAt");
CREATE INDEX "previous_year_question_papers_createdById_createdAt_idx" ON "previous_year_question_papers"("createdById", "createdAt");
