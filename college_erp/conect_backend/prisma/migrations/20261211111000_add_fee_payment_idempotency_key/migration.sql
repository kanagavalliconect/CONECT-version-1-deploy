ALTER TABLE "FeePayment"
ADD COLUMN IF NOT EXISTS "idempotencyKey" TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS "FeePayment_collegeId_idempotencyKey_key"
ON "FeePayment"("collegeId", "idempotencyKey");
