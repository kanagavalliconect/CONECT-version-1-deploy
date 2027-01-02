CREATE TABLE "VisitorPass" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "requesterId" TEXT NOT NULL,
  "linkedStudentId" TEXT,
  "approverId" TEXT,
  "meetingPersonId" TEXT,
  "visitorName" TEXT NOT NULL,
  "visitorPhone" TEXT NOT NULL,
  "visitorEmail" TEXT,
  "visitorPhotoKey" TEXT,
  "category" TEXT NOT NULL,
  "relationship" TEXT,
  "organization" TEXT,
  "address" TEXT,
  "governmentIdType" TEXT,
  "governmentIdHash" TEXT,
  "governmentIdLast4" TEXT,
  "purpose" TEXT NOT NULL,
  "department" TEXT,
  "className" TEXT,
  "studentName" TEXT,
  "admissionNo" TEXT,
  "visitDate" TIMESTAMP(3) NOT NULL,
  "validFrom" TIMESTAMP(3) NOT NULL,
  "validUntil" TIMESTAMP(3) NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "passNumber" TEXT,
  "verificationCode" TEXT,
  "decisionReason" TEXT,
  "remarks" TEXT,
  "actualEntryAt" TIMESTAMP(3),
  "actualExitAt" TIMESTAMP(3),
  "approvedAt" TIMESTAMP(3),
  "reminderSentAt" TIMESTAMP(3),
  "cancelledAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "VisitorPass_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "VisitorPass_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "VisitorPass_requesterId_fkey" FOREIGN KEY ("requesterId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "VisitorPass_approverId_fkey" FOREIGN KEY ("approverId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "VisitorPass_meetingPersonId_fkey" FOREIGN KEY ("meetingPersonId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "VisitorPass_passNumber_key" ON "VisitorPass"("passNumber");
CREATE UNIQUE INDEX "VisitorPass_verificationCode_key" ON "VisitorPass"("verificationCode");
CREATE INDEX "VisitorPass_schoolId_visitDate_status_idx" ON "VisitorPass"("schoolId", "visitDate", "status");
CREATE INDEX "VisitorPass_schoolId_visitorPhone_createdAt_idx" ON "VisitorPass"("schoolId", "visitorPhone", "createdAt");
CREATE INDEX "VisitorPass_requesterId_createdAt_idx" ON "VisitorPass"("requesterId", "createdAt");
CREATE INDEX "VisitorPass_meetingPersonId_visitDate_status_idx" ON "VisitorPass"("meetingPersonId", "visitDate", "status");

CREATE TABLE "VisitorPassAudit" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "passId" TEXT NOT NULL,
  "actorId" TEXT NOT NULL,
  "action" TEXT NOT NULL,
  "details" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "VisitorPassAudit_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "VisitorPassAudit_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "VisitorPassAudit_passId_fkey" FOREIGN KEY ("passId") REFERENCES "VisitorPass"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "VisitorPassAudit_actorId_fkey" FOREIGN KEY ("actorId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "VisitorPassAudit_schoolId_passId_createdAt_idx" ON "VisitorPassAudit"("schoolId", "passId", "createdAt");
CREATE INDEX "VisitorPassAudit_actorId_createdAt_idx" ON "VisitorPassAudit"("actorId", "createdAt");

CREATE TABLE "VisitorSecurityIncident" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "reporterId" TEXT NOT NULL,
  "passId" TEXT,
  "visitorName" TEXT,
  "visitorPhone" TEXT,
  "incidentType" TEXT NOT NULL DEFAULT 'SUSPICIOUS_VISITOR',
  "description" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'OPEN',
  "resolution" TEXT,
  "resolvedById" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "resolvedAt" TIMESTAMP(3),
  CONSTRAINT "VisitorSecurityIncident_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "VisitorSecurityIncident_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "VisitorSecurityIncident_reporterId_fkey" FOREIGN KEY ("reporterId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "VisitorSecurityIncident_passId_fkey" FOREIGN KEY ("passId") REFERENCES "VisitorPass"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "VisitorSecurityIncident_resolvedById_fkey" FOREIGN KEY ("resolvedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE INDEX "VisitorSecurityIncident_schoolId_status_createdAt_idx" ON "VisitorSecurityIncident"("schoolId", "status", "createdAt");
CREATE INDEX "VisitorSecurityIncident_reporterId_createdAt_idx" ON "VisitorSecurityIncident"("reporterId", "createdAt");
CREATE INDEX "VisitorSecurityIncident_passId_idx" ON "VisitorSecurityIncident"("passId");

ALTER TABLE "School" ADD COLUMN "teacherVisitorApprovalEnabled" BOOLEAN NOT NULL DEFAULT true;
