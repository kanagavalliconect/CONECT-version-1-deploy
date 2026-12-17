CREATE TABLE "TimetableConfig" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "courseOfferingId" TEXT NOT NULL,
    "semesterId" TEXT NOT NULL,
    "periodsPerDay" INTEGER NOT NULL DEFAULT 7,
    "periodDuration" INTEGER NOT NULL DEFAULT 50,
    "startTime" TEXT NOT NULL DEFAULT '09:00',
    "showBreaks" BOOLEAN NOT NULL DEFAULT true,
    "workingDays" JSONB NOT NULL DEFAULT '["Mon","Tue","Wed","Thu","Fri"]',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "TimetableConfig_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "TimetableConfig_collegeId_courseOfferingId_semesterId_key"
    ON "TimetableConfig"("collegeId", "courseOfferingId", "semesterId");
CREATE INDEX "TimetableConfig_collegeId_idx" ON "TimetableConfig"("collegeId");

ALTER TABLE "TimetableConfig" ADD CONSTRAINT "TimetableConfig_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetableConfig" ADD CONSTRAINT "TimetableConfig_courseOfferingId_fkey"
    FOREIGN KEY ("courseOfferingId") REFERENCES "CourseOffering"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetableConfig" ADD CONSTRAINT "TimetableConfig_semesterId_fkey"
    FOREIGN KEY ("semesterId") REFERENCES "Semester"("id") ON DELETE CASCADE ON UPDATE CASCADE;
