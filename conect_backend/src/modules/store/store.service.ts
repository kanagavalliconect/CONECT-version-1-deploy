import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Role, StoreOrderStatus, StorePaymentMethod, StorePaymentStatus } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

const orderInclude = {
  items: { include: { product: { select: { id: true, imageUrls: true } }, variant: true } },
  payments: { orderBy: { createdAt: 'desc' as const } },
  statusHistory: { orderBy: { createdAt: 'desc' as const } },
};

@Injectable()
export class StoreService {
  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}

  async listProducts(user: JwtUser, category?: string, includeInactive = false) {
    const classRoomId = user.role === Role.STUDENT
      ? (await this.prisma.studentProfile.findUnique({ where: { userId: user.id }, select: { classRoomId: true } }))?.classRoomId
      : undefined;
    return this.prisma.storeProduct.findMany({
      where: {
        schoolId: user.schoolId,
        ...(includeInactive ? {} : { isActive: true }),
        ...(category ? { category } : {}),
        ...(!includeInactive ? { allowedRoles: { has: user.role } } : {}),
        ...(classRoomId && !includeInactive ? { OR: [{ classRoomIds: { isEmpty: true } }, { classRoomIds: { has: classRoomId } }] } : {}),
      },
      include: { variants: { where: includeInactive ? {} : { isActive: true }, orderBy: [{ size: 'asc' }, { label: 'asc' }] } },
      orderBy: [{ category: 'asc' }, { name: 'asc' }],
    });
  }

  async createProduct(user: JwtUser, body: any) {
    const name = this.requiredText(body.name, 'Product name');
    const category = this.requiredText(body.category, 'Category');
    const variants = Array.isArray(body.variants) ? body.variants : [];
    if (!variants.length) throw new BadRequestException('Add at least one size or product variant.');
    return this.prisma.storeProduct.create({
      data: {
        schoolId: user.schoolId,
        name,
        category,
        description: body.description ? String(body.description).slice(0, 2000) : null,
        imageUrls: Array.isArray(body.imageUrls) ? body.imageUrls.filter((x: any) => typeof x === 'string') : [],
        allowedRoles: Array.isArray(body.allowedRoles) ? body.allowedRoles : ['PARENT', 'TEACHER', 'STUDENT'],
        classRoomIds: Array.isArray(body.classRoomIds) ? body.classRoomIds : [],
        minQuantity: this.positiveInt(body.minQuantity, 1),
        maxQuantity: this.positiveInt(body.maxQuantity, 20),
        lowStockThreshold: this.positiveInt(body.lowStockThreshold, 5),
        isActive: body.isActive !== false,
        createdById: user.id,
        variants: { create: variants.map((v: any) => this.variantData(v)) },
      },
      include: { variants: true },
    });
  }

  async getCart(user: JwtUser, childId: string) {
    await this.requireParentChild(user, childId);
    const cart = await this.prisma.storeCart.upsert({
      where: { parentId_childId: { parentId: user.id, childId } },
      create: { schoolId: user.schoolId, parentId: user.id, childId },
      update: {},
      include: { items: { include: { product: true, variant: true }, orderBy: { createdAt: 'asc' } } },
    });
    return cart;
  }

  async addCartItem(user: JwtUser, body: any) {
    const childId = this.requiredText(body.childId, 'Student');
    const variantId = this.requiredText(body.variantId, 'Product variant');
    const quantity = Number(body.quantity);
    if (!Number.isInteger(quantity) || quantity < 1) throw new BadRequestException('Enter a valid quantity.');
    const child = await this.requireParentChild(user, childId);
    const variant = await this.prisma.storeVariant.findFirst({ where: { id: variantId, isActive: true, product: { schoolId: user.schoolId, isActive: true } }, include: { product: true } });
    if (!variant) throw new NotFoundException('Product variant not found.');
    if (!variant.product.allowedRoles.includes(Role.PARENT)) throw new ForbiddenException('This product is not available to parents.');
    const classId = child.studentProfile?.classRoomId;
    if (variant.product.classRoomIds.length && (!classId || !variant.product.classRoomIds.includes(classId))) throw new ForbiddenException('This product is not available for this student’s class.');
    if (quantity < variant.product.minQuantity || quantity > variant.product.maxQuantity) throw new BadRequestException(`Quantity must be between ${variant.product.minQuantity} and ${variant.product.maxQuantity}.`);
    const cart = await this.getCart(user, childId);
    const existing = cart.items.find((x) => x.variantId === variantId);
    if (quantity + (existing?.quantity ?? 0) > variant.stockQuantity) throw new BadRequestException('Cart quantity exceeds available stock.');
    return this.prisma.storeCartItem.upsert({
      where: { cartId_variantId: { cartId: cart.id, variantId } },
      create: { cartId: cart.id, productId: variant.productId, variantId, quantity },
      update: { quantity: { increment: quantity } },
      include: { product: true, variant: true },
    });
  }

  async updateCartItem(user: JwtUser, itemId: string, body: any) {
    const quantity = Number(body.quantity);
    if (!Number.isInteger(quantity) || quantity < 0) throw new BadRequestException('Quantity must be zero or a positive whole number.');
    const item = await this.prisma.storeCartItem.findFirst({ where: { id: itemId, cart: { schoolId: user.schoolId, parentId: user.id } }, include: { cart: true, product: true, variant: true } });
    if (!item) throw new NotFoundException('Cart item not found.');
    if (quantity === 0) return this.prisma.storeCartItem.delete({ where: { id: itemId } });
    if (quantity < item.product.minQuantity || quantity > item.product.maxQuantity) throw new BadRequestException(`Quantity must be between ${item.product.minQuantity} and ${item.product.maxQuantity}.`);
    if (quantity > item.variant.stockQuantity) throw new BadRequestException('Cart quantity exceeds available stock.');
    return this.prisma.storeCartItem.update({ where: { id: itemId }, data: { quantity }, include: { product: true, variant: true } });
  }

  async removeCartItem(user: JwtUser, itemId: string) {
    const item = await this.prisma.storeCartItem.findFirst({ where: { id: itemId, cart: { schoolId: user.schoolId, parentId: user.id } } });
    if (!item) throw new NotFoundException('Cart item not found.');
    await this.prisma.storeCartItem.delete({ where: { id: itemId } });
    return { success: true };
  }

  async updateProduct(user: JwtUser, id: string, body: any) {
    await this.getProductInSchool(user.schoolId, id);
    const data: any = {};
    for (const key of ['name', 'category', 'description', 'imageUrls', 'allowedRoles', 'classRoomIds', 'minQuantity', 'maxQuantity', 'lowStockThreshold', 'isActive']) {
      if (body[key] !== undefined) data[key] = body[key];
    }
    if (body.variants === undefined) {
      return this.prisma.storeProduct.update({ where: { id }, data, include: { variants: true } });
    }
    if (!Array.isArray(body.variants) || body.variants.length === 0) {
      throw new BadRequestException('A product must have at least one variant.');
    }
    return this.prisma.$transaction(async (tx) => {
      const current = await tx.storeVariant.findMany({ where: { productId: id }, select: { id: true, stockQuantity: true, reservedQuantity: true } });
      const currentIds = new Set(current.map((variant) => variant.id));
      for (const input of body.variants) {
        if (input.id) {
          const variantId = String(input.id);
          if (!currentIds.has(variantId)) throw new BadRequestException('A product variant does not belong to this product.');
          const parsed = this.variantData(input);
          const previous = current.find((variant) => variant.id === variantId)!;
          if (parsed.stockQuantity < previous.reservedQuantity) {
            throw new BadRequestException('Available stock cannot be lower than the quantity reserved for current orders.');
          }
          if (parsed.stockQuantity !== previous.stockQuantity) {
            await tx.storeInventoryChange.create({
              data: {
                schoolId: user.schoolId,
                productId: id,
                variantId,
                delta: parsed.stockQuantity - previous.stockQuantity,
                reason: 'Stock adjusted from product details',
                actorId: user.id,
              },
            });
          }
          await tx.storeVariant.update({
            where: { id: variantId },
            data: parsed,
          });
        } else {
          await tx.storeVariant.create({ data: { ...this.variantData(input), productId: id } });
        }
      }
      const updated = await tx.storeProduct.update({ where: { id }, data, include: { variants: true } });
      return updated;
    });
  }

  async deleteProduct(user: JwtUser, id: string) {
    const product = await this.prisma.storeProduct.findFirst({
      where: { id, schoolId: user.schoolId },
      select: {
        id: true,
        _count: { select: { orderItems: true, cartItems: true } },
      },
    });
    if (!product) throw new NotFoundException('Store product not found.');
    if (product._count.orderItems > 0) {
      throw new BadRequestException(
        'This product is part of order history and cannot be deleted. Hide it from the catalogue instead.',
      );
    }
    if (product._count.cartItems > 0) {
      throw new BadRequestException(
        'This product is currently in a parent cart. Remove it from carts before deleting.',
      );
    }
    await this.prisma.storeProduct.delete({ where: { id } });
    return { success: true, message: 'Store product deleted.' };
  }

  async adjustStock(user: JwtUser, variantId: string, body: any) {
    const delta = Number(body.delta);
    if (!Number.isInteger(delta) || delta === 0) throw new BadRequestException('Stock delta must be a non-zero whole number.');
    const reason = this.requiredText(body.reason, 'Adjustment reason');
    const variant = await this.prisma.storeVariant.findFirst({ where: { id: variantId, product: { schoolId: user.schoolId } }, include: { product: true } });
    if (!variant) throw new NotFoundException('Product variant not found.');
    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.storeVariant.updateMany({ where: { id: variantId, stockQuantity: { gte: delta < 0 ? -delta : 0 } }, data: { stockQuantity: { increment: delta } } });
      if (!updated.count) throw new BadRequestException('This adjustment would make available stock negative.');
      const [current] = await Promise.all([
        tx.storeVariant.findUnique({ where: { id: variantId } }),
        tx.storeInventoryChange.create({ data: { schoolId: user.schoolId, productId: variant.productId, variantId, delta, reason, actorId: user.id } }),
      ]);
      if (current && current.stockQuantity <= variant.product.lowStockThreshold) {
        const admins = await tx.user.findMany({ where: { schoolId: user.schoolId, role: Role.ADMIN }, select: { id: true } });
        await this.notifications.createNotifications(admins.map((x) => x.id), { actorId: user.id, type: 'STORE_LOW_STOCK', title: 'School store stock is low', message: `${variant.product.name} (${variant.label}) has ${current.stockQuantity} left.`, entityId: variant.productId, entityType: 'STORE_PRODUCT' });
      }
      return current;
    });
  }

  async createOrder(user: JwtUser, body: any) {
    const childId = this.requiredText(body.childId, 'Student');
    const child = await this.prisma.parentChild.findFirst({ where: { parentId: user.id, childId, child: { schoolId: user.schoolId, role: Role.STUDENT } }, include: { child: { include: { studentProfile: { include: { classRoom: true } } } } } });
    if (!child) throw new ForbiddenException('You can only order for a student linked to your parent account.');
    const rows = Array.isArray(body.items) ? body.items : [];
    if (!rows.length) throw new BadRequestException('Your cart is empty.');
    const normalized = new Map<string, number>();
    for (const row of rows) {
      const variantId = String(row.variantId ?? '');
      const quantity = Number(row.quantity);
      if (!variantId || !Number.isInteger(quantity) || quantity < 1) throw new BadRequestException('Each order item needs a variant and a valid quantity.');
      normalized.set(variantId, (normalized.get(variantId) ?? 0) + quantity);
    }
    const productClassId = child.child.studentProfile?.classRoomId ?? null;
    const created = await this.prisma.$transaction(async (tx) => {
      const lineData: any[] = [];
      let subtotal = 0;
      for (const [variantId, quantity] of normalized) {
        const variant = await tx.storeVariant.findFirst({ where: { id: variantId, isActive: true, product: { schoolId: user.schoolId, isActive: true } }, include: { product: true } });
        if (!variant) throw new NotFoundException('One of the selected products is no longer available.');
        if (!variant.product.allowedRoles.includes(Role.PARENT) || (variant.product.classRoomIds.length && (!productClassId || !variant.product.classRoomIds.includes(productClassId)))) throw new ForbiddenException(`${variant.product.name} is not available for this student.`);
        if (quantity < variant.product.minQuantity || quantity > variant.product.maxQuantity) throw new BadRequestException(`${variant.product.name} quantity must be between ${variant.product.minQuantity} and ${variant.product.maxQuantity}.`);
        const changed = await tx.storeVariant.updateMany({ where: { id: variant.id, stockQuantity: { gte: quantity } }, data: { stockQuantity: { decrement: quantity } } });
        if (!changed.count) throw new BadRequestException(`${variant.product.name} is out of stock for the selected quantity.`);
        const price = Number(variant.unitPrice);
        subtotal += price * quantity;
        lineData.push({ variant, quantity, price });
        await tx.storeInventoryChange.create({ data: { schoolId: user.schoolId, productId: variant.productId, variantId, delta: -quantity, reason: 'Store order reserved', actorId: user.id } });
      }
      const orderNumber = `CS-${Date.now().toString(36).toUpperCase()}-${Math.floor(Math.random() * 1000).toString().padStart(3, '0')}`;
      const order = await tx.storeOrder.create({
        data: {
          orderNumber, schoolId: user.schoolId, parentId: user.id, studentId: childId,
          classRoomId: productClassId, assignedTeacherId: child.child.studentProfile?.classRoom?.classTeacherId ?? null,
          subtotal, totalAmount: subtotal, notes: body.notes ? String(body.notes).slice(0, 500) : null,
          academicYear: child.child.studentProfile?.classRoom?.academicYear,
          statusHistory: { create: { to: StoreOrderStatus.PENDING, actorId: user.id, note: 'Order placed' } },
          items: { create: lineData.map(({ variant, quantity, price }) => ({ productId: variant.productId, variantId: variant.id, productNameSnapshot: variant.product.name, variantSnapshot: variant.label, unitPrice: price, quantity })) },
        }, include: orderInclude,
      });
      const cart = await tx.storeCart.findUnique({ where: { parentId_childId: { parentId: user.id, childId } }, select: { id: true } });
      if (cart) await tx.storeCartItem.deleteMany({ where: { cartId: cart.id, variantId: { in: [...normalized.keys()] } } });
      return order;
    });
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: Role.ADMIN }, select: { id: true } });
    await this.notifications.createNotifications(admins.map((x) => x.id), { actorId: user.id, type: 'STORE_ORDER', title: 'New school store order', message: `${user.name} placed order ${created.orderNumber}.`, entityId: created.id, entityType: 'STORE_ORDER' });
    if (created.assignedTeacherId) await this.notifications.createNotification({ recipientId: created.assignedTeacherId, actorId: user.id, type: 'STORE_ORDER_ASSIGNED', title: 'Class store order received', message: `Order ${created.orderNumber} is assigned to your class.`, entityId: created.id, entityType: 'STORE_ORDER' });
    return created;
  }

  async listOrders(user: JwtUser) {
    const orders = await this.prisma.storeOrder.findMany({ where: { schoolId: user.schoolId, ...this.orderScope(user) }, include: { ...orderInclude, school: { select: { name: true } } }, orderBy: { createdAt: 'desc' }, take: 100 });
    return this.attachOrderPeople(orders, user.schoolId);
  }

  async getOrder(user: JwtUser, id: string) {
    const order = await this.prisma.storeOrder.findFirst({ where: { id, schoolId: user.schoolId, ...this.orderScope(user) }, include: { ...orderInclude, school: { select: { name: true } } } });
    if (!order) throw new NotFoundException('Store order not found.');
    const [withPeople] = await this.attachOrderPeople([order], user.schoolId);
    return withPeople;
  }

  async submitPayment(user: JwtUser, id: string, body: any) {
    const order = await this.prisma.storeOrder.findFirst({ where: { id, schoolId: user.schoolId, parentId: user.id } });
    if (!order) throw new NotFoundException('Store order not found.');
    if (order.paymentStatus === StorePaymentStatus.PAID) throw new BadRequestException('This order is already paid.');
    if (order.status === StoreOrderStatus.CANCELLED || order.status === StoreOrderStatus.DISTRIBUTED) throw new BadRequestException('Payment cannot be submitted for a cancelled or completed order.');
    const method = String(body.method ?? '').toUpperCase() as StorePaymentMethod;
    if (method !== StorePaymentMethod.CASH && method !== StorePaymentMethod.BANK_TRANSFER && method !== StorePaymentMethod.UPI && method !== StorePaymentMethod.ONLINE) throw new BadRequestException('Choose cash, bank transfer, UPI, or online payment.');
    const nextStatus = order.status === StoreOrderStatus.PENDING || order.status === StoreOrderStatus.APPROVED
      ? StoreOrderStatus.READY_FOR_PICKUP
      : order.status;
    const result = await this.prisma.$transaction(async (tx) => {
      const pendingPayment = await tx.storePayment.findFirst({
        where: { orderId: id, status: StorePaymentStatus.PENDING_VERIFICATION },
        orderBy: { createdAt: 'desc' },
      });
      const payment = pendingPayment
        ? await tx.storePayment.update({
            where: { id: pendingPayment.id },
            data: {
              method,
              status: StorePaymentStatus.PAID,
              reference: body.reference ? String(body.reference).slice(0, 200) : pendingPayment.reference,
            },
          })
        : await tx.storePayment.create({
            data: {
              orderId: id,
              amount: order.totalAmount,
              method,
              status: StorePaymentStatus.PAID,
              reference: body.reference ? String(body.reference).slice(0, 200) : null,
            },
          });
      const updatedOrder = await tx.storeOrder.update({
        where: { id },
        data: {
          paymentStatus: StorePaymentStatus.PAID,
          status: nextStatus,
          ...(nextStatus !== order.status ? { statusHistory: { create: { from: order.status, to: nextStatus, actorId: user.id, note: 'Payment submitted; order is ready for class delivery.' } } } : {}),
        },
      });
      return { payment, order: updatedOrder };
    });
    if (nextStatus === StoreOrderStatus.READY_FOR_PICKUP && order.assignedTeacherId) {
      await this.notifications.createNotification({
        recipientId: order.assignedTeacherId,
        actorId: user.id,
        type: 'STORE_ORDER_READY_FOR_CLASS',
        title: 'Order ready for class delivery',
        message: `Order ${order.orderNumber} is recorded as paid and ready to deliver to your class.`,
        entityId: id,
        entityType: 'STORE_ORDER',
      });
    }
    return { payment: result.payment, order: result.order, message: 'Payment recorded. The order is ready for class delivery.' };
  }

  async cancelOrder(user: JwtUser, id: string) {
    const order = await this.prisma.storeOrder.findFirst({ where: { id, schoolId: user.schoolId, ...(user.role === Role.PARENT ? { parentId: user.id } : {}) }, include: { items: true } });
    if (!order) throw new NotFoundException('Store order not found.');
    if (order.status !== StoreOrderStatus.PENDING && order.status !== StoreOrderStatus.APPROVED) throw new BadRequestException('This order can no longer be cancelled.');
    await this.prisma.$transaction(async (tx) => {
      await tx.storeOrder.update({ where: { id }, data: { status: StoreOrderStatus.CANCELLED, statusHistory: { create: { from: order.status, to: StoreOrderStatus.CANCELLED, actorId: user.id, note: 'Order cancelled; reserved stock returned' } } } });
      for (const item of order.items) {
        await tx.storeVariant.update({ where: { id: item.variantId }, data: { stockQuantity: { increment: item.quantity } } });
        await tx.storeInventoryChange.create({ data: { schoolId: user.schoolId, productId: item.productId, variantId: item.variantId, delta: item.quantity, reason: 'Cancelled store order returned to stock', actorId: user.id, referenceId: id } });
      }
    });
    return this.getOrder(user, id);
  }

  async adminUpdateOrder(user: JwtUser, id: string, body: any) {
    const order = await this.prisma.storeOrder.findFirst({ where: { id, schoolId: user.schoolId }, include: { items: true } });
    if (!order) throw new NotFoundException('Store order not found.');
    const requestedStatus = body.status ? String(body.status).toUpperCase() as StoreOrderStatus : order.status;
    if (body.status && !Object.values(StoreOrderStatus).includes(requestedStatus)) throw new BadRequestException('Invalid order status.');
    const status = requestedStatus;
    const updated = await this.prisma.$transaction(async (tx) => {
      if (status === StoreOrderStatus.CANCELLED && order.status !== StoreOrderStatus.CANCELLED) {
        for (const item of order.items) {
          await tx.storeVariant.update({ where: { id: item.variantId }, data: { stockQuantity: { increment: item.quantity } } });
          await tx.storeInventoryChange.create({ data: { schoolId: user.schoolId, productId: item.productId, variantId: item.variantId, delta: item.quantity, reason: 'Cancelled store order returned to stock', actorId: user.id, referenceId: id } });
        }
      }
      const result = await tx.storeOrder.update({ where: { id }, data: {
        status,
        ...(body.assignedTeacherId !== undefined ? { assignedTeacherId: body.assignedTeacherId || null } : {}),
        ...(status !== order.status ? { statusHistory: { create: { from: order.status, to: status, actorId: user.id, note: body.note ? String(body.note).slice(0, 300) : null } } } : {}),
      }, include: orderInclude });
      return result;
    });
    if (status !== order.status) {
      await this.notifications.createNotification({ recipientId: order.parentId, actorId: user.id, type: 'STORE_ORDER_UPDATED', title: 'School store order updated', message: `Order ${order.orderNumber} is now ${status.replaceAll('_', ' ').toLowerCase()}${updated.paymentStatus === StorePaymentStatus.PAID ? ' and paid' : ''}.`, entityId: id, entityType: 'STORE_ORDER' });
    }
    if (status === StoreOrderStatus.READY_FOR_PICKUP && status !== order.status && order.assignedTeacherId) {
      await this.notifications.createNotification({ recipientId: order.assignedTeacherId, actorId: user.id, type: 'STORE_ORDER_READY_FOR_CLASS', title: 'Order ready for class delivery', message: `Order ${order.orderNumber} is paid and ready to deliver to your class.`, entityId: id, entityType: 'STORE_ORDER' });
    }
    return updated;
  }

  async distribute(user: JwtUser, id: string, body: any) {
    const itemId = this.requiredText(body.itemId, 'Order item');
    const quantity = Number(body.quantity);
    if (!Number.isInteger(quantity) || quantity < 1) throw new BadRequestException('Enter a valid quantity.');
    let order = await this.prisma.storeOrder.findFirst({ where: { id, schoolId: user.schoolId, assignedTeacherId: user.id }, include: { items: true } });
    if (!order) throw new NotFoundException('Assigned store order not found.');
    // Repair orders verified by older code, which marked the payment paid but left status PENDING.
    if (order.status === StoreOrderStatus.PENDING && order.paymentStatus === StorePaymentStatus.PAID) {
      order = await this.prisma.storeOrder.update({
        where: { id },
        data: {
          status: StoreOrderStatus.READY_FOR_PICKUP,
          statusHistory: { create: { from: StoreOrderStatus.PENDING, to: StoreOrderStatus.READY_FOR_PICKUP, actorId: user.id, note: 'Previously verified payment; order prepared for class delivery.' } },
        },
        include: { items: true },
      });
    }
    if (order.status !== StoreOrderStatus.READY_FOR_PICKUP && order.status !== StoreOrderStatus.PROCESSING) throw new BadRequestException('The order is not ready for distribution.');
    const item = order.items.find((x) => x.id === itemId);
    if (!item || item.distributedQuantity + quantity > item.quantity) throw new BadRequestException('Distribution quantity exceeds the remaining items.');
    const result = await this.prisma.$transaction(async (tx) => {
      await tx.storeOrderItem.update({ where: { id: itemId }, data: { distributedQuantity: { increment: quantity } } });
      await tx.storeDistribution.create({ data: { orderId: id, distributedById: user.id, quantity, note: body.note ? String(body.note).slice(0, 300) : null } });
      const remaining = await tx.storeOrderItem.findMany({ where: { orderId: id }, select: { quantity: true, distributedQuantity: true } });
      const done = remaining.every((x) => x.distributedQuantity >= x.quantity);
      return tx.storeOrder.update({ where: { id }, data: done ? { status: StoreOrderStatus.DISTRIBUTED, statusHistory: { create: { from: order.status, to: StoreOrderStatus.DISTRIBUTED, actorId: user.id, note: 'All items distributed' } } } : { status: StoreOrderStatus.PROCESSING } });
    });
    await this.notifications.createNotification({
      recipientId: order.parentId,
      actorId: user.id,
      type: 'STORE_ORDER_DISTRIBUTED',
      title: result.status === StoreOrderStatus.DISTRIBUTED
        ? 'School store order delivered'
        : 'School store item handed out',
      message: result.status === StoreOrderStatus.DISTRIBUTED
        ? `Order ${order.orderNumber} has been delivered to your child's class.`
        : `An item from order ${order.orderNumber} has been handed out in your child's class. The remaining items are still being distributed.`,
      entityId: id,
      entityType: 'STORE_ORDER',
    });
    return { success: true, status: result.status };
  }

  private orderScope(user: JwtUser): any {
    if (user.role === Role.ADMIN || user.role === Role.SUPER_ADMIN) return {};
    if (user.role === Role.PARENT) return { parentId: user.id };
    if (user.role === Role.STUDENT) return { studentId: user.id };
    if (user.role === Role.TEACHER) return { assignedTeacherId: user.id };
    throw new ForbiddenException('Store access is not available to this account.');
  }

  private async getProductInSchool(schoolId: string, id: string) {
    const product = await this.prisma.storeProduct.findFirst({ where: { id, schoolId } });
    if (!product) throw new NotFoundException('Store product not found.');
    return product;
  }

  private async attachOrderPeople(orders: any[], schoolId: string) {
    if (!orders.length) return orders;
    const studentIds = [...new Set(orders.map((order) => order.studentId))];
    const guardianIds = [...new Set(orders.map((order) => order.parentId))];
    const [students, guardians] = await Promise.all([
      this.prisma.user.findMany({
        where: { id: { in: studentIds }, schoolId },
        select: {
          id: true,
          name: true,
          email: true,
          phone: true,
          studentProfile: {
            select: {
              admissionNo: true,
              rollNo: true,
              address: true,
              guardianName: true,
              guardianPhone: true,
              guardianEmail: true,
              classRoom: { select: { name: true, section: true } },
            },
          },
        },
      }),
      this.prisma.user.findMany({
        where: { id: { in: guardianIds }, schoolId },
        select: { id: true, name: true, email: true, phone: true },
      }),
    ]);
    const studentsById = new Map(students.map((student) => [student.id, student]));
    const guardiansById = new Map(guardians.map((guardian) => [guardian.id, guardian]));
    return orders.map((order) => ({
      ...order,
      student: studentsById.get(order.studentId) ?? null,
      guardian: guardiansById.get(order.parentId) ?? null,
    }));
  }

  private async requireParentChild(user: JwtUser, childId: string) {
    const child = await this.prisma.user.findFirst({
      where: { id: childId, schoolId: user.schoolId, role: Role.STUDENT, childParentLinks: { some: { parentId: user.id } } },
      include: { studentProfile: true },
    });
    if (!child) throw new ForbiddenException('You can only manage a cart for a student linked to your parent account.');
    return child;
  }

  private variantData(v: any) {
    const label = this.requiredText(v.label ?? v.size ?? 'Standard', 'Variant label');
    const unitPrice = Number(v.unitPrice);
    const stockQuantity = Number(v.stockQuantity ?? 0);
    if (!Number.isFinite(unitPrice) || unitPrice < 0) throw new BadRequestException('Variant price must be zero or more.');
    if (!Number.isInteger(stockQuantity) || stockQuantity < 0) throw new BadRequestException('Variant stock must be a non-negative whole number.');
    return { label, sku: v.sku ? String(v.sku).slice(0, 100) : null, size: v.size ? String(v.size) : null, color: v.color ? String(v.color) : null, unitPrice, stockQuantity, isActive: v.isActive !== false };
  }

  private requiredText(value: unknown, label: string) {
    const result = typeof value === 'string' ? value.trim() : '';
    if (!result) throw new BadRequestException(`${label} is required.`);
    return result;
  }

  private positiveInt(value: unknown, fallback: number) {
    const n = Number(value ?? fallback);
    return Number.isInteger(n) && n > 0 ? n : fallback;
  }
}
