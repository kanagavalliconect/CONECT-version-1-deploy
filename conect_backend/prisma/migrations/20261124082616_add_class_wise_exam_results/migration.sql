/*
  Warnings:

  - A unique constraint covering the columns `[examId,classRoomId,subjectName]` on the table `ExamSubject` will be added. If there are existing duplicate values, this will fail.
  - Added the required column `classRoomId` to the `ExamSubject` table without a default value. This is not possible if the table is not empty.

*/
-- DropIndex
DROP INDEX "ExamSubject_examId_status_idx";

-- DropIndex
DROP INDEX "ExamSubject_examId_subjectName_key";

-- AlterTable
ALTER TABLE "ExamSubject" ADD COLUMN     "classRoomId" TEXT NOT NULL;

-- CreateTable
CREATE TABLE "ExamClass" (
    "id" TEXT NOT NULL,
    "examId" TEXT NOT NULL,
    "classRoomId" TEXT NOT NULL,
    "published" BOOLEAN NOT NULL DEFAULT false,
    "publishedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "ExamClass_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "ExamClass_classRoomId_published_idx" ON "ExamClass"("classRoomId", "published");

-- CreateIndex
CREATE INDEX "ExamClass_examId_published_idx" ON "ExamClass"("examId", "published");

-- CreateIndex
CREATE UNIQUE INDEX "ExamClass_examId_classRoomId_key" ON "ExamClass"("examId", "classRoomId");

-- CreateIndex
CREATE INDEX "ExamSubject_examId_classRoomId_status_idx" ON "ExamSubject"("examId", "classRoomId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "ExamSubject_examId_classRoomId_subjectName_key" ON "ExamSubject"("examId", "classRoomId", "subjectName");

-- AddForeignKey
ALTER TABLE "ExamClass" ADD CONSTRAINT "ExamClass_examId_fkey" FOREIGN KEY ("examId") REFERENCES "Exam"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ExamClass" ADD CONSTRAINT "ExamClass_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ExamSubject" ADD CONSTRAINT "ExamSubject_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
