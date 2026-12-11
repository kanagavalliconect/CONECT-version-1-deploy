-- Create the tables used by the About School module.
CREATE TYPE "SchoolLeaderRole" AS ENUM (
    'PRINCIPAL',
    'VICE_PRINCIPAL',
    'CORRESPONDENT'
);

CREATE TABLE "SchoolAbout" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "introduction" TEXT,
    "history" TEXT,
    "vision" TEXT,
    "mission" TEXT,
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "publishedAt" TIMESTAMP(3),
    "updatedById" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolAbout_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolLeader" (
    "id" TEXT NOT NULL,
    "schoolAboutId" TEXT NOT NULL,
    "role" "SchoolLeaderRole" NOT NULL,
    "name" TEXT NOT NULL,
    "designation" TEXT,
    "photoUrl" TEXT,
    "biography" TEXT,
    "displayOrder" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolLeader_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolAchievement" (
    "id" TEXT NOT NULL,
    "schoolAboutId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "imageUrl" TEXT,
    "displayOrder" INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT "SchoolAchievement_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolFacility" (
    "id" TEXT NOT NULL,
    "schoolAboutId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "imageUrl" TEXT,
    "displayOrder" INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT "SchoolFacility_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SchoolAbout_schoolId_key" ON "SchoolAbout"("schoolId");
CREATE UNIQUE INDEX "SchoolLeader_schoolAboutId_role_key" ON "SchoolLeader"("schoolAboutId", "role");
CREATE INDEX "SchoolLeader_schoolAboutId_idx" ON "SchoolLeader"("schoolAboutId");
CREATE INDEX "SchoolAchievement_schoolAboutId_idx" ON "SchoolAchievement"("schoolAboutId");
CREATE INDEX "SchoolFacility_schoolAboutId_idx" ON "SchoolFacility"("schoolAboutId");

ALTER TABLE "SchoolAbout"
ADD CONSTRAINT "SchoolAbout_schoolId_fkey"
FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "SchoolLeader"
ADD CONSTRAINT "SchoolLeader_schoolAboutId_fkey"
FOREIGN KEY ("schoolAboutId") REFERENCES "SchoolAbout"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "SchoolAchievement"
ADD CONSTRAINT "SchoolAchievement_schoolAboutId_fkey"
FOREIGN KEY ("schoolAboutId") REFERENCES "SchoolAbout"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "SchoolFacility"
ADD CONSTRAINT "SchoolFacility_schoolAboutId_fkey"
FOREIGN KEY ("schoolAboutId") REFERENCES "SchoolAbout"("id") ON DELETE CASCADE ON UPDATE CASCADE;
