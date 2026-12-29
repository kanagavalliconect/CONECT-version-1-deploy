ALTER TABLE "TeacherLeave"
  ADD COLUMN "applicantRole" TEXT NOT NULL DEFAULT 'TEACHER',
  ADD COLUMN "studentProfileId" TEXT,
  ADD COLUMN "leaveType" TEXT NOT NULL DEFAULT 'Other',
  ADD COLUMN "totalDays" DOUBLE PRECISION NOT NULL DEFAULT 1,
  ADD COLUMN "attachmentKey" TEXT,
  ADD COLUMN "appliedById" TEXT,
  ADD COLUMN "reviewedById" TEXT,
  ADD COLUMN "reviewedAt" TIMESTAMP(3),
  ADD COLUMN "approvalRemarks" TEXT,
  ADD COLUMN "rejectionRemarks" TEXT,
  ADD COLUMN "cancelledAt" TIMESTAMP(3),
  ADD COLUMN "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

CREATE INDEX "TeacherLeave_schoolId_status_fromDate_toDate_idx"
  ON "TeacherLeave"("schoolId", "status", "fromDate", "toDate");
CREATE INDEX "TeacherLeave_schoolId_applicantRole_createdAt_idx"
  ON "TeacherLeave"("schoolId", "applicantRole", "createdAt");
CREATE INDEX "TeacherLeave_studentProfileId_idx"
  ON "TeacherLeave"("studentProfileId");

ALTER TABLE "Attendance" ADD COLUMN "leaveRequestId" TEXT;
ALTER TABLE "TeacherAttendance" ADD COLUMN "leaveRequestId" TEXT;
CREATE INDEX "Attendance_leaveRequestId_idx" ON "Attendance"("leaveRequestId");
CREATE INDEX "TeacherAttendance_leaveRequestId_idx" ON "TeacherAttendance"("leaveRequestId");

CREATE TABLE "SchoolEmployeeAttendance" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "employeeId" TEXT NOT NULL,
  "employeeRole" TEXT NOT NULL,
  "date" TIMESTAMP(3) NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'PRESENT',
  "leaveRequestId" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SchoolEmployeeAttendance_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SchoolEmployeeAttendance_schoolId_employeeId_date_key"
  ON "SchoolEmployeeAttendance"("schoolId", "employeeId", "date");
CREATE INDEX "SchoolEmployeeAttendance_schoolId_date_status_idx"
  ON "SchoolEmployeeAttendance"("schoolId", "date", "status");
CREATE INDEX "SchoolEmployeeAttendance_employeeId_date_idx"
  ON "SchoolEmployeeAttendance"("employeeId", "date");
ALTER TABLE "SchoolEmployeeAttendance" ADD CONSTRAINT "SchoolEmployeeAttendance_schoolId_fkey"
  FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "LeavePolicy" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "applicableRole" TEXT NOT NULL,
  "leaveType" TEXT NOT NULL,
  "maximumDays" INTEGER,
  "requiresDocument" BOOLEAN NOT NULL DEFAULT false,
  "advanceNoticeDays" INTEGER NOT NULL DEFAULT 0,
  "isPaid" BOOLEAN,
  "markAttendanceOnApproval" BOOLEAN NOT NULL DEFAULT false,
  "allowHalfDay" BOOLEAN NOT NULL DEFAULT false,
  "isActive" BOOLEAN NOT NULL DEFAULT true,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "LeavePolicy_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "LeavePolicy_schoolId_applicableRole_leaveType_key"
  ON "LeavePolicy"("schoolId", "applicableRole", "leaveType");
CREATE INDEX "LeavePolicy_schoolId_applicableRole_isActive_idx"
  ON "LeavePolicy"("schoolId", "applicableRole", "isActive");
ALTER TABLE "LeavePolicy" ADD CONSTRAINT "LeavePolicy_schoolId_fkey"
  FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "SchoolLeaveAudit" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "leaveRequestId" TEXT NOT NULL,
  "actorId" TEXT NOT NULL,
  "action" TEXT NOT NULL,
  "remarks" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SchoolLeaveAudit_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "SchoolLeaveAudit_schoolId_leaveRequestId_createdAt_idx"
  ON "SchoolLeaveAudit"("schoolId", "leaveRequestId", "createdAt");
ALTER TABLE "SchoolLeaveAudit" ADD CONSTRAINT "SchoolLeaveAudit_schoolId_fkey"
  FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolLeaveAudit" ADD CONSTRAINT "SchoolLeaveAudit_leaveRequestId_fkey"
  FOREIGN KEY ("leaveRequestId") REFERENCES "TeacherLeave"("id") ON DELETE CASCADE ON UPDATE CASCADE;
