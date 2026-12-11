CREATE TABLE "TimetablePlan" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "classRoomId" TEXT NOT NULL,
    "academicYear" TEXT NOT NULL,
    "version" INTEGER NOT NULL DEFAULT 1,
    "status" TEXT NOT NULL DEFAULT 'DRAFT',
    "workingDays" INTEGER[] NOT NULL,
    "configuration" JSONB NOT NULL,
    "allocations" JSONB NOT NULL,
    "createdById" TEXT NOT NULL,
    "publishedById" TEXT,
    "publishedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "TimetablePlan_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "TimetablePlan_classRoomId_academicYear_version_key"
    ON "TimetablePlan"("classRoomId", "academicYear", "version");
CREATE INDEX "TimetablePlan_schoolId_classRoomId_status_idx"
    ON "TimetablePlan"("schoolId", "classRoomId", "status");
CREATE INDEX "TimetablePlan_schoolId_academicYear_idx"
    ON "TimetablePlan"("schoolId", "academicYear");

ALTER TABLE "TimetablePlan" ADD CONSTRAINT "TimetablePlan_schoolId_fkey"
    FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "TimetablePlan" ADD CONSTRAINT "TimetablePlan_classRoomId_fkey"
    FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
