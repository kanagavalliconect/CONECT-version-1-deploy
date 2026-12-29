CREATE TABLE "SchoolHostel" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "campus" TEXT,
  "genderPolicy" TEXT NOT NULL DEFAULT 'MIXED',
  "wardenId" TEXT,
  "active" BOOLEAN NOT NULL DEFAULT true,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SchoolHostel_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "SchoolHostelBlock" (
  "id" TEXT NOT NULL,
  "hostelId" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  CONSTRAINT "SchoolHostelBlock_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "SchoolHostelRoom" (
  "id" TEXT NOT NULL,
  "blockId" TEXT NOT NULL,
  "number" TEXT NOT NULL,
  "floor" INTEGER NOT NULL DEFAULT 0,
  "capacity" INTEGER NOT NULL DEFAULT 1,
  CONSTRAINT "SchoolHostelRoom_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "SchoolHostelBed" (
  "id" TEXT NOT NULL,
  "roomId" TEXT NOT NULL,
  "label" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'AVAILABLE',
  CONSTRAINT "SchoolHostelBed_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "HostelAllocation" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentId" TEXT NOT NULL,
  "bedId" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'ACTIVE',
  "startDate" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "endDate" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "HostelAllocation_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "HostelApplication" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentId" TEXT NOT NULL,
  "guardianId" TEXT,
  "hostelId" TEXT,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "reason" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "HostelApplication_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "HostelAttendance" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentId" TEXT NOT NULL,
  "date" TIMESTAMP(3) NOT NULL,
  "status" TEXT NOT NULL,
  "markedById" TEXT NOT NULL,
  "note" TEXT,
  CONSTRAINT "HostelAttendance_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "HostelRequest" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "studentId" TEXT NOT NULL,
  "submittedById" TEXT NOT NULL,
  "type" TEXT NOT NULL,
  "details" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "response" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "HostelRequest_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "HostelNotice" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "body" TEXT NOT NULL,
  "audience" TEXT NOT NULL DEFAULT 'ALL',
  "createdById" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "HostelNotice_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SchoolHostelBlock_hostelId_name_key" ON "SchoolHostelBlock"("hostelId", "name");
CREATE UNIQUE INDEX "SchoolHostelRoom_blockId_number_key" ON "SchoolHostelRoom"("blockId", "number");
CREATE UNIQUE INDEX "SchoolHostelBed_roomId_label_key" ON "SchoolHostelBed"("roomId", "label");
CREATE INDEX "SchoolHostel_schoolId_active_idx" ON "SchoolHostel"("schoolId", "active");
CREATE UNIQUE INDEX "HostelAllocation_bedId_key" ON "HostelAllocation"("bedId");
CREATE INDEX "HostelAllocation_schoolId_studentId_status_idx" ON "HostelAllocation"("schoolId", "studentId", "status");
CREATE INDEX "HostelApplication_schoolId_studentId_status_idx" ON "HostelApplication"("schoolId", "studentId", "status");
CREATE UNIQUE INDEX "HostelAttendance_schoolId_studentId_date_key" ON "HostelAttendance"("schoolId", "studentId", "date");
CREATE INDEX "HostelAttendance_schoolId_date_idx" ON "HostelAttendance"("schoolId", "date");
CREATE INDEX "HostelRequest_schoolId_studentId_type_status_idx" ON "HostelRequest"("schoolId", "studentId", "type", "status");
CREATE INDEX "HostelNotice_schoolId_createdAt_idx" ON "HostelNotice"("schoolId", "createdAt");
ALTER TABLE "SchoolHostel" ADD CONSTRAINT "SchoolHostel_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolHostelBlock" ADD CONSTRAINT "SchoolHostelBlock_hostelId_fkey" FOREIGN KEY ("hostelId") REFERENCES "SchoolHostel"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolHostelRoom" ADD CONSTRAINT "SchoolHostelRoom_blockId_fkey" FOREIGN KEY ("blockId") REFERENCES "SchoolHostelBlock"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolHostelBed" ADD CONSTRAINT "SchoolHostelBed_roomId_fkey" FOREIGN KEY ("roomId") REFERENCES "SchoolHostelRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAllocation" ADD CONSTRAINT "HostelAllocation_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAllocation" ADD CONSTRAINT "HostelAllocation_bedId_fkey" FOREIGN KEY ("bedId") REFERENCES "SchoolHostelBed"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "HostelApplication" ADD CONSTRAINT "HostelApplication_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAttendance" ADD CONSTRAINT "HostelAttendance_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelRequest" ADD CONSTRAINT "HostelRequest_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelNotice" ADD CONSTRAINT "HostelNotice_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
