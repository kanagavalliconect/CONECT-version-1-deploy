import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { CreateCollegeDto } from './dto/create-college.dto';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import * as bcrypt from 'bcrypt';

const VALID_COLLEGE_MODULES = [
  'dashboard',
  'campus',
  'student_mgmt',
  'faculty_mgmt',
  'attendance',
  'timetable',
  'exams',
  'results',
  'homework',
  'lms',
  'library',
  'fees',
  'events',
  'careers',
  'placement',
  'internship',
  'campus_recruit',
  'feed',
  'clubs',
  'games',
  'chat',
  'reports',
];

@Injectable()
export class CollegesService {
  constructor(private prisma: PrismaService) {}

  private async ensureSocialModuleCatalog() {
    await this.prisma.$transaction([
      this.prisma.module.upsert({
        where: { key: 'feed' },
        create: {
          key: 'feed',
          name: 'Campus Feed',
          description: 'Campus posts, photos, and videos.',
          category: 'Communications',
          icon: 'dynamic_feed',
          price: 0,
          defaultPrice: 0,
          isCore: false,
          displayOrder: 150,
        },
        update: {},
      }),
      this.prisma.module.upsert({
        where: { key: 'careers' },
        create: {
          key: 'careers',
          name: 'Campus Careers',
          description: 'Browse and manage campus job opportunities.',
          category: 'Campus Life',
          icon: 'work',
          price: 0,
          defaultPrice: 0,
          isCore: false,
          displayOrder: 160,
        },
        update: {},
      }),
    ]);
  }

  // ═══════════════════════════════════════════════════
  // LIST
  // ═══════════════════════════════════════════════════
  async list() {
    const colleges = await this.prisma.school.findMany({
      where: { institutionType: 'COLLEGE' },
      orderBy: { createdAt: 'desc' },
      include: {
        _count: { select: { users: true } },
        modules: true,
      },
    });

    return colleges.map((c) => ({
      id: c.id,
      name: c.name,
      code: c.code,
      type: c.type,
      affiliatedUniversity: c.affiliatedUniversity,
      city: c.city,
      state: c.state,
      logoUrl: c.logoUrl,
      status: c.status,
      subscriptionPlan: c.subscriptionPlan,
      subscriptionEnd: c.subscriptionEnd?.toISOString() ?? null,
      studentCount: c._count.users,
      modulesEnabled: c.modules.filter((m) => m.enabled).length,
      createdAt: c.createdAt.toISOString(),
    }));
  }

  // ═══════════════════════════════════════════════════
  // GET ONE
  // ═══════════════════════════════════════════════════
  async getById(id: string) {
    const c = await this.prisma.school.findFirst({
      where: { id, institutionType: 'COLLEGE' },
      include: {
        modules: true,
        users: {
          select: {
            id: true,
            name: true,
            email: true,
            role: true,
            avatarUrl: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'asc' },
        },
        _count: { select: { users: true } },
      },
    });
    if (!c) throw new NotFoundException('College not found');

    return {
      ...c,
      subscriptionEnd: c.subscriptionEnd?.toISOString() ?? null,
      subscriptionStart: c.subscriptionStart?.toISOString() ?? null,
      sessionStartDate: c.sessionStartDate?.toISOString() ?? null,
      sessionEndDate: c.sessionEndDate?.toISOString() ?? null,
      createdAt: c.createdAt.toISOString(),
      modules: c.modules.map((m) => ({
        moduleKey: m.moduleKey,
        enabled: m.enabled,
      })),
      users: c.users.map((u) => ({
        ...u,
        createdAt: u.createdAt.toISOString(),
      })),
    };
  }

  // ═══════════════════════════════════════════════════
  // GENERATE CODE  (COL-2026-0001)
  // ═══════════════════════════════════════════════════
  async generateCode() {
    const year = new Date().getFullYear();
    const prefix = `COL-${year}-`;

    const last = await this.prisma.school.findFirst({
      where: {
        institutionType: 'COLLEGE',
        code: { startsWith: prefix },
      },
      orderBy: { code: 'desc' },
    });

    let nextNum = 1;
    if (last) {
      const parts = last.code.split('-');
      nextNum = parseInt(parts[parts.length - 1], 10) + 1;
    }

    const code = `${prefix}${nextNum.toString().padStart(4, '0')}`;
    return { code };
  }

