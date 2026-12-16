import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { CreateSchoolDto } from './dto/create-school.dto';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { DEFAULT_SCHOOL_THEME } from './theme.constants';
import * as bcrypt from 'bcrypt';

const LEGACY_MODULE_KEYS = [
  'diary', 'lms', 'library', 'camera', 'feed_ads', 'payroll',
  'games', 'feed', 'careers',
];

const DEFAULT_SCHOOL_MODULE_CATALOG = [
  ['attendance', 'Attendance', 'Track and manage student attendance.', 'Academic Management', 'fact_check'],
  ['homework', 'Homework', 'Manage daily homework and submissions.', 'Academic Management', 'menu_book'],
  ['timetable', 'Timetable', 'View and manage class schedules.', 'Academic Management', 'calendar_month'],
  ['exam_timetable', 'Exam Timetable', 'Organise examination schedules.', 'Academic Management', 'event_note'],
  ['lesson_plan', 'Lesson Plan', 'Plan lessons and classroom activities.', 'Academic Management', 'edit_note'],
  ['question_bank', 'Question Bank', 'Access questions and learning resources.', 'Academic Management', 'library_books'],
  ['virtual_classroom', 'Virtual Classroom', 'Conduct online learning sessions.', 'Academic Management', 'video_call'],
  ['exam_results', 'Exam Results', 'View and manage examination results.', 'Student Progress & Opportunities', 'description'],
  ['report_card', 'Report Card', 'Maintain student academic report cards.', 'Student Progress & Opportunities', 'assessment'],
  ['discipline', 'Discipline', 'Manage student behaviour and discipline records.', 'Student Progress & Opportunities', 'shield'],
  ['scholarship', 'Scholarship', 'Manage scholarship details and eligibility.', 'Student Progress & Opportunities', 'school'],
  ['credits', 'Credits', 'Award points for student achievements.', 'Student Progress & Opportunities', 'military_tech'],
  ['campus_interview', 'Campus Interview', 'Manage campus interview activities.', 'Student Progress & Opportunities', 'work'],
  ['transport', 'Transport', 'Manage transport routes and vehicle details.', 'Campus Life & Facilities', 'directions_bus'],
  ['gps_tracking', 'GPS Tracking', 'Track, monitor routes, and view arrival times.', 'Campus Life & Facilities', 'location_on'],
  ['events', 'Upcoming Events', 'Share campus events and important activities.', 'Campus Life & Facilities', 'celebration'],
  ['hostel', 'Hostel', 'Manage hostel facilities and student records.', 'Campus Life & Facilities', 'hotel'],
  ['lost_found', 'Lost & Found', 'Record and track lost and found belongings.', 'Campus Life & Facilities', 'search'],
  ['gallery', 'Gallery', 'Share memorable campus moments.', 'Campus Life & Facilities', 'photo_library'],
  ['school_store', 'School Store', 'Order uniforms, stationery, and supplies.', 'Campus Life & Facilities', 'store'],
  ['task_management', 'Task Management', 'Assign and monitor institutional tasks.', 'Administration & Operations', 'checklist'],
  ['leave_management', 'Leave Management', 'Manage student and employee leave requests.', 'Administration & Operations', 'event_busy'],
  ['employee_manager', 'Employee Manager', 'Manage employee information and records.', 'Administration & Operations', 'groups'],
  ['postal_records', 'Postal Records', 'Maintain incoming and outgoing postal records.', 'Administration & Operations', 'mail'],
  ['form_builder', 'Form Builder', 'Create and manage digital forms.', 'Administration & Operations', 'post_add'],
  ['visitor_pass', 'Visitor Pass', 'Manage visitor entries and access passes.', 'Administration & Operations', 'confirmation_number'],
  ['admission_crm', 'Admission', 'Manage student admission processes.', 'Admissions, Finance & Communication', 'school'],
  ['fees', 'Fees', 'Manage fee structures and payments.', 'Admissions, Finance & Communication', 'account_balance_wallet'],
  ['online_payment', 'Online Payment', 'Make secure online fee payments.', 'Admissions, Finance & Communication', 'credit_card'],
  ['feedback', 'Feedback', 'Collect and manage feedback.', 'Admissions, Finance & Communication', 'chat_bubble_outline'],
  ['chat', 'Messenger', 'Communication between parents and teachers.', 'Admissions, Finance & Communication', 'forum'],
].map(([key, name, description, category, icon], index) => ({
  key,
  name,
  description,
  price: 0,
  defaultPrice: 0,
  category,
  icon,
  isCore: false,
  displayOrder: (index + 1) * 10,
}));

const SCHOOL_MANAGED_MODULE_KEYS = DEFAULT_SCHOOL_MODULE_CATALOG.map(
  (module) => module.key,
);
const VALID_MODULES = new Set([...SCHOOL_MANAGED_MODULE_KEYS, ...LEGACY_MODULE_KEYS]);

export const PLAN_PRICES: Record<string, number> = {
  Basic: 9999,
  Standard: 24999,
  Premium: 49999,
  Custom: 0,
};

@Injectable()
export class SchoolsService {
  constructor(private prisma: PrismaService) {}

  async list() {
    const schools = await this.prisma.school.findMany({
      orderBy: { createdAt: 'desc' },
      include: {
        _count: { select: { users: true } },
        modules: true,
      },
    });

    return schools.map((s) => ({
      id: s.id,
      name: s.name,
      code: s.code,
      type: s.type,
      city: s.city,
      state: s.state,
      logoUrl: s.logoUrl,
      status: s.status,
      subscriptionPlan: s.subscriptionPlan,
      subscriptionEnd: s.subscriptionEnd?.toISOString() ?? null,
      studentCount: s._count.users,
      modulesEnabled: s.modules.filter((m) => m.enabled).length,
      createdAt: s.createdAt.toISOString(),
    }));
  }

