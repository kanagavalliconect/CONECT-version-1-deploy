-- Link enrolled student profiles back to the admission application that created them.
ALTER TABLE "StudentProfile"
ADD COLUMN "admissionApplicationId" TEXT;

CREATE UNIQUE INDEX "StudentProfile_admissionApplicationId_key"
ON "StudentProfile"("admissionApplicationId");

ALTER TABLE "StudentProfile"
ADD CONSTRAINT "StudentProfile_admissionApplicationId_fkey"
FOREIGN KEY ("admissionApplicationId")
REFERENCES "AdmissionApplication"("id")
ON DELETE SET NULL
ON UPDATE CASCADE;