  // ═══════════════════════════════════════════════════
  // CREATE
  // ═══════════════════════════════════════════════════
  async create(actor: JwtUser, dto: CreateCollegeDto) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can create colleges');
    }

    const existingCode = await this.prisma.school.findUnique({
      where: { code: dto.code },
    });
    if (existingCode) {
      throw new ConflictException(
        `Institution code "${dto.code}" already exists`,
      );
    }

    const existingEmail = await this.prisma.user.findUnique({
      where: { email: dto.admin.email },
    });
    if (existingEmail) {
      throw new ConflictException(
        `Email "${dto.admin.email}" is already registered`,
      );
    }

    const hashedPassword = await bcrypt.hash(dto.admin.password, 10);

    const result = await this.prisma.$transaction(async (tx) => {
      const college = await tx.school.create({
        data: {
          institutionType: 'COLLEGE',
          name: dto.name,
          code: dto.code,
          type: dto.type,
          affiliatedUniversity: dto.affiliatedUniversity,
          accreditation: dto.accreditation,
          establishedYear: dto.establishedYear,
          logoUrl: dto.logoUrl,
          description: dto.description,
          website: dto.website,
          email: dto.email,
          phone: dto.phone,
          altPhone: dto.altPhone,
          addressLine1: dto.addressLine1,
          addressLine2: dto.addressLine2,
          city: dto.city,
          district: dto.district,
          state: dto.state,
          country: dto.country ?? 'India',
          pincode: dto.pincode,
          chairmanName: dto.chairmanName,
          principalName: dto.principalName,
          academicYear: dto.academicYear ?? '2026-2027',
          departments: dto.departments ?? [],
          courses: dto.courses ?? [],
          semesterSystem: dto.semesterSystem,
          ugPrograms: dto.ugPrograms ?? [],
          pgPrograms: dto.pgPrograms ?? [],
          phdPrograms: dto.phdPrograms ?? [],
          studentCapacity: dto.studentCapacity,
          staffCapacity: dto.staffCapacity,
          // school-only fields — leave empties
          classesOffered: [],
          sections: [],
          workingDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
          medium: 'English',
          // subscription
          subscriptionPlan: dto.subscriptionPlan ?? 'Basic',
          subscriptionStart: dto.subscriptionStart
            ? new Date(dto.subscriptionStart)
            : new Date(),
          subscriptionEnd: dto.subscriptionEnd
            ? new Date(dto.subscriptionEnd)
            : new Date(Date.now() + 365 * 24 * 60 * 60 * 1000),
          status: dto.status ?? 'PENDING',
        },
      });

      const admin = await tx.user.create({
        data: {
          email: dto.admin.email,
          password: hashedPassword,
          name: dto.admin.name,
          role: 'COLLEGE_ADMIN',
          schoolId: college.id,
        },
      });

      const modules = dto.modules ?? [];
      for (const mod of modules) {
        if (!VALID_COLLEGE_MODULES.includes(mod.moduleKey)) continue;
        await tx.schoolModule.create({
          data: {
            schoolId: college.id,
            moduleKey: mod.moduleKey,
            enabled: mod.enabled === 'true',
          },
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: 'college.created',
          targetType: 'College',
          targetId: college.id,
          metadata: {
            collegeName: college.name,
            collegeCode: college.code,
            adminId: admin.id,
            adminEmail: admin.email,
            modules: modules.map((m) => ({
              key: m.moduleKey,
              enabled: m.enabled === 'true',
            })),
          },
        },
      });

      return { college, admin };
    });

    return {
      id: result.college.id,
      name: result.college.name,
      code: result.college.code,
      status: result.college.status,
      admin: {
        id: result.admin.id,
        email: result.admin.email,
        name: result.admin.name,
      },
      message: 'College created successfully',
    };
  }

  // ═══════════════════════════════════════════════════
  // STATS
  // ═══════════════════════════════════════════════════
  async stats(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view stats');
    }

    const base = { institutionType: 'COLLEGE' as const };
    const now = new Date();

    const [total, active, pending, suspended, totalUsers, expired] =
      await Promise.all([
        this.prisma.school.count({ where: base }),
        this.prisma.school.count({ where: { ...base, status: 'ACTIVE' } }),
        this.prisma.school.count({ where: { ...base, status: 'PENDING' } }),
        this.prisma.school.count({ where: { ...base, status: 'SUSPENDED' } }),
        this.prisma.user.count({
          where: { school: { institutionType: 'COLLEGE' } },
        }),
        this.prisma.school.count({
          where: { ...base, subscriptionEnd: { lt: now } },
        }),
      ]);

    return { total, active, pending, suspended, totalUsers, expired };
  }

  // ═══════════════════════════════════════════════════
  // STATUS
  // ═══════════════════════════════════════════════════
  async updateStatus(actor: JwtUser, collegeId: string, status: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can update status');
    }
    if (!['PENDING', 'ACTIVE', 'SUSPENDED'].includes(status)) {
      throw new ConflictException('Invalid status');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
    });
    if (!college) throw new NotFoundException('College not found');

    const updated = await this.prisma.school.update({
      where: { id: collegeId },
      data: { status },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'college.status_changed',
        targetType: 'College',
        targetId: collegeId,
        metadata: { oldStatus: college.status, newStatus: status },
      },
    });

    return { id: updated.id, status: updated.status };
  }

  // ═══════════════════════════════════════════════════
  // BULK UPDATE MODULES
  // ═══════════════════════════════════════════════════
  async updateModules(
    actor: JwtUser,
    collegeId: string,
    modules: { moduleKey: string; enabled: boolean }[],
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can update modules');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
    });
    if (!college) throw new NotFoundException('College not found');

    await this.prisma.$transaction(async (tx) => {
      await tx.schoolModule.deleteMany({ where: { schoolId: collegeId } });

      for (const m of modules) {
        if (!VALID_COLLEGE_MODULES.includes(m.moduleKey)) continue;
        await tx.schoolModule.create({
          data: {
            schoolId: collegeId,
            moduleKey: m.moduleKey,
            enabled: m.enabled,
          },
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: 'college.modules_updated',
          targetType: 'College',
          targetId: collegeId,
          metadata: {
            modules: modules.map((m) => ({
              key: m.moduleKey,
              enabled: m.enabled,
            })),
          },
        },
      });
    });

    return { success: true };
  }

  // ═══════════════════════════════════════════════════
  // ADMINS
  // ═══════════════════════════════════════════════════
  async adminUsers(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view admins');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
      select: { id: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const users = await this.prisma.user.findMany({
      where: { schoolId: collegeId },
      select: {
        id: true,
        name: true,
        email: true,
        role: true,
        avatarUrl: true,
        createdAt: true,
      },
      orderBy: { createdAt: 'asc' },
    });

    return users.map((u) => ({
      ...u,
      createdAt: u.createdAt.toISOString(),
    }));
  }

  // ═══════════════════════════════════════════════════
  // CREATE ADDITIONAL ADMIN
  // ═══════════════════════════════════════════════════
  async createAdmin(
    actor: JwtUser,
    collegeId: string,
    body: { name: string; email: string; password: string; role?: string },
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can create admins');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
    });
    if (!college) throw new NotFoundException('College not found');

    const existing = await this.prisma.user.findUnique({
      where: { email: body.email },
    });
    if (existing) {
      throw new ConflictException(
        `Email "${body.email}" is already registered`,
      );
    }

    const allowedRoles = ['COLLEGE_ADMIN', 'COLLEGE_FACULTY', 'COLLEGE_STUDENT'];
    const role = allowedRoles.includes(body.role ?? '')
      ? body.role!
      : 'COLLEGE_ADMIN';

    const hashed = await bcrypt.hash(body.password, 10);
    const user = await this.prisma.user.create({
      data: {
        email: body.email,
        password: hashed,
        name: body.name,
        role: role as any,
        schoolId: collegeId,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'college.admin_created',
        targetType: 'College',
        targetId: collegeId,
        metadata: {
          adminId: user.id,
          adminEmail: user.email,
          role: user.role,
        },
      },
    });

    return {
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
    };
  }

  // ═══════════════════════════════════════════════════

  async resetAdminPassword(
    actor: JwtUser,
    collegeId: string,
    body: { adminId: string; newPassword: string },
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can reset admin passwords');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
      select: { id: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const admin = await this.prisma.user.findFirst({
      where: {
        id: body.adminId,
        schoolId: collegeId,
        role: { in: ['COLLEGE_ADMIN', 'COLLEGE_FACULTY', 'COLLEGE_STUDENT'] },
      },
      select: { id: true, name: true, email: true },
    });
    if (!admin) throw new NotFoundException('Admin not found in this college');

    const hashed = await bcrypt.hash(body.newPassword, 10);
    await this.prisma.user.update({
      where: { id: admin.id },
      data: { password: hashed, refreshToken: null },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'college.admin_password_reset',
        targetType: 'College',
        targetId: collegeId,
        metadata: {
          adminId: admin.id,
          adminEmail: admin.email,
          adminName: admin.name,
        },
      },
    });

    return { success: true, message: 'Admin password reset successfully' };
  }
  // MODULE CATALOG
  // ═══════════════════════════════════════════════════
  async getModuleCatalog() {
    await this.ensureSocialModuleCatalog();
    return this.prisma.module.findMany({
      where: { OR: [{ category: 'College' }, { key: { in: ['feed', 'careers'] } }] },
      orderBy: [{ category: 'asc' }, { displayOrder: 'asc' }],
    });
  }

  // ═══════════════════════════════════════════════════
  // COLLEGE MODULES (with catalog + current state)
  // ═══════════════════════════════════════════════════
  async getCollegeModules(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view modules');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
      select: {
        id: true,
        name: true,
        code: true,
        subscriptionPlan: true,
      },
    });
    if (!college) throw new NotFoundException('College not found');

    await this.ensureSocialModuleCatalog();
    const catalog = await this.prisma.module.findMany({
      where: { OR: [{ category: 'College' }, { key: { in: ['feed', 'careers'] } }] },
      orderBy: [{ category: 'asc' }, { displayOrder: 'asc' }],
    });
    const collegeModules = await this.prisma.schoolModule.findMany({
      where: { schoolId: collegeId },
    });

    const moduleMap = new Map(collegeModules.map((m) => [m.moduleKey, m]));

    const byCategory: Record<string, any[]> = {};
    for (const mod of catalog) {
      const sm = moduleMap.get(mod.key);
      const item = {
        moduleKey: mod.key,
        name: mod.name,
        description: mod.description,
        category: mod.category,
        icon: mod.icon,
        defaultPrice: mod.defaultPrice,
        isCore: mod.isCore,
        enabled: sm?.enabled ?? ['feed', 'careers'].includes(mod.key),
        activatedAt: sm?.activatedAt?.toISOString() ?? null,
        expiresAt: sm?.expiresAt?.toISOString() ?? null,
        price: sm?.price ?? null,
        remarks: sm?.remarks ?? null,
        hasRecord: !!sm,
      };
      if (!byCategory[mod.category]) byCategory[mod.category] = [];
      byCategory[mod.category].push(item);
    }

    return {
      college,
      categories: byCategory,
      totalModules: catalog.length,
      enabledCount: catalog.filter((mod) =>
        moduleMap.get(mod.key)?.enabled ?? ['feed', 'careers'].includes(mod.key),
      ).length,
    };
  }

  // ═══════════════════════════════════════════════════
  // TOGGLE MODULE (the "existing customer upgrade" flow)
  // ═══════════════════════════════════════════════════
  async toggleModule(
    actor: JwtUser,
    collegeId: string,
    moduleKey: string,
    enabled: boolean,
    options?: {
      activatedAt?: string;
      expiresAt?: string;
      amountPaid?: number;
      paymentStatus?: string;
      remarks?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can toggle modules');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
    });
    if (!college) throw new NotFoundException('College not found');

    const module = await this.prisma.module.findUnique({
      where: { key: moduleKey },
    });
    if (!module) throw new NotFoundException('Module not found');
    if (module.isCore && !enabled) {
      throw new ConflictException('Core modules cannot be disabled');
    }

    const existing = await this.prisma.schoolModule.findUnique({
      where: { schoolId_moduleKey: { schoolId: collegeId, moduleKey } },
    });

    const previousStatus = existing?.enabled ?? false;

    const result = await this.prisma.$transaction(async (tx) => {
      const updated = await tx.schoolModule.upsert({
        where: { schoolId_moduleKey: { schoolId: collegeId, moduleKey } },
        create: {
          schoolId: collegeId,
          moduleKey,
          enabled,
          activatedAt: enabled
            ? options?.activatedAt
              ? new Date(options.activatedAt)
              : new Date()
            : null,
          expiresAt: options?.expiresAt ? new Date(options.expiresAt) : null,
          price: options?.amountPaid ?? null,
          remarks: options?.remarks ?? null,
          updatedBy: actor.id,
        },
        update: {
          enabled,
          activatedAt: enabled
            ? existing?.activatedAt ??
              (options?.activatedAt
                ? new Date(options.activatedAt)
                : new Date())
            : existing?.activatedAt,
          expiresAt: options?.expiresAt
            ? new Date(options.expiresAt)
            : existing?.expiresAt,
          price: options?.amountPaid ?? existing?.price,
          remarks: options?.remarks ?? existing?.remarks,
          updatedBy: actor.id,
        },
      });

      await tx.moduleActivationLog.create({
        data: {
          schoolId: collegeId,
          moduleKey,
          previousStatus,
          newStatus: enabled,
          activationDate: new Date(),
          expiryDate: options?.expiresAt ? new Date(options.expiresAt) : null,
          amountPaid: options?.amountPaid ?? null,
          paymentStatus: options?.paymentStatus ?? 'FREE',
          remarks: options?.remarks ?? null,
          updatedBy: actor.id,
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: enabled ? 'college.module_enabled' : 'college.module_disabled',
          targetType: 'College',
          targetId: collegeId,
          metadata: {
            moduleKey,
            moduleName: module.name,
            previousStatus,
            newStatus: enabled,
            amountPaid: options?.amountPaid,
          },
        },
      });

      return updated;
    });

    return {
      moduleKey,
      enabled: result.enabled,
      activatedAt: result.activatedAt?.toISOString() ?? null,
      expiresAt: result.expiresAt?.toISOString() ?? null,
      message: enabled ? 'Module enabled' : 'Module disabled',
    };
  }

  // ═══════════════════════════════════════════════════
  // MODULE HISTORY
  // ═══════════════════════════════════════════════════
  async getModuleHistory(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view history');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
      select: { id: true, name: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const logs = await this.prisma.moduleActivationLog.findMany({
      where: { schoolId: collegeId },
      orderBy: { activationDate: 'desc' },
      take: 200,
    });

    const moduleKeys = [...new Set(logs.map((l) => l.moduleKey))];
    const modules = await this.prisma.module.findMany({
      where: { key: { in: moduleKeys } },
      select: { key: true, name: true },
    });
    const moduleNameMap = new Map(modules.map((m) => [m.key, m.name]));

    return {
      college,
      logs: logs.map((l) => ({
        id: l.id,
        moduleKey: l.moduleKey,
        moduleName: moduleNameMap.get(l.moduleKey) ?? l.moduleKey,
        previousStatus: l.previousStatus,
        newStatus: l.newStatus,
        activationDate: l.activationDate.toISOString(),
        expiryDate: l.expiryDate?.toISOString() ?? null,
        amountPaid: l.amountPaid,
        paymentStatus: l.paymentStatus,
        remarks: l.remarks,
        updatedBy: l.updatedBy,
      })),
    };
  }

  // ═══════════════════════════════════════════════════
  // PAYMENTS
  // ═══════════════════════════════════════════════════
  async payments(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view payments');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
      select: { id: true, name: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const payments = await this.prisma.payment.findMany({
      where: { schoolId: collegeId },
      orderBy: { createdAt: 'desc' },
    });

    return {
      college,
      payments: payments.map((p) => ({
        ...p,
        paidAt: p.paidAt?.toISOString() ?? null,
        createdAt: p.createdAt.toISOString(),
      })),
    };
  }

  // ═══════════════════════════════════════════════════
  // ACTIVITY LOG
  // ═══════════════════════════════════════════════════
  async activity(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view activity');
    }

    const college = await this.prisma.school.findFirst({
      where: { id: collegeId, institutionType: 'COLLEGE' },
      select: { id: true, name: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const logs = await this.prisma.auditLog.findMany({
      where: { targetType: 'College', targetId: collegeId },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });

    return {
      college,
      logs: logs.map((l) => ({
        ...l,
        createdAt: l.createdAt.toISOString(),
      })),
    };
  }

  // ═══════════════════════════════════════════════════
  // ANALYTICS
  // ═══════════════════════════════════════════════════
  async analyticsOverview(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const base = { institutionType: 'COLLEGE' as const };
    const [
      totalColleges,
      activeColleges,
      pendingColleges,
      suspendedColleges,
      totalUsers,
    ] = await Promise.all([
      this.prisma.school.count({ where: base }),
      this.prisma.school.count({ where: { ...base, status: 'ACTIVE' } }),
      this.prisma.school.count({ where: { ...base, status: 'PENDING' } }),
      this.prisma.school.count({ where: { ...base, status: 'SUSPENDED' } }),
      this.prisma.user.count({
        where: { school: { institutionType: 'COLLEGE' } },
      }),
    ]);

    const revenueAgg = await this.prisma.payment.aggregate({
      where: { status: 'PAID', school: { institutionType: 'COLLEGE' } },
      _sum: { amount: true },
      _count: true,
    });

    return {
      totalColleges,
      activeColleges,
      pendingColleges,
      suspendedColleges,
      totalUsers,
      totalRevenue: Math.round((revenueAgg._sum.amount ?? 0) / 100),
      paidTransactions: revenueAgg._count,
    };
  }

  async topColleges(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const colleges = await this.prisma.school.findMany({
      where: { institutionType: 'COLLEGE' },
      include: {
        _count: { select: { users: true } },
        modules: true,
      },
    });

    return colleges
      .map((c) => ({
        id: c.id,
        name: c.name,
        code: c.code,
        city: c.city,
        state: c.state,
        status: c.status,
        subscriptionPlan: c.subscriptionPlan,
        userCount: c._count.users,
        modulesEnabled: c.modules.filter((m) => m.enabled).length,
        createdAt: c.createdAt.toISOString(),
      }))
      .sort((a, b) => b.userCount - a.userCount)
      .slice(0, 10);
  }

  async recentRegistrations(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const colleges = await this.prisma.school.findMany({
      where: { institutionType: 'COLLEGE' },
      orderBy: { createdAt: 'desc' },
      take: 5,
      select: {
        id: true,
        name: true,
        code: true,
        city: true,
        status: true,
        subscriptionPlan: true,
        createdAt: true,
      },
    });

    return colleges.map((c) => ({
      ...c,
      createdAt: c.createdAt.toISOString(),
    }));
  }

  // ═══════════════════════════════════════════════════
  // CODE / EMAIL AVAILABILITY
  // ═══════════════════════════════════════════════════
  async checkCode(code: string) {
    const exists = await this.prisma.school.findUnique({ where: { code } });
    return { available: !exists };
  }

  async checkAdminEmail(email: string) {
    const exists = await this.prisma.user.findUnique({ where: { email } });
    return { available: !exists };
  }
}
