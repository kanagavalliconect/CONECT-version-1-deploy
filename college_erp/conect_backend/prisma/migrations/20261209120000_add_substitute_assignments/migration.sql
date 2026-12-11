-- Date-specific substitute teachers. The recurring TimetableEntry is deliberately
-- untouched, so an emergency cover cannot affect any future class.
CREATE TABLE "SubstituteAssignment" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "courseOfferingId" TEXT NOT NULL,
    "semesterId" TEXT NOT NULL,
    "subjectId" TEXT NOT NULL,
    "date" DATE NOT NULL,
    "period" INTEGER NOT NULL,
    "originalStaffId" TEXT NOT NULL,
    "substituteStaffId" TEXT NOT NULL,
    "reason" TEXT,
    "status" TEXT NOT NULL DEFAULT 'ASSIGNED',
    "assignedBy" TEXT NOT NULL,
    "cancelledBy" TEXT,
    "cancelledAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SubstituteAssignment_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SubstituteAssignment_class_slot_key" ON "SubstituteAssignment"("collegeId", "courseOfferingId", "semesterId", "date", "period");
CREATE UNIQUE INDEX "SubstituteAssignment_substitute_slot_key" ON "SubstituteAssignment"("collegeId", "substituteStaffId", "date", "period");
CREATE INDEX "SubstituteAssignment_collegeId_date_status_idx" ON "SubstituteAssignment"("collegeId", "date", "status");
CREATE INDEX "SubstituteAssignment_originalStaffId_date_idx" ON "SubstituteAssignment"("originalStaffId", "date");
CREATE INDEX "SubstituteAssignment_substituteStaffId_date_idx" ON "SubstituteAssignment"("substituteStaffId", "date");

ALTER TABLE "SubstituteAssignment" ADD CONSTRAINT "SubstituteAssignment_collegeId_fkey" FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SubstituteAssignment" ADD CONSTRAINT "SubstituteAssignment_courseOfferingId_fkey" FOREIGN KEY ("courseOfferingId") REFERENCES "CourseOffering"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SubstituteAssignment" ADD CONSTRAINT "SubstituteAssignment_semesterId_fkey" FOREIGN KEY ("semesterId") REFERENCES "Semester"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SubstituteAssignment" ADD CONSTRAINT "SubstituteAssignment_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SubstituteAssignment" ADD CONSTRAINT "SubstituteAssignment_originalStaffId_fkey" FOREIGN KEY ("originalStaffId") REFERENCES "Staff"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SubstituteAssignment" ADD CONSTRAINT "SubstituteAssignment_substituteStaffId_fkey" FOREIGN KEY ("substituteStaffId") REFERENCES "Staff"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
