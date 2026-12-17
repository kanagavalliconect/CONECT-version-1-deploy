CREATE TABLE "TimetableEntry" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "courseOfferingId" TEXT NOT NULL,
    "semesterId" TEXT NOT NULL,
    "dayOfWeek" TEXT NOT NULL,
    "period" INTEGER NOT NULL,
    "subjectId" TEXT NOT NULL,
    "staffId" TEXT,
    "room" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "TimetableEntry_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "TimetableEntry_collegeId_courseOfferingId_semesterId_dayOfWeek_period_key"
    ON "TimetableEntry"("collegeId", "courseOfferingId", "semesterId", "dayOfWeek", "period");
CREATE INDEX "TimetableEntry_collegeId_idx" ON "TimetableEntry"("collegeId");
CREATE INDEX "TimetableEntry_courseOfferingId_idx" ON "TimetableEntry"("courseOfferingId");
CREATE INDEX "TimetableEntry_semesterId_idx" ON "TimetableEntry"("semesterId");
CREATE INDEX "TimetableEntry_staffId_idx" ON "TimetableEntry"("staffId");

ALTER TABLE "TimetableEntry" ADD CONSTRAINT "TimetableEntry_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetableEntry" ADD CONSTRAINT "TimetableEntry_courseOfferingId_fkey"
    FOREIGN KEY ("courseOfferingId") REFERENCES "CourseOffering"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetableEntry" ADD CONSTRAINT "TimetableEntry_semesterId_fkey"
    FOREIGN KEY ("semesterId") REFERENCES "Semester"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetableEntry" ADD CONSTRAINT "TimetableEntry_subjectId_fkey"
    FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetableEntry" ADD CONSTRAINT "TimetableEntry_staffId_fkey"
    FOREIGN KEY ("staffId") REFERENCES "Staff"("id") ON DELETE SET NULL ON UPDATE CASCADE;
