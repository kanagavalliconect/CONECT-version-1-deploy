ALTER TYPE "FeePaymentStatus" ADD VALUE IF NOT EXISTS 'REJECTED';

ALTER TABLE "FeePayment"
  ADD COLUMN "gatewayOrderId" TEXT,
  ADD COLUMN "gatewayPaymentId" TEXT,
  ADD COLUMN "idempotencyKey" TEXT,
  ADD COLUMN "receiptNumber" TEXT,
  ADD COLUMN "transactionReference" TEXT,
  ADD COLUMN "bankName" TEXT,
  ADD COLUMN "instrumentNumber" TEXT,
  ADD COLUMN "instrumentDate" TIMESTAMP(3),
  ADD COLUMN "proofUrl" TEXT,
  ADD COLUMN "collectedById" TEXT,
  ADD COLUMN "verifiedById" TEXT,
  ADD COLUMN "verifiedAt" TIMESTAMP(3),
  ADD COLUMN "rejectionReason" TEXT,
  ADD COLUMN "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE "FeePayment" ALTER COLUMN "updatedAt" DROP DEFAULT;

CREATE UNIQUE INDEX "FeePayment_gatewayOrderId_key"
  ON "FeePayment"("gatewayOrderId");
CREATE UNIQUE INDEX "FeePayment_gatewayPaymentId_key"
  ON "FeePayment"("gatewayPaymentId");
CREATE UNIQUE INDEX "FeePayment_idempotencyKey_key"
  ON "FeePayment"("idempotencyKey");
CREATE UNIQUE INDEX "FeePayment_receiptNumber_key"
  ON "FeePayment"("receiptNumber");
CREATE UNIQUE INDEX "FeePayment_schoolId_method_transactionReference_key"
  ON "FeePayment"("schoolId", "method", "transactionReference");
CREATE INDEX "FeePayment_schoolId_status_createdAt_idx"
  ON "FeePayment"("schoolId", "status", "createdAt");

ALTER TABLE "FeePayment"
  ADD CONSTRAINT "FeePayment_schoolId_fkey"
  FOREIGN KEY ("schoolId") REFERENCES "School"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "FeePayment"
  ADD CONSTRAINT "FeePayment_collectedById_fkey"
  FOREIGN KEY ("collectedById") REFERENCES "User"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "FeePayment"
  ADD CONSTRAINT "FeePayment_studentId_fkey"
  FOREIGN KEY ("studentId") REFERENCES "User"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "FeePayment"
  ADD CONSTRAINT "FeePayment_verifiedById_fkey"
  FOREIGN KEY ("verifiedById") REFERENCES "User"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;
