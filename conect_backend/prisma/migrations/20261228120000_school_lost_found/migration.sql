CREATE TABLE "SchoolLostFoundItem" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "reportType" TEXT NOT NULL,
  "itemName" TEXT NOT NULL,
  "category" TEXT NOT NULL,
  "description" TEXT NOT NULL,
  "eventDate" TIMESTAMP(3) NOT NULL,
  "approximateTime" TEXT,
  "location" TEXT NOT NULL,
  "identifyingInfo" TEXT,
  "photoKey" TEXT,
  "reporterId" TEXT NOT NULL,
  "ownerId" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'PENDING_VERIFICATION',
  "storageLocation" TEXT,
  "verifiedById" TEXT,
  "verifiedAt" TIMESTAMP(3),
  "rejectionReason" TEXT,
  "archivedAt" TIMESTAMP(3),
  "deletedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "SchoolLostFoundItem_pkey" PRIMARY KEY ("id")
);
ALTER TABLE "School" ADD COLUMN "lostFoundRetentionDays" INTEGER NOT NULL DEFAULT 30;
CREATE TABLE "SchoolItemClaim" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "itemId" TEXT NOT NULL,
  "claimantId" TEXT NOT NULL,
  "claimedForId" TEXT NOT NULL,
  "ownershipEvidence" TEXT NOT NULL,
  "evidenceKey" TEXT,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "reviewedById" TEXT,
  "reviewedAt" TIMESTAMP(3),
  "remarks" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "SchoolItemClaim_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "SchoolItemHandover" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "itemId" TEXT NOT NULL,
  "claimId" TEXT NOT NULL,
  "receiverName" TEXT NOT NULL,
  "receiverRole" TEXT NOT NULL,
  "collectedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "verifiedById" TEXT NOT NULL,
  "notes" TEXT,
  CONSTRAINT "SchoolItemHandover_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "SchoolItemAudit" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "itemId" TEXT NOT NULL,
  "claimId" TEXT,
  "actorId" TEXT NOT NULL,
  "action" TEXT NOT NULL,
  "details" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SchoolItemAudit_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "SchoolLostFoundItem_schoolId_reportType_status_eventDate_idx" ON "SchoolLostFoundItem"("schoolId", "reportType", "status", "eventDate");
CREATE INDEX "SchoolLostFoundItem_schoolId_category_eventDate_idx" ON "SchoolLostFoundItem"("schoolId", "category", "eventDate");
CREATE INDEX "SchoolLostFoundItem_reporterId_createdAt_idx" ON "SchoolLostFoundItem"("reporterId", "createdAt");
CREATE INDEX "SchoolLostFoundItem_ownerId_createdAt_idx" ON "SchoolLostFoundItem"("ownerId", "createdAt");
CREATE INDEX "SchoolLostFoundItem_deletedAt_idx" ON "SchoolLostFoundItem"("deletedAt");
CREATE INDEX "SchoolItemClaim_schoolId_status_createdAt_idx" ON "SchoolItemClaim"("schoolId", "status", "createdAt");
CREATE INDEX "SchoolItemClaim_itemId_status_idx" ON "SchoolItemClaim"("itemId", "status");
CREATE INDEX "SchoolItemClaim_claimantId_createdAt_idx" ON "SchoolItemClaim"("claimantId", "createdAt");
CREATE INDEX "SchoolItemClaim_claimedForId_idx" ON "SchoolItemClaim"("claimedForId");
CREATE UNIQUE INDEX "SchoolItemHandover_itemId_key" ON "SchoolItemHandover"("itemId");
CREATE UNIQUE INDEX "SchoolItemHandover_claimId_key" ON "SchoolItemHandover"("claimId");
CREATE INDEX "SchoolItemHandover_schoolId_collectedAt_idx" ON "SchoolItemHandover"("schoolId", "collectedAt");
CREATE INDEX "SchoolItemAudit_schoolId_itemId_createdAt_idx" ON "SchoolItemAudit"("schoolId", "itemId", "createdAt");
CREATE INDEX "SchoolItemAudit_claimId_createdAt_idx" ON "SchoolItemAudit"("claimId", "createdAt");
CREATE UNIQUE INDEX "SchoolItemClaim_one_successful_claim_per_item_idx" ON "SchoolItemClaim"("itemId") WHERE "status" IN ('APPROVED', 'READY_FOR_COLLECTION', 'RETURNED');

ALTER TABLE "SchoolLostFoundItem" ADD CONSTRAINT "SchoolLostFoundItem_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolLostFoundItem" ADD CONSTRAINT "SchoolLostFoundItem_reporterId_fkey" FOREIGN KEY ("reporterId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolLostFoundItem" ADD CONSTRAINT "SchoolLostFoundItem_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolLostFoundItem" ADD CONSTRAINT "SchoolLostFoundItem_verifiedById_fkey" FOREIGN KEY ("verifiedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "SchoolItemClaim" ADD CONSTRAINT "SchoolItemClaim_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemClaim" ADD CONSTRAINT "SchoolItemClaim_itemId_fkey" FOREIGN KEY ("itemId") REFERENCES "SchoolLostFoundItem"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemClaim" ADD CONSTRAINT "SchoolItemClaim_claimantId_fkey" FOREIGN KEY ("claimantId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemClaim" ADD CONSTRAINT "SchoolItemClaim_claimedForId_fkey" FOREIGN KEY ("claimedForId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemClaim" ADD CONSTRAINT "SchoolItemClaim_reviewedById_fkey" FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "SchoolItemHandover" ADD CONSTRAINT "SchoolItemHandover_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemHandover" ADD CONSTRAINT "SchoolItemHandover_itemId_fkey" FOREIGN KEY ("itemId") REFERENCES "SchoolLostFoundItem"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemHandover" ADD CONSTRAINT "SchoolItemHandover_claimId_fkey" FOREIGN KEY ("claimId") REFERENCES "SchoolItemClaim"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemHandover" ADD CONSTRAINT "SchoolItemHandover_verifiedById_fkey" FOREIGN KEY ("verifiedById") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolItemAudit" ADD CONSTRAINT "SchoolItemAudit_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemAudit" ADD CONSTRAINT "SchoolItemAudit_itemId_fkey" FOREIGN KEY ("itemId") REFERENCES "SchoolLostFoundItem"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SchoolItemAudit" ADD CONSTRAINT "SchoolItemAudit_claimId_fkey" FOREIGN KEY ("claimId") REFERENCES "SchoolItemClaim"("id") ON DELETE CASCADE ON UPDATE CASCADE;
