CREATE TYPE "AttendanceSession" AS ENUM ('MORNING', 'EVENING');

ALTER TABLE "Attendance"
ADD COLUMN "session" "AttendanceSession" NOT NULL DEFAULT 'MORNING';

ALTER TABLE "TeacherAttendance"
ADD COLUMN "session" "AttendanceSession" NOT NULL DEFAULT 'MORNING';

DROP INDEX IF EXISTS "TeacherAttendance_teacherId_date_key";

CREATE UNIQUE INDEX "TeacherAttendance_teacherId_date_session_key"
ON "TeacherAttendance"("teacherId", "date", "session");

CREATE INDEX "Attendance_schoolId_studentId_date_session_idx"
ON "Attendance"("schoolId", "studentId", "date", "session");
