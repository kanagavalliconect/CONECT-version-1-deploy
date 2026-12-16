CREATE TABLE "SubscriptionPlan" (
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "description" TEXT,
  "price" INTEGER NOT NULL DEFAULT 0,
  "active" BOOLEAN NOT NULL DEFAULT true,
  "isDefault" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "SubscriptionPlan_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SubscriptionPlan_name_key" ON "SubscriptionPlan"("name");
CREATE INDEX "SubscriptionPlan_active_name_idx" ON "SubscriptionPlan"("active", "name");
CREATE UNIQUE INDEX "SubscriptionPlan_name_lower_key" ON "SubscriptionPlan"(LOWER("name"));

CREATE TABLE "SubscriptionPlanModule" (
  "id" TEXT NOT NULL,
  "planId" TEXT NOT NULL,
  "moduleKey" TEXT NOT NULL,
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SubscriptionPlanModule_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SubscriptionPlanModule_planId_moduleKey_key" ON "SubscriptionPlanModule"("planId", "moduleKey");
CREATE INDEX "SubscriptionPlanModule_moduleKey_idx" ON "SubscriptionPlanModule"("moduleKey");

CREATE TABLE "InstitutionSubscription" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "planId" TEXT NOT NULL,
  "startsAt" TIMESTAMP(3) NOT NULL,
  "expiresAt" TIMESTAMP(3) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "InstitutionSubscription_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "InstitutionSubscription_schoolId_key" ON "InstitutionSubscription"("schoolId");
CREATE INDEX "InstitutionSubscription_planId_expiresAt_idx" ON "InstitutionSubscription"("planId", "expiresAt");
CREATE INDEX "InstitutionSubscription_expiresAt_idx" ON "InstitutionSubscription"("expiresAt");

CREATE TABLE "SubscriptionNotification" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "planName" TEXT NOT NULL,
  "expiryDate" DATE NOT NULL,
  "reminderDate" DATE NOT NULL,
  "daysRemaining" INTEGER NOT NULL,
  "title" TEXT NOT NULL,
  "message" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SubscriptionNotification_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SubscriptionNotification_schoolId_reminderDate_key" ON "SubscriptionNotification"("schoolId", "reminderDate");
CREATE INDEX "SubscriptionNotification_createdAt_idx" ON "SubscriptionNotification"("createdAt");

ALTER TABLE "Notification" ADD COLUMN "subscriptionNotificationId" TEXT;
CREATE UNIQUE INDEX "Notification_recipientId_subscriptionNotificationId_key" ON "Notification"("recipientId", "subscriptionNotificationId");

ALTER TABLE "SubscriptionPlanModule" ADD CONSTRAINT "SubscriptionPlanModule_planId_fkey" FOREIGN KEY ("planId") REFERENCES "SubscriptionPlan"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "SubscriptionPlanModule" ADD CONSTRAINT "SubscriptionPlanModule_moduleKey_fkey" FOREIGN KEY ("moduleKey") REFERENCES "modules"("key") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "InstitutionSubscription" ADD CONSTRAINT "InstitutionSubscription_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "InstitutionSubscription" ADD CONSTRAINT "InstitutionSubscription_planId_fkey" FOREIGN KEY ("planId") REFERENCES "SubscriptionPlan"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SubscriptionNotification" ADD CONSTRAINT "SubscriptionNotification_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_subscriptionNotificationId_fkey" FOREIGN KEY ("subscriptionNotificationId") REFERENCES "SubscriptionNotification"("id") ON DELETE SET NULL ON UPDATE CASCADE;
