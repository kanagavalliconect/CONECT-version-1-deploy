CREATE TABLE "learning_questions" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "classRoomId" TEXT NOT NULL,
  "subjectId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "content" TEXT NOT NULL,
  "chapter" TEXT,
  "topic" TEXT,
  "type" TEXT NOT NULL DEFAULT 'MCQ',
  "difficulty" TEXT NOT NULL DEFAULT 'MEDIUM',
  "marks" DOUBLE PRECISION NOT NULL DEFAULT 1,
  "negativeMarks" DOUBLE PRECISION,
  "options" JSONB,
  "correctAnswer" TEXT,
  "explanation" TEXT,
  "attachmentUrl" TEXT,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "isPublished" BOOLEAN NOT NULL DEFAULT false,
  "isImportant" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "learning_questions_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "learning_questions_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_questions_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_questions_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_questions_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "learning_questions_schoolId_status_isPublished_createdAt_idx" ON "learning_questions"("schoolId", "status", "isPublished", "createdAt");
CREATE INDEX "learning_questions_classRoomId_subjectId_chapter_idx" ON "learning_questions"("classRoomId", "subjectId", "chapter");
CREATE INDEX "learning_questions_createdById_status_idx" ON "learning_questions"("createdById", "status");

CREATE TABLE "learning_question_bookmarks" (
  "id" TEXT NOT NULL,
  "questionId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "learning_question_bookmarks_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "learning_question_bookmarks_questionId_fkey" FOREIGN KEY ("questionId") REFERENCES "learning_questions"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_question_bookmarks_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "learning_question_bookmarks_questionId_userId_key" ON "learning_question_bookmarks"("questionId", "userId");
CREATE INDEX "learning_question_bookmarks_userId_createdAt_idx" ON "learning_question_bookmarks"("userId", "createdAt");

CREATE TABLE "learning_resources" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "classRoomId" TEXT NOT NULL,
  "subjectId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "chapter" TEXT,
  "category" TEXT NOT NULL DEFAULT 'NOTES',
  "fileUrl" TEXT,
  "externalUrl" TEXT,
  "status" TEXT NOT NULL DEFAULT 'PUBLISHED',
  "allowDownload" BOOLEAN NOT NULL DEFAULT true,
  "availableFrom" TIMESTAMP(3),
  "availableUntil" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "learning_resources_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "learning_resources_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_resources_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_resources_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_resources_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "learning_resources_schoolId_status_createdAt_idx" ON "learning_resources"("schoolId", "status", "createdAt");
CREATE INDEX "learning_resources_classRoomId_subjectId_chapter_idx" ON "learning_resources"("classRoomId", "subjectId", "chapter");

CREATE TABLE "learning_resource_accesses" (
  "id" TEXT NOT NULL,
  "resourceId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "action" TEXT NOT NULL DEFAULT 'VIEW',
  "accessedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "learning_resource_accesses_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "learning_resource_accesses_resourceId_fkey" FOREIGN KEY ("resourceId") REFERENCES "learning_resources"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_resource_accesses_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "learning_resource_accesses_resourceId_action_accessedAt_idx" ON "learning_resource_accesses"("resourceId", "action", "accessedAt");
CREATE INDEX "learning_resource_accesses_userId_accessedAt_idx" ON "learning_resource_accesses"("userId", "accessedAt");

CREATE TABLE "learning_practice_sessions" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "questionIds" TEXT[] NOT NULL,
  "answers" JSONB NOT NULL,
  "score" DOUBLE PRECISION NOT NULL,
  "total" INTEGER NOT NULL,
  "completedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "learning_practice_sessions_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "learning_practice_sessions_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "learning_practice_sessions_userId_completedAt_idx" ON "learning_practice_sessions"("userId", "completedAt");

CREATE TABLE "learning_practice_answers" (
  "id" TEXT NOT NULL,
  "questionId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "sessionId" TEXT NOT NULL,
  "answer" TEXT NOT NULL,
  "isCorrect" BOOLEAN NOT NULL,
  CONSTRAINT "learning_practice_answers_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "learning_practice_answers_questionId_fkey" FOREIGN KEY ("questionId") REFERENCES "learning_questions"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_practice_answers_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "learning_practice_answers_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES "learning_practice_sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "learning_practice_answers_questionId_userId_idx" ON "learning_practice_answers"("questionId", "userId");
