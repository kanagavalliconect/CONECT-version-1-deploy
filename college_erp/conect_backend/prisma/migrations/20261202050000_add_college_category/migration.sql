-- CreateEnum
CREATE TYPE "CollegeCategory" AS ENUM ('ENGINEERING', 'ARTS_SCIENCE', 'NURSING', 'MEDICAL', 'POLYTECHNIC', 'OTHER');

-- AlterTable
ALTER TABLE "College" ADD COLUMN "category" "CollegeCategory" NOT NULL DEFAULT 'OTHER';