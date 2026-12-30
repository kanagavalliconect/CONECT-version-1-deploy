-- Alter batchDivision from NOT NULL to nullable
ALTER TABLE "LessonPlan" ALTER COLUMN "batchDivision" DROP NOT NULL;
