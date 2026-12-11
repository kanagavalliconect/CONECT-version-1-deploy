-- Create the College Hostel module tables and their enums.
CREATE TYPE "HostelType" AS ENUM ('BOYS', 'GIRLS');
CREATE TYPE "HostelRoomStatus" AS ENUM ('ACTIVE', 'MAINTENANCE', 'INACTIVE');
CREATE TYPE "HostelApplicationStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');
CREATE TYPE "HostelAllotmentStatus" AS ENUM ('ACTIVE', 'VACATED');

CREATE TABLE "Hostel" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "type" "HostelType" NOT NULL,
    "address" TEXT NOT NULL,
    "wardenName" TEXT,
    "contactNo" TEXT,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "Hostel_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "HostelRoom" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "hostelId" TEXT NOT NULL,
    "roomNumber" TEXT NOT NULL,
    "floor" INTEGER NOT NULL,
    "capacity" INTEGER NOT NULL,
    "status" "HostelRoomStatus" NOT NULL DEFAULT 'ACTIVE',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "HostelRoom_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "HostelBed" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "roomId" TEXT NOT NULL,
    "bedNumber" TEXT NOT NULL,
    "isOccupied" BOOLEAN NOT NULL DEFAULT false,
    "studentId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "HostelBed_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "HostelAllotment" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "studentId" TEXT NOT NULL,
    "hostelId" TEXT NOT NULL,
    "roomId" TEXT NOT NULL,
    "bedId" TEXT NOT NULL,
    "allotmentDate" TIMESTAMP(3) NOT NULL,
    "status" "HostelAllotmentStatus" NOT NULL DEFAULT 'ACTIVE',
    "vacatedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "HostelAllotment_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "HostelApplication" (
    "id" TEXT NOT NULL,
    "collegeId" TEXT NOT NULL,
    "studentId" TEXT NOT NULL,
    "hostelId" TEXT,
    "hostelType" "HostelType" NOT NULL,
    "appliedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "status" "HostelApplicationStatus" NOT NULL DEFAULT 'PENDING',
    "reviewedAt" TIMESTAMP(3),
    "reviewedById" TEXT,
    "remarks" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "HostelApplication_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "Hostel_collegeId_idx" ON "Hostel"("collegeId");
CREATE INDEX "Hostel_type_idx" ON "Hostel"("type");
CREATE UNIQUE INDEX "HostelRoom_collegeId_hostelId_roomNumber_key" ON "HostelRoom"("collegeId", "hostelId", "roomNumber");
CREATE INDEX "HostelRoom_collegeId_idx" ON "HostelRoom"("collegeId");
CREATE INDEX "HostelRoom_hostelId_idx" ON "HostelRoom"("hostelId");
CREATE UNIQUE INDEX "HostelBed_collegeId_roomId_bedNumber_key" ON "HostelBed"("collegeId", "roomId", "bedNumber");
CREATE INDEX "HostelBed_collegeId_idx" ON "HostelBed"("collegeId");
CREATE INDEX "HostelBed_roomId_idx" ON "HostelBed"("roomId");
CREATE INDEX "HostelBed_studentId_idx" ON "HostelBed"("studentId");
CREATE INDEX "HostelAllotment_collegeId_idx" ON "HostelAllotment"("collegeId");
CREATE INDEX "HostelAllotment_studentId_idx" ON "HostelAllotment"("studentId");
CREATE INDEX "HostelAllotment_hostelId_idx" ON "HostelAllotment"("hostelId");
CREATE INDEX "HostelAllotment_roomId_idx" ON "HostelAllotment"("roomId");
CREATE INDEX "HostelAllotment_bedId_idx" ON "HostelAllotment"("bedId");
CREATE INDEX "HostelAllotment_status_idx" ON "HostelAllotment"("status");
CREATE INDEX "HostelApplication_collegeId_idx" ON "HostelApplication"("collegeId");
CREATE INDEX "HostelApplication_studentId_idx" ON "HostelApplication"("studentId");
CREATE INDEX "HostelApplication_hostelId_idx" ON "HostelApplication"("hostelId");
CREATE INDEX "HostelApplication_status_idx" ON "HostelApplication"("status");

ALTER TABLE "Hostel" ADD CONSTRAINT "Hostel_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelRoom" ADD CONSTRAINT "HostelRoom_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelRoom" ADD CONSTRAINT "HostelRoom_hostelId_fkey"
    FOREIGN KEY ("hostelId") REFERENCES "Hostel"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelBed" ADD CONSTRAINT "HostelBed_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelBed" ADD CONSTRAINT "HostelBed_roomId_fkey"
    FOREIGN KEY ("roomId") REFERENCES "HostelRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelBed" ADD CONSTRAINT "HostelBed_studentId_fkey"
    FOREIGN KEY ("studentId") REFERENCES "Student"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "HostelAllotment" ADD CONSTRAINT "HostelAllotment_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAllotment" ADD CONSTRAINT "HostelAllotment_studentId_fkey"
    FOREIGN KEY ("studentId") REFERENCES "Student"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAllotment" ADD CONSTRAINT "HostelAllotment_hostelId_fkey"
    FOREIGN KEY ("hostelId") REFERENCES "Hostel"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAllotment" ADD CONSTRAINT "HostelAllotment_roomId_fkey"
    FOREIGN KEY ("roomId") REFERENCES "HostelRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelAllotment" ADD CONSTRAINT "HostelAllotment_bedId_fkey"
    FOREIGN KEY ("bedId") REFERENCES "HostelBed"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelApplication" ADD CONSTRAINT "HostelApplication_collegeId_fkey"
    FOREIGN KEY ("collegeId") REFERENCES "College"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelApplication" ADD CONSTRAINT "HostelApplication_studentId_fkey"
    FOREIGN KEY ("studentId") REFERENCES "Student"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "HostelApplication" ADD CONSTRAINT "HostelApplication_hostelId_fkey"
    FOREIGN KEY ("hostelId") REFERENCES "Hostel"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "HostelApplication" ADD CONSTRAINT "HostelApplication_reviewedById_fkey"
    FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
