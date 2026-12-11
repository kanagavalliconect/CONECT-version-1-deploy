ALTER TABLE "TeacherProfile"
    ADD COLUMN IF NOT EXISTS "workingHours" JSONB;

ALTER TABLE "Timetable"
    ADD COLUMN IF NOT EXISTS "room" TEXT;