  async getById(id: string) {
    const s = await this.prisma.school.findUnique({
      where: { id },
      include: {
        modules: true,
        theme: true,
        users: {
          where: { role: { in: ['ADMIN', 'COLLEGE_ADMIN'] } },
          select: {
            id: true, name: true, email: true, phone: true,
            role: true, avatarUrl: true, createdAt: true, refreshToken: true,
          },
          orderBy: { createdAt: 'asc' },
        },
        _count: { select: { users: true, posts: true, events: true, jobs: true } },
      },
    });
    if (!s) throw new NotFoundException('School not found');

    const primaryAdmin = s.users[0];

    return {
      ...s,
      subscriptionEnd: s.subscriptionEnd?.toISOString() ?? null,
      subscriptionStart: s.subscriptionStart?.toISOString() ?? null,
      sessionStartDate: s.sessionStartDate?.toISOString() ?? null,
      sessionEndDate: s.sessionEndDate?.toISOString() ?? null,
      createdAt: s.createdAt.toISOString(),
      modules: s.modules.map((m) => ({
        moduleKey: m.moduleKey,
        enabled: m.enabled,
        activatedAt: m.activatedAt?.toISOString() ?? null,
        expiresAt: m.expiresAt?.toISOString() ?? null,
        price: m.price,
      })),
      theme: s.theme,
      admin: primaryAdmin ? {
        id: primaryAdmin.id,
        name: primaryAdmin.name,
        email: primaryAdmin.email,
        phone: primaryAdmin.phone,
        role: primaryAdmin.role,
        createdAt: primaryAdmin.createdAt.toISOString(),
        accountStatus: primaryAdmin.refreshToken ? 'ACTIVE' : 'INACTIVE',
        lastLogin: null,
      } : null,
      allAdmins: s.users.map((u) => ({
        id: u.id,
        name: u.name,
        email: u.email,
        role: u.role,
        createdAt: u.createdAt.toISOString(),
      })),
    };
  }

  async generateCode() {
    const year = new Date().getFullYear();
    const prefix = `SCH-${year}-`;

    const last = await this.prisma.school.findFirst({
      where: { code: { startsWith: prefix } },
      orderBy: { code: 'desc' },
    });

    let nextNum = 1;
    if (last) {
      const parts = last.code.split('-');
      const lastNum = parseInt(parts[parts.length - 1], 10);
      if (!isNaN(lastNum)) nextNum = lastNum + 1;
    }

    const code = `${prefix}${nextNum.toString().padStart(4, '0')}`;
    return { code };
  }

  async saveDraft(actor: JwtUser, dto: Partial<CreateSchoolDto>) {
    if (actor.role !== 'SUPER_ADMIN') throw new ForbiddenException('Only super admins can save institution drafts');

    const name = dto.name?.trim() ?? '';
    const code = dto.code?.trim().toUpperCase() ?? '';
    const type = dto.type?.trim() ?? '';
    if (name.length < 2) throw new BadRequestException('Institution name must be at least 2 characters');
    if (!code || !type) throw new BadRequestException('Institution code and type are required');
    if (!/^[A-Z0-9][A-Z0-9-]{2,31}$/.test(code)) throw new BadRequestException('Institution code must be 3-32 letters, numbers, or hyphens');
    const existingCode = await this.prisma.school.findUnique({ where: { code } });
    if (existingCode) throw new ConflictException(`Institution code "${code}" already exists`);

    const school = await this.prisma.school.create({
      data: {
        name, code, type, status: 'DRAFT', board: dto.board,
        establishedYear: dto.establishedYear, logoUrl: dto.logoUrl,
        bannerUrl: dto.bannerUrl, description: dto.description, website: dto.website,
        email: dto.email, phone: dto.phone, altPhone: dto.altPhone,
        addressLine1: dto.addressLine1, addressLine2: dto.addressLine2,
        city: dto.city, district: dto.district, state: dto.state,
        country: dto.country ?? 'India', pincode: dto.pincode,
        academicYear: dto.academicYear ?? '2026-2027',
        classesOffered: dto.classesOffered ?? [], sections: dto.sections ?? [],
        medium: dto.medium ?? 'English', studentCapacity: dto.studentCapacity,
        staffCapacity: dto.staffCapacity, workingDays: dto.workingDays ?? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        sessionStartDate: dto.sessionStartDate ? new Date(dto.sessionStartDate) : null,
        sessionEndDate: dto.sessionEndDate ? new Date(dto.sessionEndDate) : null,
        subscriptionPlan: dto.subscriptionPlan ?? 'Basic',
        subscriptionStart: dto.subscriptionStart ? new Date(dto.subscriptionStart) : null,
        subscriptionEnd: dto.subscriptionEnd ? new Date(dto.subscriptionEnd) : null,
      },
    });
    await this.prisma.auditLog.create({
      data: { actorId: actor.id, action: 'school.draft_saved', targetType: 'School', targetId: school.id,
        metadata: { schoolName: school.name, schoolCode: school.code } },
    });
    return { id: school.id, name: school.name, code: school.code, status: school.status, message: 'Institution draft saved' };
  }

