CREATE TABLE "SubstituteAttendanceAssignment" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "classRoomId" TEXT NOT NULL,
    "originalTeacherId" TEXT NOT NULL,
    "substituteTeacherId" TEXT NOT NULL,
    "assignedById" TEXT NOT NULL,
    "date" TIMESTAMP(3) NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'ASSIGNED',
    "completedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SubstituteAttendanceAssignment_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "Attendance"
ADD COLUMN "classRoomId" TEXT,
ADD COLUMN "markedById" TEXT,
ADD COLUMN "substituteAssignmentId" TEXT;

CREATE UNIQUE INDEX "SubstituteAttendanceAssignment_classRoomId_date_key"
ON "SubstituteAttendanceAssignment"("classRoomId", "date");

CREATE INDEX "SubstituteAttendanceAssignment_schoolId_date_status_idx"
ON "SubstituteAttendanceAssignment"("schoolId", "date", "status");

CREATE INDEX "SubstituteAttendanceAssignment_substituteTeacherId_date_idx"
ON "SubstituteAttendanceAssignment"("substituteTeacherId", "date");

CREATE INDEX "Attendance_substituteAssignmentId_idx"
ON "Attendance"("substituteAssignmentId");

CREATE INDEX "Attendance_classRoomId_date_idx"
ON "Attendance"("classRoomId", "date");

ALTER TABLE "SubstituteAttendanceAssignment"
ADD CONSTRAINT "SubstituteAttendanceAssignment_schoolId_fkey"
FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "SubstituteAttendanceAssignment"
ADD CONSTRAINT "SubstituteAttendanceAssignment_classRoomId_fkey"
FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Attendance"
ADD CONSTRAINT "Attendance_classRoomId_fkey"
FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE "Attendance"
ADD CONSTRAINT "Attendance_substituteAssignmentId_fkey"
FOREIGN KEY ("substituteAssignmentId") REFERENCES "SubstituteAttendanceAssignment"("id") ON DELETE SET NULL ON UPDATE CASCADE;
