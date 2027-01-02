CREATE TABLE "achievement_categories" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "description" TEXT,
  "icon" TEXT NOT NULL DEFAULT 'emoji_events',
  "isActive" BOOLEAN NOT NULL DEFAULT true,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "achievement_categories_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "achievement_categories_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "achievement_categories_schoolId_name_key" ON "achievement_categories"("schoolId", "name");
CREATE INDEX "achievement_categories_schoolId_isActive_idx" ON "achievement_categories"("schoolId", "isActive");

CREATE TABLE "student_credit_accounts" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "totalCredits" INTEGER NOT NULL DEFAULT 0,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "student_credit_accounts_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "student_credit_accounts_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_credit_accounts_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "student_credit_accounts_studentProfileId_key" ON "student_credit_accounts"("studentProfileId");
CREATE INDEX "student_credit_accounts_schoolId_totalCredits_idx" ON "student_credit_accounts"("schoolId", "totalCredits");

CREATE TABLE "student_credit_requests" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "classRoomId" TEXT,
  "categoryId" TEXT,
  "teacherId" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "reason" TEXT NOT NULL,
  "proposedPoints" INTEGER NOT NULL,
  "approvedPoints" INTEGER,
  "evidenceUrl" TEXT,
  "achievementDate" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "reviewReason" TEXT,
  "reviewedById" TEXT,
  "reviewedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "student_credit_requests_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "student_credit_requests_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_credit_requests_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_credit_requests_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "student_credit_requests_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "achievement_categories"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "student_credit_requests_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_credit_requests_reviewedById_fkey" FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE INDEX "student_credit_requests_schoolId_status_createdAt_idx" ON "student_credit_requests"("schoolId", "status", "createdAt");
CREATE INDEX "student_credit_requests_teacherId_status_createdAt_idx" ON "student_credit_requests"("teacherId", "status", "createdAt");
CREATE INDEX "student_credit_requests_studentProfileId_createdAt_idx" ON "student_credit_requests"("studentProfileId", "createdAt");

CREATE TABLE "student_credit_transactions" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "classRoomId" TEXT,
  "categoryId" TEXT,
  "actorId" TEXT NOT NULL,
  "requestId" TEXT,
  "reversalOfId" TEXT,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "reason" TEXT NOT NULL,
  "points" INTEGER NOT NULL,
  "type" TEXT NOT NULL DEFAULT 'AWARD',
  "achievementDate" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "student_credit_transactions_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "student_credit_transactions_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_credit_transactions_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_credit_transactions_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "student_credit_transactions_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "achievement_categories"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "student_credit_transactions_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "student_credit_transactions_requestId_fkey" FOREIGN KEY ("requestId") REFERENCES "student_credit_requests"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "student_credit_transactions_reversalOfId_fkey" FOREIGN KEY ("reversalOfId") REFERENCES "student_credit_transactions"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "student_credit_transactions_requestId_key" ON "student_credit_transactions"("requestId");
CREATE UNIQUE INDEX "student_credit_transactions_reversalOfId_key" ON "student_credit_transactions"("reversalOfId");
CREATE INDEX "student_credit_transactions_schoolId_studentProfileId_createdAt_idx" ON "student_credit_transactions"("schoolId", "studentProfileId", "createdAt");
CREATE INDEX "student_credit_transactions_schoolId_categoryId_createdAt_idx" ON "student_credit_transactions"("schoolId", "categoryId", "createdAt");
CREATE INDEX "student_credit_transactions_actorId_createdAt_idx" ON "student_credit_transactions"("actorId", "createdAt");

CREATE TABLE "student_achievements" (
  "id" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "transactionId" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "categoryName" TEXT NOT NULL,
  "description" TEXT,
  "evidenceUrl" TEXT,
  "achievementDate" TIMESTAMP(3) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "student_achievements_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "student_achievements_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_achievements_transactionId_fkey" FOREIGN KEY ("transactionId") REFERENCES "student_credit_transactions"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "student_achievements_transactionId_key" ON "student_achievements"("transactionId");
CREATE INDEX "student_achievements_studentProfileId_achievementDate_idx" ON "student_achievements"("studentProfileId", "achievementDate");

CREATE TABLE "credit_milestones" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "threshold" INTEGER NOT NULL,
  "icon" TEXT NOT NULL DEFAULT 'military_tech',
  "isActive" BOOLEAN NOT NULL DEFAULT true,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "credit_milestones_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "credit_milestones_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "credit_milestones_schoolId_threshold_key" ON "credit_milestones"("schoolId", "threshold");
CREATE INDEX "credit_milestones_schoolId_isActive_threshold_idx" ON "credit_milestones"("schoolId", "isActive", "threshold");

CREATE TABLE "student_badges" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentProfileId" TEXT NOT NULL,
  "milestoneId" TEXT,
  "name" TEXT NOT NULL,
  "icon" TEXT NOT NULL,
  "awardedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "student_badges_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "student_badges_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_badges_studentProfileId_fkey" FOREIGN KEY ("studentProfileId") REFERENCES "StudentProfile"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "student_badges_milestoneId_fkey" FOREIGN KEY ("milestoneId") REFERENCES "credit_milestones"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "student_badges_studentProfileId_milestoneId_key" ON "student_badges"("studentProfileId", "milestoneId");
CREATE INDEX "student_badges_schoolId_awardedAt_idx" ON "student_badges"("schoolId", "awardedAt");

CREATE TABLE "credit_audit_logs" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "transactionId" TEXT NOT NULL,
  "actorId" TEXT NOT NULL,
  "action" TEXT NOT NULL,
  "reason" TEXT NOT NULL,
  "details" JSONB,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "credit_audit_logs_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "credit_audit_logs_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "credit_audit_logs_transactionId_fkey" FOREIGN KEY ("transactionId") REFERENCES "student_credit_transactions"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "credit_audit_logs_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "credit_audit_logs_schoolId_createdAt_idx" ON "credit_audit_logs"("schoolId", "createdAt");
CREATE INDEX "credit_audit_logs_transactionId_createdAt_idx" ON "credit_audit_logs"("transactionId", "createdAt");

CREATE TABLE "school_credit_settings" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "teacherDirectAwards" BOOLEAN NOT NULL DEFAULT false,
  "studentLeaderboard" BOOLEAN NOT NULL DEFAULT true,
  "parentLeaderboard" BOOLEAN NOT NULL DEFAULT true,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "school_credit_settings_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "school_credit_settings_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "school_credit_settings_schoolId_key" ON "school_credit_settings"("schoolId");
