import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleDestroy,
  OnModuleInit,
  UnauthorizedException,
} from '@nestjs/common';
import { Prisma, Role } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { SchoolsService } from '../schools/schools.service';
import { NotificationsService } from '../notifications/notifications.service';

const DEFAULT_PLANS = [
  { name: 'Basic', description: 'Essential campus management modules.', price: 9999, isDefault: true },
  { name: 'Standard', description: 'Core academic and campus operations.', price: 24999, isDefault: true },
  { name: 'Premium', description: 'All available CONECT modules.', price: 49999, isDefault: true },
];

const BASIC_MODULES = new Set([
  'attendance', 'homework', 'timetable', 'exam_timetable', 'exam_results',
  'report_card', 'fees', 'admission_crm', 'chat', 'events',
]);
const STANDARD_EXCLUSIONS = new Set([
  'gps_tracking', 'virtual_classroom', 'campus_interview', 'hostel',
  'form_builder', 'visitor_pass',
]);
const INSTITUTION_ROLES = new Set<Role>([
  Role.ADMIN, Role.TEACHER, Role.STUDENT, Role.PARENT, Role.STAFF,
]);

type PlanInput = {
  name?: string;
  description?: string | null;
  price?: number;
  active?: boolean;
};

@Injectable()
export class SubscriptionsService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(SubscriptionsService.name);
  private reminderTimer?: ReturnType<typeof setInterval>;

  constructor(
    private readonly prisma: PrismaService,
    private readonly schools: SchoolsService,
    private readonly notifications: NotificationsService,
  ) {}

  async onModuleInit() {
    try {
      await this.ensureDefaultPlans();
    } catch (error) {
      this.logger.error('Unable to initialize subscription plans', error);
    }
    // A persisted unique reminder event makes this safe across restarts and
    // multiple timer executions; expiry access itself is checked per request.
    this.reminderTimer = setInterval(() => {
      void this.generateExpiryReminders().catch((error) =>
        this.logger.error('Subscription reminder run failed', error),
      );
    }, 60 * 60 * 1000);
    this.reminderTimer.unref?.();
    void this.generateExpiryReminders().catch((error) =>
      this.logger.error('Initial subscription reminder run failed', error),
    );
  }

  onModuleDestroy() {
    if (this.reminderTimer) clearInterval(this.reminderTimer);
  }

  private async ensureDefaultPlans() {
    const catalog = await this.schools.getModuleCatalog();
    const moduleKeys = catalog.map((item) => item.key);
    if ((await this.prisma.subscriptionPlan.count()) > 0) return;
    for (const [index, defaults] of DEFAULT_PLANS.entries()) {
      const keys = index === 0
        ? moduleKeys.filter((key) => BASIC_MODULES.has(key))
        : index === 1
          ? moduleKeys.filter((key) => !STANDARD_EXCLUSIONS.has(key))
          : moduleKeys;
      await this.prisma.subscriptionPlan.create({
        data: {
          ...defaults,
          modules: { create: keys.map((moduleKey, order) => ({ moduleKey, sortOrder: order })) },
        },
      });
    }
  }

  async listPlans(activeOnly = false) {
    await this.ensureDefaultPlans();
    return this.prisma.subscriptionPlan.findMany({
      where: activeOnly ? { active: true } : undefined,
      include: { modules: { include: { module: true }, orderBy: { sortOrder: 'asc' } }, _count: { select: { institutions: true } } },
      orderBy: [{ createdAt: 'asc' }, { name: 'asc' }],
    });
  }

  private async findPlan(id: string) {
    const plan = await this.prisma.subscriptionPlan.findUnique({ where: { id } });
    if (!plan) throw new NotFoundException('Subscription plan not found');
    return plan;
  }

  async createPlan(input: PlanInput) {
    const name = input.name?.trim();
    if (!name || name.length > 80) throw new BadRequestException('Plan name is required (maximum 80 characters)');
    const existing = await this.prisma.subscriptionPlan.findFirst({
      where: { name: { equals: name, mode: 'insensitive' } },
    });
    if (existing) throw new ConflictException('A plan with this name already exists');
    if (input.price !== undefined && (!Number.isInteger(input.price) || input.price < 0)) {
      throw new BadRequestException('Plan price must be a non-negative integer');
    }
    return this.prisma.subscriptionPlan.create({
      data: {
        name,
        description: input.description?.trim() || null,
        price: input.price ?? 0,
        active: input.active ?? true,
      },
      include: { modules: { include: { module: true } } },
    });
  }

  async updatePlan(id: string, input: PlanInput) {
    const plan = await this.findPlan(id);
    const data: Prisma.SubscriptionPlanUpdateInput = {};
    if (input.name !== undefined) {
      const name = input.name.trim();
      if (!name || name.length > 80) throw new BadRequestException('Plan name is required (maximum 80 characters)');
      const duplicate = await this.prisma.subscriptionPlan.findFirst({
        where: { id: { not: id }, name: { equals: name, mode: 'insensitive' } },
      });
      if (duplicate) throw new ConflictException('A plan with this name already exists');
      data.name = name;
    }
    if (input.description !== undefined) data.description = input.description?.trim() || null;
    if (input.active !== undefined) data.active = input.active;
    if (input.price !== undefined) {
      if (!Number.isInteger(input.price) || input.price < 0) throw new BadRequestException('Plan price must be a non-negative integer');
      data.price = input.price;
    }
    return this.prisma.subscriptionPlan.update({
      where: { id: plan.id }, data,
      include: { modules: { include: { module: true }, orderBy: { sortOrder: 'asc' } } },
    });
  }

  async deletePlan(id: string) {
    const plan = await this.findPlan(id);
    const assigned = await this.prisma.institutionSubscription.count({ where: { planId: id } });
    if (assigned) throw new ConflictException('This plan is assigned to institutions. Deactivate it or move those institutions first.');
    await this.prisma.subscriptionPlan.delete({ where: { id: plan.id } });
    return { success: true };
  }

  async updatePlanModules(id: string, moduleKeys: string[]) {
    const plan = await this.findPlan(id);
    if (!Array.isArray(moduleKeys) || moduleKeys.some((key) => typeof key !== 'string')) {
      throw new BadRequestException('Module keys must be a list of strings');
    }
    const uniqueKeys = [...new Set(moduleKeys)];
    const catalog = await this.schools.getModuleCatalog();
    const known = new Set(catalog.map((module) => module.key));
    const unknown = uniqueKeys.filter((key) => !known.has(key));
    if (unknown.length) throw new BadRequestException(`Unknown modules: ${unknown.join(', ')}`);
    return this.prisma.$transaction(async (tx) => {
      await tx.subscriptionPlanModule.deleteMany({ where: { planId: id } });
      if (uniqueKeys.length) {
        await tx.subscriptionPlanModule.createMany({
          data: uniqueKeys.map((moduleKey, sortOrder) => ({ planId: id, moduleKey, sortOrder })),
        });
      }
      const assignedInstitutions = await tx.institutionSubscription.findMany({
        where: { planId: id }, select: { schoolId: true },
      });
      // Older School institutions may only have the legacy plan name on the
      // School row. Include those institutions too so removed plan modules
      // are disabled for both legacy and relational assignments.
      const legacyAssignments = await tx.school.findMany({
        where: {
          institutionType: 'SCHOOL',
          subscriptionPlan: { equals: plan.name, mode: 'insensitive' },
          subscription: { is: null },
        },
        select: { id: true },
      });
      const assignedSchoolIds = new Set([
        ...assignedInstitutions.map(({ schoolId }) => schoolId),
        ...legacyAssignments.map(({ id: schoolId }) => schoolId),
      ]);
      for (const schoolId of assignedSchoolIds) {
        for (const module of catalog) {
          const enabled = uniqueKeys.includes(module.key);
          await tx.schoolModule.upsert({
            where: { schoolId_moduleKey: { schoolId, moduleKey: module.key } },
            create: { schoolId, moduleKey: module.key, enabled },
            update: { enabled, updatedBy: 'SUBSCRIPTION_PLAN' },
          });
        }
      }
      return tx.subscriptionPlan.findUniqueOrThrow({
        where: { id }, include: { modules: { include: { module: true }, orderBy: { sortOrder: 'asc' } } },
      });
    });
  }

  private parseDate(value: string | Date, endOfDay = false): Date {
    const date = new Date(value);
    if (!Number.isFinite(date.getTime())) throw new BadRequestException('Invalid subscription date');
    if (endOfDay) return new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate(), 23, 59, 59, 999));
    return new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
  }

  async assignInstitution(schoolId: string, input: { planId: string; startsAt: string; expiresAt: string }) {
    const plan = await this.prisma.subscriptionPlan.findUnique({
      where: { id: input.planId }, include: { modules: { orderBy: { sortOrder: 'asc' } } },
    });
    if (!plan) throw new NotFoundException('Subscription plan not found');
    if (!plan.active) throw new BadRequestException('Select an active subscription plan');
    const startsAt = this.parseDate(input.startsAt);
    const expiresAt = this.parseDate(input.expiresAt, true);
    if (expiresAt < startsAt) throw new BadRequestException('Expiry date must be on or after the start date');
    const modules = await this.schools.getModuleCatalog();
    const assignedKeys = new Set(plan.modules.map((module) => module.moduleKey));
    return this.prisma.$transaction(async (tx) => {
      const school = await tx.school.findFirst({ where: { id: schoolId, institutionType: 'SCHOOL' }, select: { id: true } });
      if (!school) throw new NotFoundException('School institution not found');
      await tx.institutionSubscription.upsert({
        where: { schoolId },
        create: { schoolId, planId: plan.id, startsAt, expiresAt },
        update: { planId: plan.id, startsAt, expiresAt },
      });
      await tx.school.update({
        where: { id: schoolId },
        data: {
          subscriptionPlan: plan.name,
          subscriptionStart: startsAt,
          subscriptionEnd: expiresAt,
        },
      });
      for (const module of modules) {
        await tx.schoolModule.upsert({
          where: { schoolId_moduleKey: { schoolId, moduleKey: module.key } },
          create: { schoolId, moduleKey: module.key, enabled: assignedKeys.has(module.key), activatedAt: assignedKeys.has(module.key) ? new Date() : null },
          update: { enabled: assignedKeys.has(module.key), activatedAt: assignedKeys.has(module.key) ? new Date() : null, updatedBy: 'SUBSCRIPTION_PLAN' },
        });
      }
      return tx.institutionSubscription.findUniqueOrThrow({
        where: { schoolId }, include: { plan: { include: { modules: { include: { module: true } } } }, school: { select: { id: true, name: true, code: true, institutionType: true } } },
      });
    });
  }

  async getInstitutionSubscription(schoolId: string) {
    const school = await this.prisma.school.findUnique({
      where: { id: schoolId },
      include: {
        subscription: {
          include: {
            plan: {
              include: {
                modules: {
                  include: { module: true },
                  orderBy: { sortOrder: 'asc' },
                },
              },
            },
          },
        },
      },
    });
    if (!school || school.institutionType !== 'SCHOOL') throw new NotFoundException('School institution not found');
    const expiresAt = school.subscription?.expiresAt ?? school.subscriptionEnd;
    const daysRemaining = expiresAt ? this.daysRemaining(expiresAt) : null;
    return {
      schoolId,
      schoolName: school.name,
      plan: school.subscription?.plan ?? null,
      planName: school.subscription?.plan.name ?? school.subscriptionPlan,
      startsAt: school.subscription?.startsAt ?? school.subscriptionStart,
      expiresAt,
      daysRemaining,
      status: this.subscriptionStatus(expiresAt),
      modules: school.subscription?.plan.modules.map((item) => item.module) ?? [],
    };
  }

  async getDashboard(query: { status?: string; plan?: string; search?: string }) {
    await this.ensureDefaultPlans();
    const now = this.utcToday();
    const sevenDays = new Date(now.getTime() + 7 * 86400000);
    const schools = await this.prisma.school.findMany({
      where: {
        institutionType: 'SCHOOL',
        ...(query.search ? { name: { contains: query.search.trim(), mode: 'insensitive' as const } } : {}),
      },
      include: { subscription: { include: { plan: true } } },
      orderBy: { name: 'asc' },
    });
    const plans = await this.listPlans();
    const defaultPlanNames = new Set(
      plans.filter((plan) => plan.isDefault).map((plan) => plan.name.toLowerCase()),
    );
    const rows = schools.map((school) => {
      const expiresAt = school.subscription?.expiresAt ?? school.subscriptionEnd;
      const status = this.subscriptionStatus(expiresAt);
      const planName = school.subscription?.plan.name ?? school.subscriptionPlan;
      return {
        id: school.id, name: school.name, code: school.code,
        institutionType: school.institutionType, planId: school.subscription?.planId ?? null,
        planName, startsAt: school.subscription?.startsAt ?? school.subscriptionStart,
        expiresAt, status, daysRemaining: expiresAt ? this.daysRemaining(expiresAt) : null,
        isDefaultPlan: school.subscription?.plan.isDefault ?? defaultPlanNames.has(planName.toLowerCase()),
      };
    }).filter((row) => {
      if (query.status && query.status !== 'ALL' && row.status !== query.status) return false;
      if (query.plan && query.plan !== 'ALL') {
        if (query.plan === 'CUSTOM') return !row.isDefaultPlan;
        return row.planName.toLowerCase() === query.plan.toLowerCase();
      }
      return true;
    });
    const activeSubscriptions = rows.filter((row) => row.status === 'ACTIVE').length;
    const expiringSoon = rows.filter((row) => row.status === 'EXPIRING_SOON').length;
    const expired = rows.filter((row) => row.status === 'EXPIRED').length;
    const institutionByPlan = rows.reduce<Record<string, number>>((map, row) => {
      map[row.planName] = (map[row.planName] ?? 0) + 1;
      return map;
    }, {});
    return {
      totalInstitutions: schools.length,
      activeSubscriptions: activeSubscriptions,
      expiringWithin7Days: expiringSoon,
      expiredSubscriptions: expired,
      institutionsByPlan: institutionByPlan,
      institutions: rows,
      plans: plans.map(({ id, name }) => ({ id, name })),
      asOf: now.toISOString(),
      sevenDayWindowEndsAt: sevenDays.toISOString(),
    };
  }

  async listNotifications() {
    return this.prisma.subscriptionNotification.findMany({
      include: { school: { select: { id: true, name: true, code: true } }, notifications: { select: { id: true, recipientId: true, isRead: true } } },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });
  }

  private utcToday(now = new Date()) {
    return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
  }

  daysRemaining(expiresAt: Date) {
    const delta = this.utcToday(expiresAt).getTime() - this.utcToday().getTime();
    return Math.ceil(delta / 86400000);
  }

  subscriptionStatus(expiresAt: Date | null) {
    if (!expiresAt) return 'ACTIVE';
    const days = this.daysRemaining(expiresAt);
    if (days < 0) return 'EXPIRED';
    if (days <= 7) return 'EXPIRING_SOON';
    return 'ACTIVE';
  }

  async assertInstitutionAccess(schoolId: string | null | undefined, role: Role | string) {
    if (!schoolId || role === Role.SUPER_ADMIN || !INSTITUTION_ROLES.has(role as Role)) return;
    const school = await this.prisma.school.findUnique({
      where: { id: schoolId },
      select: { name: true, subscriptionEnd: true, subscription: { select: { expiresAt: true } } },
    });
    if (!school) throw new UnauthorizedException("Your institution's subscription has expired. Please contact your institution administrator.");
    const expiry = school.subscription?.expiresAt ?? school.subscriptionEnd;
    if (expiry && this.subscriptionStatus(expiry) === 'EXPIRED') {
      throw new UnauthorizedException("Your institution's subscription has expired. Please contact your institution administrator.");
    }
  }

  async generateExpiryReminders(now = new Date()) {
    const today = this.utcToday(now);
    const candidates = await this.prisma.school.findMany({
      where: { institutionType: 'SCHOOL' },
      select: {
        id: true, name: true, subscriptionPlan: true, subscriptionEnd: true,
        subscription: { select: { expiresAt: true, plan: { select: { name: true } } } },
      },
    });
    const superAdmins = await this.prisma.user.findMany({
      where: { role: Role.SUPER_ADMIN, status: { not: 'BLOCKED' } },
      select: { id: true },
    });
    for (const school of candidates) {
      const expiry = school.subscription?.expiresAt ?? school.subscriptionEnd;
      if (!expiry) continue;
      const date = this.utcToday(expiry);
      if (date < today) continue;
      const firstReminder = new Date(date.getTime() - 7 * 86400000);
      const lastReminder = date < today ? date : today;
      if (firstReminder > lastReminder) continue;
      const planName = school.subscription?.plan.name ?? school.subscriptionPlan;
      const title = 'Subscription expiry reminder';
      for (let reminderDate = firstReminder; reminderDate <= lastReminder; reminderDate = new Date(reminderDate.getTime() + 86400000)) {
        const daysRemaining = Math.round((date.getTime() - reminderDate.getTime()) / 86400000);
        const message = `Institution ${school.name} subscription (${planName}) expires in ${daysRemaining} ${daysRemaining === 1 ? 'day' : 'days'} on ${date.toISOString().slice(0, 10)}. Please renew or extend the subscription.`;
        try {
          const isNewReminder = await this.prisma.$transaction(async (tx) => {
            const existing = await tx.subscriptionNotification.findUnique({
              where: { schoolId_reminderDate: { schoolId: school.id, reminderDate } },
            });
            const event = await tx.subscriptionNotification.upsert({
              where: { schoolId_reminderDate: { schoolId: school.id, reminderDate } },
              create: { schoolId: school.id, planName, expiryDate: date, reminderDate, daysRemaining, title, message },
              update: { planName, expiryDate: date, daysRemaining, title, message },
            });
            if (!existing && superAdmins.length) {
              await tx.notification.createMany({
                data: superAdmins.map((admin) => ({
                  recipientId: admin.id,
                  type: 'SUBSCRIPTION_EXPIRY',
                  title,
                  message,
                  entityId: school.id,
                  entityType: 'INSTITUTION_SUBSCRIPTION',
                  subscriptionNotificationId: event.id,
                })),
                skipDuplicates: true,
              });
            } else if (existing) {
              await tx.notification.updateMany({
                where: { subscriptionNotificationId: existing.id },
                data: { title, message, entityId: school.id },
              });
            }
            return existing == null;
          });
          if (isNewReminder && superAdmins.length) {
            await this.notifications.sendPushNotification(
              superAdmins.map((admin) => admin.id),
              { type: 'SUBSCRIPTION_EXPIRY', title, message, entityId: school.id, entityType: 'INSTITUTION_SUBSCRIPTION' },
            );
          }
        } catch (error) {
          // The unique institution/reminder-date constraint makes overlapping
          // runs idempotent while expiry edits update the reminder schedule.
          if (!(error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002')) throw error;
        }
      }
    }
  }
}
