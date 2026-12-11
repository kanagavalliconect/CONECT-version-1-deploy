-- CreateEnum
CREATE TYPE "StoreOrderStatus" AS ENUM ('PENDING', 'APPROVED', 'PROCESSING', 'READY_FOR_PICKUP', 'DISTRIBUTED', 'CANCELLED');

-- CreateEnum
CREATE TYPE "StorePaymentStatus" AS ENUM ('UNPAID', 'PENDING_VERIFICATION', 'PAID', 'FAILED', 'REFUNDED');

-- CreateEnum
CREATE TYPE "StorePaymentMethod" AS ENUM ('CASH', 'BANK_TRANSFER', 'UPI', 'ONLINE', 'WAIVED');

-- CreateTable
CREATE TABLE "store_products" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "category" TEXT NOT NULL,
    "imageUrls" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "allowedRoles" TEXT[] DEFAULT ARRAY['PARENT', 'TEACHER', 'STUDENT']::TEXT[],
    "classRoomIds" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "minQuantity" INTEGER NOT NULL DEFAULT 1,
    "maxQuantity" INTEGER NOT NULL DEFAULT 20,
    "lowStockThreshold" INTEGER NOT NULL DEFAULT 5,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdById" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "store_products_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_variants" (
    "id" TEXT NOT NULL,
    "productId" TEXT NOT NULL,
    "sku" TEXT,
    "label" TEXT NOT NULL,
    "size" TEXT,
    "color" TEXT,
    "unitPrice" DECIMAL(12,2) NOT NULL,
    "stockQuantity" INTEGER NOT NULL DEFAULT 0,
    "reservedQuantity" INTEGER NOT NULL DEFAULT 0,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "store_variants_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_carts" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "parentId" TEXT NOT NULL,
    "childId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "store_carts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_cart_items" (
    "id" TEXT NOT NULL,
    "cartId" TEXT NOT NULL,
    "productId" TEXT NOT NULL,
    "variantId" TEXT NOT NULL,
    "quantity" INTEGER NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "store_cart_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_orders" (
    "id" TEXT NOT NULL,
    "orderNumber" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "parentId" TEXT NOT NULL,
    "studentId" TEXT NOT NULL,
    "classRoomId" TEXT,
    "assignedTeacherId" TEXT,
    "status" "StoreOrderStatus" NOT NULL DEFAULT 'PENDING',
    "paymentStatus" "StorePaymentStatus" NOT NULL DEFAULT 'UNPAID',
    "subtotal" DECIMAL(12,2) NOT NULL,
    "discountAmount" DECIMAL(12,2) NOT NULL DEFAULT 0,
    "totalAmount" DECIMAL(12,2) NOT NULL,
    "notes" TEXT,
    "academicYear" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "store_orders_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_order_items" (
    "id" TEXT NOT NULL,
    "orderId" TEXT NOT NULL,
    "productId" TEXT NOT NULL,
    "variantId" TEXT NOT NULL,
    "productNameSnapshot" TEXT NOT NULL,
    "variantSnapshot" TEXT NOT NULL,
    "unitPrice" DECIMAL(12,2) NOT NULL,
    "quantity" INTEGER NOT NULL,
    "distributedQuantity" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "store_order_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_payments" (
    "id" TEXT NOT NULL,
    "orderId" TEXT NOT NULL,
    "amount" DECIMAL(12,2) NOT NULL,
    "method" "StorePaymentMethod" NOT NULL,
    "status" "StorePaymentStatus" NOT NULL DEFAULT 'PENDING_VERIFICATION',
    "reference" TEXT,
    "transactionId" TEXT,
    "provider" TEXT,
    "verifiedById" TEXT,
    "verifiedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "store_payments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_order_status_history" (
    "id" TEXT NOT NULL,
    "orderId" TEXT NOT NULL,
    "from" "StoreOrderStatus",
    "to" "StoreOrderStatus" NOT NULL,
    "actorId" TEXT,
    "note" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "store_order_status_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_distributions" (
    "id" TEXT NOT NULL,
    "orderId" TEXT NOT NULL,
    "distributedById" TEXT NOT NULL,
    "quantity" INTEGER NOT NULL,
    "note" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "store_distributions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "store_inventory_changes" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "productId" TEXT NOT NULL,
    "variantId" TEXT NOT NULL,
    "delta" INTEGER NOT NULL,
    "reason" TEXT NOT NULL,
    "actorId" TEXT,
    "referenceId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "store_inventory_changes_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "store_products_schoolId_isActive_category_idx" ON "store_products"("schoolId", "isActive", "category");

-- CreateIndex
CREATE INDEX "store_variants_productId_isActive_idx" ON "store_variants"("productId", "isActive");

-- CreateIndex
CREATE INDEX "store_carts_schoolId_parentId_idx" ON "store_carts"("schoolId", "parentId");

-- CreateIndex
CREATE UNIQUE INDEX "store_carts_parentId_childId_key" ON "store_carts"("parentId", "childId");

-- CreateIndex
CREATE UNIQUE INDEX "store_cart_items_cartId_variantId_key" ON "store_cart_items"("cartId", "variantId");

-- CreateIndex
CREATE UNIQUE INDEX "store_orders_orderNumber_key" ON "store_orders"("orderNumber");

-- CreateIndex
CREATE INDEX "store_orders_schoolId_status_createdAt_idx" ON "store_orders"("schoolId", "status", "createdAt");

-- CreateIndex
CREATE INDEX "store_orders_parentId_createdAt_idx" ON "store_orders"("parentId", "createdAt");

-- CreateIndex
CREATE INDEX "store_orders_studentId_createdAt_idx" ON "store_orders"("studentId", "createdAt");

-- CreateIndex
CREATE INDEX "store_orders_assignedTeacherId_status_idx" ON "store_orders"("assignedTeacherId", "status");

-- CreateIndex
CREATE INDEX "store_order_items_orderId_idx" ON "store_order_items"("orderId");

-- CreateIndex
CREATE INDEX "store_payments_orderId_status_idx" ON "store_payments"("orderId", "status");

-- CreateIndex
CREATE INDEX "store_order_status_history_orderId_createdAt_idx" ON "store_order_status_history"("orderId", "createdAt");

-- CreateIndex
CREATE INDEX "store_distributions_orderId_createdAt_idx" ON "store_distributions"("orderId", "createdAt");

-- CreateIndex
CREATE INDEX "store_inventory_changes_schoolId_createdAt_idx" ON "store_inventory_changes"("schoolId", "createdAt");

-- CreateIndex
CREATE INDEX "store_inventory_changes_variantId_createdAt_idx" ON "store_inventory_changes"("variantId", "createdAt");

-- AddForeignKey
ALTER TABLE "store_products" ADD CONSTRAINT "store_products_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_variants" ADD CONSTRAINT "store_variants_productId_fkey" FOREIGN KEY ("productId") REFERENCES "store_products"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_carts" ADD CONSTRAINT "store_carts_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_cart_items" ADD CONSTRAINT "store_cart_items_cartId_fkey" FOREIGN KEY ("cartId") REFERENCES "store_carts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_cart_items" ADD CONSTRAINT "store_cart_items_productId_fkey" FOREIGN KEY ("productId") REFERENCES "store_products"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_cart_items" ADD CONSTRAINT "store_cart_items_variantId_fkey" FOREIGN KEY ("variantId") REFERENCES "store_variants"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_orders" ADD CONSTRAINT "store_orders_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_orders" ADD CONSTRAINT "store_orders_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_order_items" ADD CONSTRAINT "store_order_items_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "store_orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_order_items" ADD CONSTRAINT "store_order_items_productId_fkey" FOREIGN KEY ("productId") REFERENCES "store_products"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_order_items" ADD CONSTRAINT "store_order_items_variantId_fkey" FOREIGN KEY ("variantId") REFERENCES "store_variants"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_payments" ADD CONSTRAINT "store_payments_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "store_orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_order_status_history" ADD CONSTRAINT "store_order_status_history_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "store_orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_distributions" ADD CONSTRAINT "store_distributions_orderId_fkey" FOREIGN KEY ("orderId") REFERENCES "store_orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_inventory_changes" ADD CONSTRAINT "store_inventory_changes_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_inventory_changes" ADD CONSTRAINT "store_inventory_changes_productId_fkey" FOREIGN KEY ("productId") REFERENCES "store_products"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "store_inventory_changes" ADD CONSTRAINT "store_inventory_changes_variantId_fkey" FOREIGN KEY ("variantId") REFERENCES "store_variants"("id") ON DELETE CASCADE ON UPDATE CASCADE;

