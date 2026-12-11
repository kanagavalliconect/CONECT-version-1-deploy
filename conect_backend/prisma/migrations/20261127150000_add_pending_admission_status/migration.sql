-- The current Prisma schema uses PENDING for new admission applications.
ALTER TYPE "AdmissionApplicationStatus"
ADD VALUE IF NOT EXISTS 'PENDING' BEFORE 'UNDER_REVIEW';