  async create(actor: JwtUser, dto: CreateSchoolDto) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can create schools');
    }

    const existingCode = await this.prisma.school.findUnique({
      where: { code: dto.code },
    });
    if (existingCode) {
      throw new ConflictException(`Institution code "${dto.code}" already exists`);
    }

    const normalizedAdminEmail = dto.admin.email.trim().toLowerCase();
    const existingEmail = await this.prisma.user.findUnique({
      where: { email: normalizedAdminEmail },
    });
    if (existingEmail) {
      throw new ConflictException(`Email "${dto.admin.email}" is already registered`);
    }

    const hashedPassword = await bcrypt.hash(dto.admin.password, 10);

    const result = await this.prisma.$transaction(async (tx) => {
      const school = await tx.school.create({
        data: {
          name: dto.name,
          code: dto.code,
          type: dto.type,
          board: dto.board,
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
          bannerUrl: (dto as any).bannerUrl, 
          district: dto.district,
          state: dto.state,
          country: dto.country ?? 'India',
          pincode: dto.pincode,
          academicYear: dto.academicYear ?? '2026-2027',
          classesOffered: dto.classesOffered ?? [],
          sections: dto.sections ?? [],
          medium: dto.medium ?? 'English',
          studentCapacity: dto.studentCapacity,
          staffCapacity: dto.staffCapacity,
          workingDays: dto.workingDays ?? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
          sessionStartDate: dto.sessionStartDate ? new Date(dto.sessionStartDate) : null,
          sessionEndDate: dto.sessionEndDate ? new Date(dto.sessionEndDate) : null,
          subscriptionPlan: dto.subscriptionPlan ?? 'Basic',
          subscriptionStart: dto.subscriptionStart ? new Date(dto.subscriptionStart) : new Date(),
          subscriptionEnd: dto.subscriptionEnd
            ? new Date(dto.subscriptionEnd)
            : new Date(Date.now() + 365 * 24 * 60 * 60 * 1000),
          status: dto.status ?? 'PENDING',
        },
      });

      const selectedPlan = await tx.subscriptionPlan.findFirst({
        where: {
          name: { equals: dto.subscriptionPlan ?? 'Basic', mode: 'insensitive' },
        },
        include: { modules: true },
      });
      if (!selectedPlan) {
        throw new BadRequestException('Select an available subscription plan');
      }
      if (!selectedPlan.active) {
        throw new BadRequestException('The selected subscription plan is inactive');
      }
      if (selectedPlan) {
        const startsAt = dto.subscriptionStart
          ? new Date(dto.subscriptionStart)
          : new Date();
        const rawExpiry = dto.subscriptionEnd
          ? new Date(dto.subscriptionEnd)
          : new Date(Date.now() + 365 * 24 * 60 * 60 * 1000);
        const expiresAt = new Date(Date.UTC(
          rawExpiry.getUTCFullYear(), rawExpiry.getUTCMonth(), rawExpiry.getUTCDate(),
          23, 59, 59, 999,
        ));
        await tx.institutionSubscription.create({
          data: { schoolId: school.id, planId: selectedPlan.id, startsAt, expiresAt },
        });
        await tx.school.update({
          where: { id: school.id },
          data: {
            subscriptionPlan: selectedPlan.name,
            subscriptionStart: startsAt,
            subscriptionEnd: expiresAt,
          },
        });
        const included = new Set(selectedPlan.modules.map((module) => module.moduleKey));
        const requestedModules = new Map(
          (dto.modules ?? []).map((module) => [module.moduleKey, module.enabled === 'true']),
        );
        await tx.schoolModule.createMany({
          data: SCHOOL_MANAGED_MODULE_KEYS.map((moduleKey) => ({
            schoolId: school.id,
            moduleKey,
            enabled: included.has(moduleKey) && (requestedModules.get(moduleKey) ?? true),
          })),
        });
      }

      const admin = await tx.user.create({
        data: {
          email: normalizedAdminEmail,
          password: hashedPassword,
          name: dto.admin.name,
          role: 'ADMIN',
          schoolId: school.id,
          phone: (dto.admin as any).phone ?? null,
          avatarUrl: (dto.admin as any).avatarUrl ?? null,
        },
      });

      const themeData = (dto as any).theme ?? (dto.admin as any).theme ?? {};
      await tx.theme.create({
        data: {
          schoolId: school.id,
          themeName: themeData.themeName ?? DEFAULT_SCHOOL_THEME.themeName,
          primaryColor: themeData.primaryColor ?? DEFAULT_SCHOOL_THEME.primaryColor,
          secondaryColor: themeData.secondaryColor ?? DEFAULT_SCHOOL_THEME.secondaryColor,
          accentColor: themeData.accentColor ?? DEFAULT_SCHOOL_THEME.accentColor,
          sidebarColor: themeData.sidebarColor ?? DEFAULT_SCHOOL_THEME.sidebarColor,
          backgroundColor: themeData.backgroundColor ?? DEFAULT_SCHOOL_THEME.backgroundColor,
          surfaceColor: themeData.surfaceColor ?? DEFAULT_SCHOOL_THEME.surfaceColor,
          textColor: themeData.textColor ?? DEFAULT_SCHOOL_THEME.textColor,
          themeMode: themeData.themeMode ?? DEFAULT_SCHOOL_THEME.themeMode,
          updatedBy: Object.keys(themeData).length > 0 ? actor.id : null,
        },
      });

      const modules = dto.modules ?? [];
      if (!selectedPlan) {
        for (const mod of modules) {
          if (!VALID_MODULES.has(mod.moduleKey)) continue;
          await tx.schoolModule.create({
            data: {
              schoolId: school.id,
              moduleKey: mod.moduleKey,
              enabled: mod.enabled === 'true',
            },
          });
        }
      }

      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: 'school.created',
          targetType: 'School',
          targetId: school.id,
          metadata: {
            schoolName: school.name,
            schoolCode: school.code,
            adminId: admin.id,
            adminEmail: admin.email,
            modules: modules.map((m) => ({ key: m.moduleKey, enabled: m.enabled === 'true' })),
          },
        },
      });

      return { school, admin };
    });

    return {
      id: result.school.id,
      name: result.school.name,
      code: result.school.code,
      status: result.school.status,
      admin: {
        id: result.admin.id,
        email: result.admin.email,
        name: result.admin.name,
      },
      message: 'Institution created successfully',
    };
  }

  async stats(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view stats');
    }

    const [total, active, pending, suspended, totalUsers] = await Promise.all([
      this.prisma.school.count(),
      this.prisma.school.count({ where: { status: 'ACTIVE' } }),
      this.prisma.school.count({ where: { status: 'PENDING' } }),
      this.prisma.school.count({ where: { status: 'SUSPENDED' } }),
      this.prisma.user.count(),
    ]);

    return { total, active, pending, suspended, totalUsers };
  }

    // ─── Per-School Analytics (School Admin) ───

  async schoolFeeCollection(schoolId: string) {
    const months = 6;
    const since = new Date();
    since.setMonth(since.getMonth() - months + 1);
    since.setDate(1);
    since.setHours(0, 0, 0, 0);

    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        status: 'PAID',
        paidAt: { gte: since, not: null },
      },
      select: { paidAt: true, amount: true },
    });

    const buckets: Record<string, number> = {};
    for (let i = 0; i < months; i++) {
      const d = new Date(since);
      d.setMonth(since.getMonth() + i);
      buckets[
        `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`
      ] = 0;
    }
    for (const f of fees) {
      const d = f.paidAt!;
      const k = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      if (k in buckets) buckets[k] += f.amount;
    }
    return Object.entries(buckets).map(([month, total]) => ({ month, total }));
  }

  async schoolAttendanceTrend(schoolId: string) {
    const days = 30;
    const since = new Date();
    since.setDate(since.getDate() - days + 1);
    since.setHours(0, 0, 0, 0);

    const rows = await this.prisma.attendance.groupBy({
      by: ['date', 'status'],
      where: { schoolId, date: { gte: since } },
      _count: { _all: true },
    });

    const map: Record<string, { present: number; total: number }> = {};
    for (const r of rows) {
      const k = r.date.toISOString().slice(0, 10);
      map[k] ??= { present: 0, total: 0 };
      map[k].total += r._count._all;
      if (r.status === 'PRESENT') map[k].present += r._count._all;
    }
    return Object.entries(map)
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([date, v]) => ({
        date,
        percent: v.total > 0 ? Math.round((v.present / v.total) * 100) : 0,
      }));
  }

  async simpleList() {
    return this.prisma.school.findMany({
      select: { id: true, name: true, code: true },
      orderBy: { name: 'asc' },
    });
  }

  async schoolFeeStatus(schoolId: string) {
    const grouped = await this.prisma.fee.groupBy({
      by: ['status'],
      where: { schoolId },
      _count: { _all: true },
      _sum: { amount: true },
    });
    return grouped.map((g) => ({
      status: g.status,
      count: g._count._all,
      total: g._sum.amount ?? 0,
    }));
  }

  async updateStatus(actor: JwtUser, schoolId: string, status: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can update status');
    }
    if (!['PENDING', 'ACTIVE', 'SUSPENDED'].includes(status)) {
      throw new ConflictException('Invalid status');
    }

    const school = await this.prisma.school.findUnique({ where: { id: schoolId } });
    if (!school) throw new NotFoundException('School not found');

    const updated = await this.prisma.school.update({
      where: { id: schoolId },
      data: { status },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'school.status_changed',
        targetType: 'School',
        targetId: schoolId,
        metadata: { oldStatus: school.status, newStatus: status },
      },
    });

    return { id: updated.id, status: updated.status };
  }

  async updateBasicInfo(
    actor: JwtUser,
    schoolId: string,
    body: {
      name?: string;
      code?: string;
      type?: string;
      board?: string | null;
      establishedYear?: number | null;
      description?: string | null;
      website?: string | null;
      logoUrl?: string | null;
      bannerUrl?: string | null;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only super admins can edit institution details');
    }

    const existing = await this.prisma.school.findUnique({
      where: { id: schoolId },
      select: { id: true, name: true, code: true, type: true, board: true, establishedYear: true },
    });
    if (!existing) throw new NotFoundException('School not found');

    const data: Record<string, unknown> = {};
    if (body.name !== undefined) {
      const name = body.name.trim();
      if (name.length < 2 || name.length > 150) {
        throw new BadRequestException('Institution name must be 2–150 characters');
      }
      data.name = name;
    }
    if (body.code !== undefined) {
      const code = body.code.trim().toUpperCase();
      if (!/^[A-Z0-9][A-Z0-9-]{2,31}$/.test(code)) throw new BadRequestException('Institution code must be 3–32 letters, numbers, or hyphens');
      const duplicate = await this.prisma.school.findFirst({ where: { code, id: { not: schoolId } } });
      if (duplicate) throw new ConflictException(`Institution code "${code}" already exists`);
      data.code = code;
    }
    if (body.type !== undefined) {
      const type = body.type.trim();
      if (!type) throw new BadRequestException('Institution type is required');
      data.type = type;
    }
    if (body.board !== undefined) data.board = body.board?.trim() || null;
    if (body.establishedYear !== undefined) {
      const year = body.establishedYear;
      if (year !== null && (!Number.isInteger(year) || year < 1800 || year > new Date().getFullYear())) {
        throw new BadRequestException('Enter a valid established year');
      }
      data.establishedYear = year;
    }
    for (const key of ['description', 'website', 'logoUrl', 'bannerUrl'] as const) {
      if (body[key] !== undefined) data[key] = body[key]?.trim() || null;
    }

    if (Object.keys(data).length === 0) {
      throw new BadRequestException('No institution details were provided');
    }

    await this.prisma.school.update({ where: { id: schoolId }, data: data as any });
    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'school.basic_info_updated',
        targetType: 'School',
        targetId: schoolId,
        metadata: { fields: Object.keys(data), previousName: existing.name },
      },
    });

    return this.getById(schoolId);
  }

  async updateModules(
    actor: JwtUser,
    schoolId: string,
    modules: { moduleKey: string; enabled: boolean }[],
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can update modules');
    }

    const school = await this.prisma.school.findUnique({ where: { id: schoolId } });
    if (!school) throw new NotFoundException('School not found');

    const plan = school.institutionType === 'SCHOOL'
      ? await this.prisma.institutionSubscription.findUnique({
          where: { schoolId },
          include: { plan: { include: { modules: { select: { moduleKey: true } } } } },
        })
      : null;
    const planModules = plan
      ? new Set(plan.plan.modules.map((module) => module.moduleKey))
      : null;

    await this.prisma.$transaction(async (tx) => {
      for (const m of modules) {
        if (!VALID_MODULES.has(m.moduleKey)) continue;
        const enabled = m.enabled &&
          (!planModules || !SCHOOL_MANAGED_MODULE_KEYS.includes(m.moduleKey) || planModules.has(m.moduleKey));
        await tx.schoolModule.upsert({
          where: { schoolId_moduleKey: { schoolId, moduleKey: m.moduleKey } },
          create: { schoolId, moduleKey: m.moduleKey, enabled },
          update: { enabled, updatedBy: actor.id },
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: actor.id,
          action: 'school.modules_updated',
          targetType: 'School',
          targetId: schoolId,
          metadata: {
            modules: modules.map((m) => ({ key: m.moduleKey, enabled: m.enabled })),
          },
        },
      });
    });

    return { success: true };
  }

  async adminUsers(actor: JwtUser, schoolId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view admins');
    }

    const users = await this.prisma.user.findMany({
      where: { schoolId },
      select: { id: true, name: true, email: true, role: true, avatarUrl: true, createdAt: true },
      orderBy: { createdAt: 'asc' },
    });

    return users.map((u) => ({ ...u, createdAt: u.createdAt.toISOString() }));
  }

  async analyticsOverview(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const [totalSchools, activeSchools, pendingSchools, suspendedSchools, totalUsers] =
      await Promise.all([
        this.prisma.school.count(),
        this.prisma.school.count({ where: { status: 'ACTIVE' } }),
        this.prisma.school.count({ where: { status: 'PENDING' } }),
        this.prisma.school.count({ where: { status: 'SUSPENDED' } }),
        this.prisma.user.count(),
      ]);

    const revenueAgg = await this.prisma.payment.aggregate({
      where: { status: 'PAID' },
      _sum: { amount: true },
      _count: true,
    });

    return {
      totalSchools, activeSchools, pendingSchools, suspendedSchools, totalUsers,
      totalRevenue: Math.round((revenueAgg._sum.amount ?? 0) / 100),
      paidTransactions: revenueAgg._count,
    };
  }

  async revenueByPlan(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const plans = ['Basic', 'Standard', 'Premium', 'Custom'];
    const result: { plan: string; count: number; amount: number }[] = [];

    for (const plan of plans) {
      const agg = await this.prisma.payment.aggregate({
        where: { status: 'PAID', planName: plan },
        _sum: { amount: true },
        _count: true,
      });
      result.push({
        plan, count: agg._count,
        amount: Math.round((agg._sum.amount ?? 0) / 100),
      });
    }

    return result;
  }

  async growthByMonth(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const sixMonthsAgo = new Date();
    sixMonthsAgo.setMonth(sixMonthsAgo.getMonth() - 6);

    const schools = await this.prisma.school.findMany({
      where: { createdAt: { gte: sixMonthsAgo } },
      select: { createdAt: true },
    });

    const months: Record<string, number> = {};
    for (let i = 5; i >= 0; i--) {
      const d = new Date();
      d.setMonth(d.getMonth() - i);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      months[key] = 0;
    }

    for (const s of schools) {
      const key = `${s.createdAt.getFullYear()}-${String(s.createdAt.getMonth() + 1).padStart(2, '0')}`;
      if (months[key] !== undefined) months[key]++;
    }

    return Object.entries(months).map(([month, count]) => ({ month, count }));
  }

  async moduleAdoption(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const totalSchools = await this.prisma.school.count();
    const modules = [
      'diary', 'attendance', 'fees', 'lms', 'transport', 'library',
      'hostel', 'discipline', 'camera', 'feed_ads', 'admission_crm', 'payroll',
    ];

    const result: { module: string; enabledCount: number; percent: number }[] = [];

    for (const key of modules) {
      const enabledCount = await this.prisma.schoolModule.count({
        where: { moduleKey: key, enabled: true },
      });
      result.push({
        module: key, enabledCount,
        percent: totalSchools > 0 ? Math.round((enabledCount / totalSchools) * 100) : 0,
      });
    }

    return result.sort((a, b) => b.enabledCount - a.enabledCount);
  }

  async topSchools(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const schools = await this.prisma.school.findMany({
      include: {
        _count: { select: { users: true } },
        modules: true,
      },
    });

    return schools
      .map((s) => ({
        id: s.id, name: s.name, code: s.code, city: s.city, state: s.state,
        status: s.status, subscriptionPlan: s.subscriptionPlan,
        userCount: s._count.users,
        modulesEnabled: s.modules.filter((m) => m.enabled).length,
        createdAt: s.createdAt.toISOString(),
      }))
      .sort((a, b) => b.userCount - a.userCount)
      .slice(0, 10);
  }

  async recentRegistrations(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const schools = await this.prisma.school.findMany({
      orderBy: { createdAt: 'desc' },
      take: 5,
      select: { id: true, name: true, code: true, city: true, subscriptionPlan: true, createdAt: true },
    });

    return schools.map((s) => ({ ...s, createdAt: s.createdAt.toISOString() }));
  }

  async realTrends(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view trends');
    }

    const now = new Date();
    const thisMonthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    const lastMonthStart = new Date(now.getFullYear(), now.getMonth() - 1, 1);

    const schoolsThisMonth = await this.prisma.school.count({
      where: { createdAt: { gte: thisMonthStart } },
    });
    const schoolsLastMonth = await this.prisma.school.count({
      where: { createdAt: { gte: lastMonthStart, lt: thisMonthStart } },
    });
    const schoolsTrend = schoolsLastMonth > 0
      ? Math.round(((schoolsThisMonth - schoolsLastMonth) / schoolsLastMonth) * 100)
      : schoolsThisMonth > 0 ? 100 : 0;

    const revenueThisMonth = await this.prisma.payment.aggregate({
      where: { status: 'PAID', paidAt: { gte: thisMonthStart } },
      _sum: { amount: true },
    });
    const revenueLastMonth = await this.prisma.payment.aggregate({
      where: { status: 'PAID', paidAt: { gte: lastMonthStart, lt: thisMonthStart } },
      _sum: { amount: true },
    });
    const revThis = revenueThisMonth._sum.amount ?? 0;
    const revLast = revenueLastMonth._sum.amount ?? 0;
    const revenueTrend = revLast > 0
      ? Math.round(((revThis - revLast) / revLast) * 100)
      : revThis > 0 ? 100 : 0;

    const usersThisMonth = await this.prisma.user.count({
      where: { createdAt: { gte: thisMonthStart } },
    });
    const usersLastMonth = await this.prisma.user.count({
      where: { createdAt: { gte: lastMonthStart, lt: thisMonthStart } },
    });
    const usersTrend = usersLastMonth > 0
      ? Math.round(((usersThisMonth - usersLastMonth) / usersLastMonth) * 100)
      : usersThisMonth > 0 ? 100 : 0;

    return { schools: schoolsTrend, revenue: revenueTrend, users: usersTrend };
  }

  async weeklyInsights(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view insights');
    }

    const plans = ['Basic', 'Standard', 'Premium', 'Custom'];
    let bestPlan: { plan: string; amount: number } | null = null;

    for (const plan of plans) {
      const agg = await this.prisma.payment.aggregate({
        where: { status: 'PAID', planName: plan },
        _sum: { amount: true },
      });
      const amount = Math.round((agg._sum.amount ?? 0) / 100);
      if (amount > 0 && (!bestPlan || amount > bestPlan.amount)) {
        bestPlan = { plan, amount };
      }
    }

    const moduleKeys = [
      'diary', 'attendance', 'fees', 'lms', 'transport', 'library',
      'hostel', 'discipline', 'camera', 'feed_ads', 'admission_crm', 'payroll',
    ];
    const totalSchools = await this.prisma.school.count();
    let topModule: { module: string; percent: number } | null = null;

    for (const key of moduleKeys) {
      const count = await this.prisma.schoolModule.count({
        where: { moduleKey: key, enabled: true },
      });
      const percent = totalSchools > 0 ? Math.round((count / totalSchools) * 100) : 0;
      if (percent > 0 && (!topModule || percent > topModule.percent)) {
        topModule = { module: key, percent };
      }
    }

    const thirtyDaysAgo = new Date(Date.now() - 30 * 86400000);
    const newUsersBySchool = await this.prisma.user.groupBy({
      by: ['schoolId'],
      where: { createdAt: { gte: thirtyDaysAgo } },
      _count: true,
    });

    let fastestSchool: { name: string; newUsers: number } | null = null;
    if (newUsersBySchool.length > 0) {
      const sorted = [...newUsersBySchool].sort((a, b) => (b._count as any) - (a._count as any));
      const top = sorted[0];
      const school = await this.prisma.school.findUnique({
        where: { id: top.schoolId },
        select: { name: true },
      });
      if (school) {
        fastestSchool = { name: school.name, newUsers: top._count as any };
      }
    }

    return {
      bestPlan: bestPlan ? {
        plan: bestPlan.plan, amount: bestPlan.amount,
        label: `₹${bestPlan.amount.toLocaleString('en-IN')}`,
      } : null,
      topModule: topModule ? {
        module: topModule.module, percent: topModule.percent,
        label: `${topModule.module.replace(/_/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase())} (${topModule.percent}%)`,
      } : null,
      fastestSchool,
    };
  }

  private async ensureSchoolModuleCatalog() {
    await this.prisma.$transaction(
      DEFAULT_SCHOOL_MODULE_CATALOG.map((module) =>
        this.prisma.module.upsert({
          where: { key: module.key },
          create: module,
          update: {
            name: module.name,
            description: module.description,
            price: module.price,
            defaultPrice: module.defaultPrice,
            category: module.category,
            icon: module.icon,
            isCore: module.isCore,
            displayOrder: module.displayOrder,
          },
        }),
      ),
    );
  }
  async getModuleCatalog() {
    await this.ensureSchoolModuleCatalog();
    return this.prisma.module.findMany({
      where: { key: { in: SCHOOL_MANAGED_MODULE_KEYS } },
      orderBy: { displayOrder: 'asc' },
    });
  }

  async getSchoolModules(actor: JwtUser, schoolId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view school modules');
    }

    const school = await this.prisma.school.findUnique({
      where: { id: schoolId },
      select: { id: true, name: true, code: true, subscriptionPlan: true },
    });
    if (!school) throw new NotFoundException('School not found');

    await this.ensureSchoolModuleCatalog();
    const catalog = await this.prisma.module.findMany({
      where: { key: { in: SCHOOL_MANAGED_MODULE_KEYS } },
      orderBy: { displayOrder: 'asc' },
    });
    const schoolModules = await this.prisma.schoolModule.findMany({
      where: { schoolId },
    });

    const moduleMap = new Map(schoolModules.map((m) => [m.moduleKey, m]));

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
        enabled: sm?.enabled ?? ['fees', 'chat'].includes(mod.key),
        activatedAt: sm?.activatedAt?.toISOString() ?? null,
        expiresAt: sm?.expiresAt?.toISOString() ?? null,
        price: sm?.price ?? null,
        remarks: sm?.remarks ?? null,
        updatedBy: sm?.updatedBy ?? null,
        hasRecord: !!sm,
      };
      if (!byCategory[mod.category]) byCategory[mod.category] = [];
      byCategory[mod.category].push(item);
    }

    return {
      school,
      categories: byCategory,
      totalModules: catalog.length,
      enabledCount: catalog.filter((mod) =>
        moduleMap.get(mod.key)?.enabled ??
          ['fees', 'chat'].includes(mod.key),
      ).length,
    };
  }

  async toggleModule(
    actor: JwtUser,
    schoolId: string,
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

    const school = await this.prisma.school.findUnique({ where: { id: schoolId } });
    if (!school) throw new NotFoundException('School not found');

    const module = await this.prisma.module.findUnique({ where: { key: moduleKey } });
    if (!module) throw new NotFoundException('Module not found');
    if (enabled && !(await this.isModuleIncludedInAssignedPlan(schoolId, moduleKey))) {
      throw new ConflictException('This module is not included in the institution\'s subscription plan.');
    }
    if (module.isCore && !enabled) {
      throw new ConflictException('Core modules cannot be disabled');
    }

    const existing = await this.prisma.schoolModule.findUnique({
      where: { schoolId_moduleKey: { schoolId, moduleKey } },
    });

    const previousStatus = existing?.enabled ?? false;

    const result = await this.prisma.$transaction(async (tx) => {
      const updated = await tx.schoolModule.upsert({
        where: { schoolId_moduleKey: { schoolId, moduleKey } },
        create: {
          schoolId, moduleKey, enabled,
          activatedAt: enabled ? (options?.activatedAt ? new Date(options.activatedAt) : new Date()) : null,
          expiresAt: options?.expiresAt ? new Date(options.expiresAt) : null,
          price: options?.amountPaid ?? null,
          remarks: options?.remarks ?? null,
          updatedBy: actor.id,
        },
        update: {
          enabled,
          activatedAt: enabled
            ? existing?.activatedAt ?? (options?.activatedAt ? new Date(options.activatedAt) : new Date())
            : existing?.activatedAt,
          expiresAt: options?.expiresAt ? new Date(options.expiresAt) : existing?.expiresAt,
          price: options?.amountPaid ?? existing?.price,
          remarks: options?.remarks ?? existing?.remarks,
          updatedBy: actor.id,
        },
      });

      await tx.moduleActivationLog.create({
        data: {
          schoolId, moduleKey, previousStatus, newStatus: enabled,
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
          action: enabled ? 'module.enabled' : 'module.disabled',
          targetType: 'School',
          targetId: schoolId,
          metadata: {
            moduleKey, moduleName: module.name, previousStatus,
            newStatus: enabled, amountPaid: options?.amountPaid,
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

  async getModuleHistory(actor: JwtUser, schoolId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view history');
    }

    const school = await this.prisma.school.findUnique({
      where: { id: schoolId },
      select: { id: true, name: true },
    });
    if (!school) throw new NotFoundException('School not found');

    const logs = await this.prisma.moduleActivationLog.findMany({
      where: { schoolId },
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
      school,
      logs: logs.map((l) => ({
        id: l.id, moduleKey: l.moduleKey,
        moduleName: moduleNameMap.get(l.moduleKey) ?? l.moduleKey,
        previousStatus: l.previousStatus, newStatus: l.newStatus,
        activationDate: l.activationDate.toISOString(),
        expiryDate: l.expiryDate?.toISOString() ?? null,
        amountPaid: l.amountPaid, paymentStatus: l.paymentStatus,
        remarks: l.remarks, updatedBy: l.updatedBy,
      })),
    };
  }

  async getEnabledModuleKeys(schoolId: string): Promise<string[]> {
    const modules = await this.prisma.schoolModule.findMany({
      where: { schoolId, enabled: true },
      select: { moduleKey: true },
    });
    return modules.map((m) => m.moduleKey);
  }

  async hasModule(schoolId: string, moduleKey: string): Promise<boolean> {
    if (!(await this.isModuleIncludedInAssignedPlan(schoolId, moduleKey))) return false;
    const record = await this.prisma.schoolModule.findUnique({
      where: { schoolId_moduleKey: { schoolId, moduleKey } },
    });
    if (record) return record.enabled;

    const module = await this.prisma.module.findUnique({ where: { key: moduleKey } });
    if (module?.isCore) return true;

    // These features predate complete institution module provisioning. Keep
    // them available for existing institutions unless Super Admin explicitly
    // creates a disabled module record.
    return ['feed', 'careers', 'fees', 'chat'].includes(moduleKey);
  }

  private async isModuleIncludedInAssignedPlan(schoolId: string, moduleKey: string): Promise<boolean> {
    if (!SCHOOL_MANAGED_MODULE_KEYS.includes(moduleKey)) return true;
    const subscription = await this.prisma.institutionSubscription.findUnique({
      where: { schoolId },
      select: { plan: { select: { modules: { where: { moduleKey }, select: { id: true } } } } },
    });
    if (subscription) return subscription.plan.modules.length > 0;

    // Backward compatibility for School institutions created before
    // InstitutionSubscription was introduced. Their assigned plan is stored
    // on School.subscriptionPlan, so plan module removals must still apply.
    const school = await this.prisma.school.findFirst({
      where: { id: schoolId, institutionType: 'SCHOOL' },
      select: { subscriptionPlan: true },
    });
    if (!school) return true;
    const legacyPlan = await this.prisma.subscriptionPlan.findFirst({
      where: { name: { equals: school.subscriptionPlan, mode: 'insensitive' } },
      select: { modules: { where: { moduleKey }, select: { id: true } } },
    });
    return !legacyPlan || legacyPlan.modules.length > 0;
  }

  async getAllPayments() {
    return this.prisma.payment.findMany({
      orderBy: { createdAt: 'desc' },
      take: 50,
      include: { school: { select: { name: true } } },
    });
  }

  async getPlatformAnalytics() {
    const [revenue, schools, users, pendingPayments] = await Promise.all([
      this.prisma.payment.aggregate({ where: { status: 'PAID' }, _sum: { amount: true } }),
      this.prisma.school.count(),
      this.prisma.user.count(),
      this.prisma.payment.count({ where: { status: 'CREATED' } }),
    ]);

    return {
      totalRevenue: (revenue._sum.amount ?? 0) / 100,
      totalInstitutions: schools,
      totalUsers: users,
      pendingTransactions: pendingPayments,
    };
  }

  async updateSubscription(
    id: string,
    body: { subscriptionPlan: string; subscriptionStart?: string; subscriptionEnd?: string },
  ) {
    const school = await this.prisma.school.findFirst({
      where: { id, institutionType: 'SCHOOL' },
      select: { id: true, subscription: { select: { startsAt: true, expiresAt: true } } },
    });
    if (!school) throw new NotFoundException('School institution not found');
    const plan = await this.prisma.subscriptionPlan.findFirst({
      where: { name: { equals: body.subscriptionPlan, mode: 'insensitive' }, active: true },
      select: { id: true },
    });
    if (!plan) throw new BadRequestException('Select an active subscription plan');
    const startsAt = body.subscriptionStart ? new Date(body.subscriptionStart) : school.subscription?.startsAt ?? new Date();
    const expiryInput = body.subscriptionEnd ? new Date(body.subscriptionEnd) : school.subscription?.expiresAt ?? new Date(Date.now() + 365 * 86400000);
    if (!Number.isFinite(startsAt.getTime()) || !Number.isFinite(expiryInput.getTime())) {
      throw new BadRequestException('Invalid subscription date');
    }
    const expiresAt = new Date(Date.UTC(expiryInput.getUTCFullYear(), expiryInput.getUTCMonth(), expiryInput.getUTCDate(), 23, 59, 59, 999));
    if (expiresAt < startsAt) throw new BadRequestException('Expiry date must be on or after the start date');
    return this.prisma.$transaction(async (tx) => {
      await tx.institutionSubscription.upsert({
        where: { schoolId: id },
        create: { schoolId: id, planId: plan.id, startsAt, expiresAt },
        update: { planId: plan.id, startsAt, expiresAt },
      });
      const selected = await tx.subscriptionPlanModule.findMany({
        where: { planId: plan.id }, select: { moduleKey: true },
      });
      const allowed = new Set(selected.map((module) => module.moduleKey));
      for (const moduleKey of SCHOOL_MANAGED_MODULE_KEYS) {
        await tx.schoolModule.upsert({
          where: { schoolId_moduleKey: { schoolId: id, moduleKey } },
          create: { schoolId: id, moduleKey, enabled: allowed.has(moduleKey) },
          update: { enabled: allowed.has(moduleKey), updatedBy: 'SUBSCRIPTION_PLAN' },
        });
      }
      return tx.school.update({
        where: { id },
        data: {
          subscriptionPlan: body.subscriptionPlan,
          subscriptionStart: startsAt,
          subscriptionEnd: expiresAt,
        },
      });
    });
  }

  async updatePlanPrice(name: string, price: number) {
    if (!Number.isInteger(price) || price < 0) {
      throw new BadRequestException('Plan price must be a non-negative integer');
    }
    const plan = await this.prisma.subscriptionPlan.findFirst({
      where: { name: { equals: name, mode: 'insensitive' } },
    });
    if (!plan) throw new NotFoundException(`Subscription plan "${name}" not found`);
    return this.prisma.subscriptionPlan.update({
      where: { id: plan.id },
      data: { price },
    });
  }

  async updateModulePrice(key: string, price: number) {
    return this.prisma.module.update({
      where: { key },
      data: { defaultPrice: price },
    });
  }

  async getTheme(actor: JwtUser, schoolId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.schoolId !== schoolId) {
      throw new ForbiddenException("You can only view your own institution's theme");
    }

    const theme = await this.prisma.theme.findUnique({ where: { schoolId } });
    let assignedTheme: typeof theme | null = null;
    if (theme?.updatedBy) {
      const assignedBy = await this.prisma.user.findUnique({
        where: { id: theme.updatedBy },
        select: { role: true },
      });
      if (assignedBy?.role === 'SUPER_ADMIN') assignedTheme = theme;
    }

    if (!assignedTheme) return { ...DEFAULT_SCHOOL_THEME, themeVersion: null };
    return { ...assignedTheme, themeVersion: assignedTheme.updatedAt.getTime() };
  }

  async updateTheme(
    actor: JwtUser,
    schoolId: string,
    data: {
      themeName?: string;
      primaryColor?: string;
      secondaryColor?: string;
      accentColor?: string;
      sidebarColor?: string;
      backgroundColor?: string;
      surfaceColor?: string;
      textColor?: string;
      themeMode?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only the Super Admin can assign institution themes');
    }
    if (!data || typeof data !== 'object' || Array.isArray(data)) {
      throw new BadRequestException('Theme settings must be a JSON object');
    }

    const colorKeys = [
      'primaryColor', 'secondaryColor', 'accentColor', 'sidebarColor',
      'backgroundColor', 'surfaceColor', 'textColor',
    ] as const;
    const sanitized: Record<string, string> = {};
    for (const key of colorKeys) {
      const value = data[key];
      if (value === undefined) continue;
      if (typeof value !== 'string' || !/^#?[0-9a-fA-F]{6}$/.test(value.trim())) {
        throw new BadRequestException(`${key} must be a 6-digit HEX color`);
      }
      sanitized[key] = `#${value.trim().replace(/^#/, '').toUpperCase()}`;
    }
    if (data.themeName !== undefined) {
      const name = data.themeName.trim();
      if (!name || name.length > 50) {
        throw new BadRequestException('themeName must be between 1 and 50 characters');
      }
      sanitized.themeName = name;
    }
    if (data.themeMode !== undefined) {
      if (!['light', 'dark'].includes(data.themeMode)) {
        throw new BadRequestException("themeMode must be 'light' or 'dark'");
      }
      sanitized.themeMode = data.themeMode;
    }
    if (!Object.keys(sanitized).length) {
      throw new BadRequestException('At least one valid theme setting is required');
    }
    const school = await this.prisma.school.findUnique({ where: { id: schoolId }, select: { id: true } });
    if (!school) throw new NotFoundException('Institution not found');

    const updated = await this.prisma.theme.upsert({
      where: { schoolId },
      create: { schoolId, ...DEFAULT_SCHOOL_THEME, ...sanitized, updatedBy: actor.id },
      update: { ...sanitized, updatedBy: actor.id },
    });

    return { ...updated, themeVersion: updated.updatedAt.getTime() };
  }

  async resetTheme(actor: JwtUser, schoolId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only the Super Admin can reset institution themes');
    }

    const reset = await this.prisma.theme.upsert({
      where: { schoolId },
      create: { schoolId, ...DEFAULT_SCHOOL_THEME, updatedBy: null },
      update: { ...DEFAULT_SCHOOL_THEME, updatedBy: null },
    });

    return { ...reset, themeVersion: reset.updatedAt.getTime() };
  }
  async findAllInstitutions() {
    return this.prisma.school.findMany({
      select: {
        id: true, name: true, code: true, type: true, status: true,
        createdAt: true, modules: true, subscriptionPlan: true,
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getSubscriptionStats() {
    const now = new Date();
    const thirtyDaysFromNow = new Date();
    thirtyDaysFromNow.setDate(now.getDate() + 30);

    const active = await this.prisma.school.count({
      where: { subscriptionEnd: { gt: now }, status: 'ACTIVE' },
    });
    const expiring = await this.prisma.school.count({
      where: { subscriptionEnd: { gt: now, lt: thirtyDaysFromNow } },
    });

    const payments = await this.prisma.payment.aggregate({
      _sum: { amount: true },
      where: {
        status: 'SUCCESS',
        createdAt: { gte: new Date(now.getFullYear(), now.getMonth(), 1) },
      },
    });

    return {
      activeCount: active,
      expiringCount: expiring,
      monthlyRevenue: payments._sum.amount || 0,
    };
  }

  async checkCode(code: string) {
    const exists = await this.prisma.school.findUnique({ where: { code } });
    return { available: !exists };
  }

  async updateAdminStatus(
    actor: JwtUser,
    schoolId: string,
    adminUserId: string,
    active: boolean,
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only super admins can modify admins');
    }
    const admin = await this.prisma.user.findFirst({
      where: { id: adminUserId, schoolId },
    });
    if (!admin) throw new NotFoundException('Admin not found in this school');

    await this.prisma.user.update({
      where: { id: adminUserId },
      data: { refreshToken: active ? null : 'DEACTIVATED' },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: active ? 'admin.activated' : 'admin.deactivated',
        targetType: 'User',
        targetId: adminUserId,
        metadata: { schoolId },
      },
    });

    return { success: true, active };
  }

  async updateAdminDetails(
  actor: JwtUser,
  schoolId: string,
  adminUserId: string,
  data: { name?: string; email?: string; phone?: string },
) {
  if (actor.role !== 'SUPER_ADMIN') {
    throw new ForbiddenException('Only super admins can modify admins');
  }

  const admin = await this.prisma.user.findFirst({
    where: {
      id: adminUserId,
      schoolId,
      role: { in: ['ADMIN', 'COLLEGE_ADMIN'] },
    },
  });

  if (!admin) {
    throw new NotFoundException('Admin not found');
  }

  const normalizedEmail = data.email?.trim().toLowerCase();

  if (normalizedEmail && normalizedEmail !== admin.email) {
    const existing = await this.prisma.user.findUnique({
      where: { email: normalizedEmail },
    });

    if (existing) {
      throw new ConflictException('Email already registered');
    }
  }

  return this.prisma.user.update({
    where: { id: adminUserId },
    data: {
      ...(data.name !== undefined && { name: data.name.trim() }),
      ...(normalizedEmail && { email: normalizedEmail }),
      ...(data.phone !== undefined && { phone: data.phone.trim() }),
    },
    select: {
      id: true,
      name: true,
      email: true,
      phone: true,
      role: true,
      status: true,
    },
  });
}

  
  async getAllPlatformUsers() {
  return this.prisma.user.findMany({
    where: {
      role: { in: ['ADMIN', 'COLLEGE_ADMIN'] },
      
    },
    select: {
      id: true,
      name: true,
      email: true,
      phone: true,
      role: true,
      status: true,
      avatarUrl: true,
      schoolId: true,
      createdAt: true,
      school: {
        select: {
          id: true,
          name: true,
          code: true,
          type: true,
          city: true,
          state: true,
        },
      },
    },
    orderBy: { createdAt: 'desc' },
  });
}



  async resendAdminInvite(actor: JwtUser, schoolId: string, adminUserId: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only super admins can resend invites');
    }
    return { success: true, message: 'Invitation queued' };
  }

  async getAdminProfile(actor: JwtUser, schoolId: string) {
    const isSuper = actor.role === 'SUPER_ADMIN';
    const sameSchool = actor.schoolId === schoolId;
    if (!isSuper && !sameSchool) {
      throw new ForbiddenException('Not your institution');
    }

    const [admin, school] = await Promise.all([
      this.prisma.user.findFirst({
        where: { schoolId, role: 'ADMIN' },
        select: {
          id: true, name: true, email: true, phone: true,
          avatarUrl: true, createdAt: true, status: true,
        },
      }),
      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: {
          id: true, name: true, logoUrl: true,
          email: true, phone: true, city: true, state: true,
        },
      }),
    ]);

    if (!school) throw new NotFoundException('School not found');

    return {
      admin: admin ?? null,
      institution: school,
    };
  }

  async checkAdminEmail(email: string) {
    const normalized = email.trim().toLowerCase();
    const exists = await this.prisma.user.findUnique({
      where: { email: normalized },
    });
    return { available: !exists };
  }
}
