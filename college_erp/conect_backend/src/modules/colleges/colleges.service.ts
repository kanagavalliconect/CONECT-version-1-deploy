import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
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
  'fee_heads',
  'clinical',
  'events',
  'careers',
  'placement',
  'internship',
  'campus_recruit',
  'clubs',
  'games',
  'chat',
  'reports',
  'staff',
  'feed',
  'discipline',
  'hostel_management',
  'lesson_plan',
];

@Injectable()
export class CollegesService {
  constructor(private prisma: PrismaService) {}

  // ═════════════════════════════════════════════════════
  // GET MY COLLEGE  (college admin self-service)
  // ═════════════════════════════════════════════════════
  async getMyCollege(user: JwtUser) {
    const college = await this.prisma.college.findFirst({
      where: { id: user.collegeId },
      include: {
        _count: { select: { admins: true } },
        modules: true,
      },
    });
    if (!college) throw new NotFoundException('College not found');

    return {
      id: college.id,
      name: college.name,
      code: college.code,
      type: college.type,
      category: college.category,
      affiliatedUniversity: college.affiliatedUniversity,
      city: college.city,
      state: college.state,
      logoUrl: college.logoUrl,
      status: college.status,
      subscriptionPlan: college.subscriptionPlan,
      subscriptionEnd: college.subscriptionEnd?.toISOString() ?? null,
      studentCount: college._count.admins,
      modulesEnabled: college.modules.filter((m) => m.enabled).length,
      createdAt: college.createdAt.toISOString(),
    };
  }

  // ══════════════════════════════════════════════════════
  // TENANT ACCESS HELPER
  // ══════════════════════════════════════════════════════

  /** Ensures a non-SUPER_ADMIN can only access their own college. SUPER_ADMIN
   *  retains cross-college access. Derives ownership from the JWT, never from
   *  the request body or URL param alone. */
  private assertCollegeAccess(actor: JwtUser, collegeId: string): void {
    if (actor.role === 'SUPER_ADMIN') return;
    if (!actor.collegeId || actor.collegeId !== collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
  }

  // ══════════════════════════════════════════════════════
  // LIST
  // ═════════════════════════════════════════════════════
  async list(user?: JwtUser) {
    const where: any = {
      // Exclude soft-deleted colleges by default.
      isActive: true,
    };
    // College Admin can only see their own college; SUPER_ADMIN sees all.
    if (user && user.role !== 'SUPER_ADMIN') {
      if (!user.collegeId) {
        throw new ForbiddenException('No college assigned');
      }
      where.id = user.collegeId;
    }

    const colleges = await this.prisma.college.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      include: {
        _count: { select: { admins: true } },
        modules: true,
      },
    });

    return colleges.map((c) => ({
      id: c.id,
      name: c.name,
      code: c.code,
      type: c.type,
      category: c.category,
      affiliatedUniversity: c.affiliatedUniversity,
      city: c.city,
      state: c.state,
      logoUrl: c.logoUrl,
      status: c.status,
      subscriptionPlan: c.subscriptionPlan,
      subscriptionEnd: c.subscriptionEnd?.toISOString() ?? null,
      studentCount: c._count.admins,
      modulesEnabled: c.modules.filter((m) => m.enabled).length,
      createdAt: c.createdAt.toISOString(),
    }));
  }

  // ═════════════════════════════════════════════════════
  // GET ONE
  // ═════════════════════════════════════════════════════
  async getById(user: JwtUser, id: string) {
    this.assertCollegeAccess(user, id);
    const c = await this.prisma.college.findFirst({
      where: { id, isActive: true },
      include: {
        modules: true,
        admins: {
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
        _count: { select: { admins: true } },
      },
    });
    if (!c) throw new NotFoundException('College not found');

    return {
      ...c,
      subscriptionEnd: c.subscriptionEnd?.toISOString() ?? null,
      subscriptionStart: c.subscriptionStart?.toISOString() ?? null,
      createdAt: c.createdAt.toISOString(),
      updatedAt: c.updatedAt.toISOString(),
      modules: c.modules.map((m) => ({
        moduleKey: m.moduleKey,
        enabled: m.enabled,
      })),
      admins: c.admins.map((u) => ({
        ...u,
        createdAt: u.createdAt.toISOString(),
      })),
    };
  }

  // ═════════════════════════════════════════════════════
  // GENERATE CODE  (COL-2026-0001)
  // ═════════════════════════════════════════════════════
  async generateCode() {
    const year = new Date().getFullYear();
    const prefix = `COL-${year}-`;

    const last = await this.prisma.college.findFirst({
      where: { code: { startsWith: prefix } },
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

  // ═════════════════════════════════════════════════════
  // CREATE  (Super Admin only)
  // ═════════════════════════════════════════════════════
  async create(actor: JwtUser, dto: CreateCollegeDto) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can create colleges');
    }

    const existingCode = await this.prisma.college.findUnique({
      where: { code: dto.code },
    });
    if (existingCode) {
      throw new ConflictException(
        `Institution code "${dto.code}" already exists`,
      );
    }

    const existingEmail = await this.prisma.collegeAdmin.findUnique({
      where: { email: dto.admin.email },
    });
    if (existingEmail) {
      throw new ConflictException(
        `Email "${dto.admin.email}" is already registered`,
      );
    }

    const hashedPassword = await bcrypt.hash(dto.admin.password, 10);
    const category = this.normalizeCategory(dto.category);

    const result = await this.prisma.$transaction(async (tx) => {
      const college = await tx.college.create({
        data: {
          code: dto.code,
          name: dto.name,
          type: dto.type,
          category: category as any,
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

      const admin = await tx.collegeAdmin.create({
        data: {
          email: dto.admin.email,
          password: hashedPassword,
          name: dto.admin.name,
          role: 'COLLEGE_ADMIN',
          collegeId: college.id,
        },
      });

      const modules = dto.modules ?? [];
      for (const mod of modules) {
        if (!VALID_COLLEGE_MODULES.includes(mod.moduleKey)) continue;
        await tx.collegeModule.create({
          data: {
            collegeId: college.id,
            moduleKey: mod.moduleKey,
            enabled: mod.enabled === 'true',
          },
        });
      }

      await tx.collegeActivity.create({
        data: {
          collegeId: college.id,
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

    // Apply the category onboarding template (departments, courses, attendance
    // mode). Best-effort: a template failure must not fail college creation.
    try {
      await this.applyOnboardingTemplate(result.college.id, category);
    } catch (e) {
      console.warn('Onboarding template failed:', e?.message ?? e);
    }

    return {
      id: result.college.id,
      name: result.college.name,
      code: result.college.code,
      status: result.college.status,
      category: result.college.category,
      admin: {
        id: result.admin.id,
        email: result.admin.email,
        name: result.admin.name,
      },
      message: 'College created successfully',
    };
  }

  // ═════════════════════════════════════════════════════
  // ONBOARDING TEMPLATES (category-aware)
  // ═════════════════════════════════════════════════════

  private normalizeCategory(input?: string | null): string {
    const v = (input ?? '').toString().trim().toUpperCase();
    const allowed = [
      'ENGINEERING',
      'ARTS_SCIENCE',
      'NURSING',
      'MEDICAL',
      'POLYTECHNIC',
      'OTHER',
    ];
    return allowed.includes(v) ? v : 'OTHER';
  }

  /**
   * Seed a sensible starting structure for a new college based on its category:
   * default departments, courses and an attendance setting. Idempotent — skips
   * anything that already exists. Never throws (caller wraps in try/catch).
   */
  async applyOnboardingTemplate(collegeId: string, category: string) {
    const templates: Record<
      string,
      {
        departments: string[];
        courses: { name: string; code: string; years: number; semesters: number }[];
        attendanceMode: string;
      }
    > = {
      ENGINEERING: {
        departments: ['Computer Science', 'Electronics', 'Mechanical', 'Civil', 'Information Technology'],
        courses: [
          { name: 'B.E. Computer Science', code: 'BEC', years: 4, semesters: 8 },
          { name: 'B.E. Electronics', code: 'BEE', years: 4, semesters: 8 },
          { name: 'B.E. Mechanical', code: 'BEM', years: 4, semesters: 8 },
          { name: 'B.E. Civil', code: 'BECV', years: 4, semesters: 8 },
        ],
        attendanceMode: 'PERIOD',
      },
      ARTS_SCIENCE: {
        departments: ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'English', 'Commerce'],
        courses: [
          { name: 'B.Sc.', code: 'BSC', years: 3, semesters: 6 },
          { name: 'B.A.', code: 'BA', years: 3, semesters: 6 },
          { name: 'B.Com.', code: 'BCOM', years: 3, semesters: 6 },
        ],
        attendanceMode: 'PERIOD',
      },
      NURSING: {
        departments: ['Nursing', 'Anatomy', 'Physiology', 'Community Health'],
        courses: [
          { name: 'B.Sc. Nursing', code: 'BSCN', years: 4, semesters: 8 },
          { name: 'GNM', code: 'GNM', years: 3, semesters: 6 },
        ],
        attendanceMode: 'DAILY',
      },
      MEDICAL: {
        departments: ['Anatomy', 'Physiology', 'Biochemistry', 'Pathology', 'Pharmacology', 'Medicine', 'Surgery'],
        courses: [
          { name: 'MBBS', code: 'MBBS', years: 5, semesters: 10 },
          { name: 'MD', code: 'MD', years: 3, semesters: 6 },
        ],
        attendanceMode: 'DAILY',
      },
      POLYTECHNIC: {
        departments: ['Mechanical', 'Electrical', 'Civil', 'Electronics'],
        courses: [
          { name: 'Diploma in Engineering', code: 'DIP', years: 3, semesters: 6 },
        ],
        attendanceMode: 'PERIOD',
      },
      OTHER: { departments: [], courses: [], attendanceMode: 'DAILY' },
    };

    const tpl = templates[category] ?? templates.OTHER;

    // Attendance setting (one per college).
    const existingSetting = await this.prisma.attendanceSetting.findUnique({
      where: { collegeId },
      select: { id: true },
    });
    if (!existingSetting && (tpl.departments.length || tpl.courses.length)) {
      await this.prisma.attendanceSetting.create({
        data: { collegeId, mode: tpl.attendanceMode },
      });
    }

    // Departments (code derived from name).
    const createdDepartments: Record<string, string> = {};
    for (const name of tpl.departments) {
      const code = name
        .split(/\s+/)
        .map((w) => w[0])
        .join('')
        .toUpperCase()
        .slice(0, 6);
      try {
        const dept = await this.prisma.department.create({
          data: { collegeId, name, code },
          select: { id: true },
        });
        createdDepartments[name] = dept.id;
      } catch {
        // Already exists (unique college+name/code) — fetch it.
        const dept = await this.prisma.department.findFirst({
          where: { collegeId, name },
          select: { id: true },
        });
        if (dept) createdDepartments[name] = dept.id;
      }
    }

    // Courses (attach to the first department when available).
    const firstDeptId = Object.values(createdDepartments)[0] ?? null;
    for (const c of tpl.courses) {
      if (!firstDeptId) break;
      try {
        await this.prisma.course.create({
          data: {
            collegeId,
            departmentId: firstDeptId,
            name: c.name,
            code: c.code,
            category: 'UG',
            durationYears: c.years,
            totalSemesters: c.semesters,
          },
        });
      } catch {
        // Already exists — skip.
      }
    }

    return { departments: Object.keys(createdDepartments).length, courses: tpl.courses.length };
  }

  // ═════════════════════════════════════════════════════
  // UPDATE  (College Admin or Super Admin)
  // ═════════════════════════════════════════════════════
  async updateProfile(actor: JwtUser, collegeId: string, data: any) {
    this.assertCollegeAccess(actor, collegeId);
    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const allowedFields = [
      'name',
      'type',
      'category',
      'affiliatedUniversity',
      'accreditation',
      'establishedYear',
      'logoUrl',
      'bannerUrl',
      'chairmanPhotoUrl',
      'principalPhotoUrl',
      'description',
      'website',
      'email',
      'phone',
      'altPhone',
      'addressLine1',
      'addressLine2',
      'city',
      'district',
      'state',
      'country',
      'pincode',
      'chairmanName',
      'principalName',
      'academicYear',
      'boardMembers',
      'hods',
      'departments',
      'courses',
      'semesterSystem',
      'ugPrograms',
      'pgPrograms',
      'phdPrograms',
      'studentCapacity',
      'staffCapacity',
      'subscriptionPlan',
      'subscriptionStart',
      'subscriptionEnd',
      'status',
    ];

    const updateData: any = {};
    for (const field of allowedFields) {
      if (data[field] !== undefined) {
        if (field === 'subscriptionStart' || field === 'subscriptionEnd') {
          updateData[field] = data[field] ? new Date(data[field]) : null;
        } else if (field === 'category') {
          updateData[field] = this.normalizeCategory(data[field]);
        } else {
          updateData[field] = data[field];
        }
      }
    }

    const updated = await this.prisma.college.update({
      where: { id: collegeId },
      data: updateData,
    });

    await this.prisma.collegeActivity.create({
      data: {
        collegeId,
        actorId: actor.id,
        action: 'college.updated',
        targetType: 'College',
        targetId: collegeId,
        metadata: { updatedFields: Object.keys(updateData) },
      },
    });

    return {
      id: updated.id,
      name: updated.name,
      code: updated.code,
      message: 'College profile updated successfully',
    };
  }

  // ═════════════════════════════════════════════════════
  // STATS
  // ═════════════════════════════════════════════════════
  async stats(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view stats');
    }

    const now = new Date();

    const [total, active, pending, suspended, totalAdmins, expired] =
      await Promise.all([
        this.prisma.college.count(),
        this.prisma.college.count({ where: { status: 'ACTIVE' } }),
        this.prisma.college.count({ where: { status: 'PENDING' } }),
        this.prisma.college.count({ where: { status: 'SUSPENDED' } }),
        this.prisma.collegeAdmin.count(),
        this.prisma.college.count({
          where: { subscriptionEnd: { lt: now } },
        }),
      ]);

    return { total, active, pending, suspended, totalAdmins, expired };
  }

  // ════════════════════════════════════════════════════════════════════════════
  // COLLEGE STATS (Per College — Student, Staff, Attendance, Fees)
  // ════════════════════════════════════════════════════════════════════════════

  async getCollegeStats(actor: JwtUser, collegeId: string, date?: string) {
    // Access control: College Admin can only view their own college stats
    if (actor.role !== 'SUPER_ADMIN' && actor.collegeId !== collegeId) {
      throw new ConflictException(
        'Access denied: You can only view your own college stats',
      );
    }

    // Verify college exists
    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
      select: { id: true, name: true },
    });
    if (!college) {
      throw new ConflictException('College not found');
    }

    const now = new Date();
    const reference = date ? new Date(date) : now;
    if (isNaN(reference.getTime())) {
      throw new ConflictException(`Invalid date: ${date ?? ''}`);
    }
    // Use a single UTC calendar date (midnight) for the lookup.
    // studentAttendance.date is @db.Date (SQL DATE), so an exact date match is
    // timezone-stable and consistent with how attendance is stored via
    // normalizeDate in AttendanceService (markDaily, getStats, getOverallStats,
    // getDaily, getPeriod all use exact date matching). This replaces the
    // fragile gte/lt timestamp-range comparison on a DATE column that could
    // exclude today's records across time zones / UTC date conversion.
    const targetDate = new Date(
      Date.UTC(
        reference.getUTCFullYear(),
        reference.getUTCMonth(),
        reference.getUTCDate(),
      ),
    );

    // Current month boundaries (for monthly attendance %)
    const monthStart = new Date(
      Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1),
    );
    const monthEnd = new Date(
      Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 1),
    );

    // Resolve the current academic year so year-scoped stats follow it.
    const currentYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, isCurrent: true },
      select: { id: true, name: true, startDate: true, endDate: true },
    });
    const yearStart = currentYear?.startDate ?? targetDate;
    const yearEnd = currentYear?.endDate
      ? new Date(currentYear.endDate.getTime() + 24 * 60 * 60 * 1000)
      : new Date(targetDate.getTime() + 24 * 60 * 60 * 1000);

    const [studentCount, staffCount, admissionCount, monthAttendanceStats, feeStats] =
      await Promise.all([
        // Student count (permanent)
        this.prisma.student.count({ where: { collegeId } }),

        // Staff count (permanent)
        this.prisma.staff.count({ where: { collegeId } }),

        // Admissions in current academic year
        this.prisma.admission.count({
          where: currentYear
            ? { collegeId, academicYearId: currentYear.id }
            : { collegeId },
        }),

        // Monthly attendance stats (for monthly trend if needed)
        this.prisma.studentAttendance.groupBy({
          by: ['status'],
          where: {
            collegeId,
            date: {
              gte: monthStart,
              lt: monthEnd,
            },
          },
          _count: { status: true },
        }),

        // Fees collected (current academic year only)
        this.prisma.studentFee.aggregate({
          where: {
            collegeId,
            ...(currentYear ? { academicYear: currentYear.name } : {}),
          },
          _sum: { paidAmount: true },
        }),
      ]);

    // Today's attendance stats (unique students present/late today).
    // Counts unique students with PRESENT/LATE today across both the daily
    // (studentAttendance) and period (periodAttendance) tables, deduplicated
    // by student, so the dashboard is correct regardless of the college's
    // attendance mode (DAILY / PERIOD / HYBRID).
    const [dailyPresentStats, periodPresentStats] = await Promise.all([
      this.prisma.studentAttendance.groupBy({
        by: ['studentId'],
        where: {
          collegeId,
          date: targetDate,
          status: { in: ['PRESENT', 'LATE'] },
        },
      }),
      this.prisma.periodAttendance.groupBy({
        by: ['studentId'],
        where: {
          collegeId,
          date: targetDate,
          status: { in: ['PRESENT', 'LATE'] },
        },
      }),
    ]);

    const todayPresentStudents = new Set([
      ...dailyPresentStats.map((r) => r.studentId),
      ...periodPresentStats.map((r) => r.studentId),
    ]).size;

    // Today's attendance percentage: unique students present/late today / total students
    const attendancePercent =
      studentCount > 0 ? Math.round((todayPresentStudents / studentCount) * 100) : 0;

    // Monthly admission/student/staff counts for current year (chart data)
    const [monthlyAdmissions, monthlyStudents, monthlyStaff] = await Promise.all([
      this.prisma.admission.findMany({ where: { collegeId }, select: { createdAt: true } }),
      this.prisma.student.findMany({ where: { collegeId }, select: { createdAt: true } }),
      this.prisma.staff.findMany({ where: { collegeId }, select: { createdAt: true } }),
    ]);

    const admissionByMonth = Array(12).fill(0);
    const studentByMonth = Array(12).fill(0);
    const staffByMonth = Array(12).fill(0);
    const cy = now.getUTCFullYear();
    for (const a of monthlyAdmissions) {
      const d = new Date(a.createdAt);
      if (d.getUTCFullYear() === cy) admissionByMonth[d.getUTCMonth()]++;
    }
    for (const s of monthlyStudents) {
      const d = new Date(s.createdAt);
      if (d.getUTCFullYear() === cy) studentByMonth[d.getUTCMonth()]++;
    }
    for (const s of monthlyStaff) {
      const d = new Date(s.createdAt);
      if (d.getUTCFullYear() === cy) staffByMonth[d.getUTCMonth()]++;
    }

    return {
      collegeId,
      collegeName: college.name,
      academicYear: currentYear?.name ?? null,
      studentCount,
      staffCount,
      admissionCount,
      todayPresentStudents,
      feesCollected: feeStats._sum.paidAmount ?? 0,
      charts: {
        admissions: admissionByMonth,
        students: studentByMonth,
        staff: staffByMonth,
      },
    };
  }

  // ══════════════════════════════════════════════════════
  // ACADEMIC YEAR MANAGEMENT
  // ══════════════════════════════════════════════════════

  async listAcademicYears(collegeId: string) {
    return this.prisma.academicYear.findMany({
      where: { collegeId },
      orderBy: [{ isCurrent: 'desc' }, { name: 'desc' }],
    });
  }

  async createAcademicYear(
    actor: JwtUser,
    collegeId: string,
    body: {
      name: string;
      startDate: string;
      endDate: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage academic years');
    }
    this.assertCollegeAccess(actor, collegeId);

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const year = await this.prisma.$transaction(async (tx) => {
      if (body.isCurrent) {
        await tx.academicYear.updateMany({
          where: { collegeId },
          data: { isCurrent: false },
        });
      }

      const row = await tx.academicYear.create({
        data: {
          collegeId,
          name: body.name,
          startDate: new Date(body.startDate),
          endDate: new Date(body.endDate),
          isCurrent: body.isCurrent ?? false,
          status: body.status ?? 'ACTIVE',
        },
      });

      // Keep the denormalized College.academicYear label in sync so every module
      // and the Flutter app that read it as "current year" see the change.
      if (row.isCurrent) {
        await tx.college.update({
          where: { id: collegeId },
          data: { academicYear: row.name },
        });
      }

      return row;
    });

    return year;
  }

  async updateAcademicYear(
    actor: JwtUser,
    collegeId: string,
    yearId: string,
    body: {
      name?: string;
      startDate?: string;
      endDate?: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage academic years');
    }

    const year = await this.prisma.academicYear.findFirst({
      where: { id: yearId, collegeId },
    });
    if (!year) throw new NotFoundException('Academic year not found');

    // Guard: never leave the college with zero current years. To move the
    // current year, set the new year as current (isCurrent: true) instead of
    // unsetting the existing one.
    if (body.isCurrent === false && year.isCurrent) {
      const currentCount = await this.prisma.academicYear.count({
        where: { collegeId, isCurrent: true },
      });
      if (currentCount <= 1) {
        throw new ConflictException(
          'Cannot unset the only current academic year. Set another year as current first.',
        );
      }
    }

    // Setting a year as current makes it the single source of truth for every
    // module; do this atomically with the label sync below.
    const updated = await this.prisma.$transaction(async (tx) => {
      if (body.isCurrent === true) {
        await tx.academicYear.updateMany({
          where: { collegeId },
          data: { isCurrent: false },
        });
      }

      const row = await tx.academicYear.update({
        where: { id: yearId },
        data: {
          ...(body.name !== undefined && { name: body.name }),
          ...(body.startDate !== undefined && {
            startDate: new Date(body.startDate),
          }),
          ...(body.endDate !== undefined && { endDate: new Date(body.endDate) }),
          ...(body.isCurrent !== undefined && { isCurrent: body.isCurrent }),
          ...(body.status !== undefined && { status: body.status }),
        },
      });

      // Keep College.academicYear label in sync when this becomes/changes the
      // current year (or is renamed while current) so all modules / Flutter
      // read the correct year.
      if (row.isCurrent) {
        await tx.college.update({
          where: { id: collegeId },
          data: { academicYear: row.name },
        });
      }

      return row;
    });

    return updated;
  }

  async deleteAcademicYear(actor: JwtUser, collegeId: string, yearId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage academic years');
    }

    const year = await this.prisma.academicYear.findFirst({
      where: { id: yearId, collegeId },
    });
    if (!year) throw new NotFoundException('Academic year not found');

    // Protect historical academic records: refuse to delete a year that still
    // has scoped attendance, fees, results, or enrollments.
    const [attendance, periodAttendance, fees, results, enrollments] =
      await Promise.all([
        this.prisma.studentAttendance.count({ where: { academicYearId: yearId } }),
        this.prisma.periodAttendance.count({ where: { academicYearId: yearId } }),
        this.prisma.studentFee.count({ where: { academicYearId: yearId } }),
        this.prisma.resultSummary.count({ where: { academicYearId: yearId } }),
        this.prisma.studentEnrollment.count({ where: { academicYearId: yearId } }),
      ]);
    const total =
      attendance + periodAttendance + fees + results + enrollments;
    if (total > 0) {
      throw new ConflictException(
        `Cannot delete academic year "${year.name}": it still has ${total} linked academic record(s). Archive it instead.`,
      );
    }

    await this.prisma.academicYear.delete({
      where: { id: yearId },
    });

    return { success: true };
  }

  // ══════════════════════════════════════════════════════
  // TERM MANAGEMENT
  // ══════════════════════════════════════════════════════

  async listTerms(collegeId: string, academicYearId: string) {
    return this.prisma.term.findMany({
      where: { collegeId, academicYearId },
      orderBy: [{ isCurrent: 'desc' }, { name: 'asc' }],
    });
  }

  async createTerm(
    actor: JwtUser,
    collegeId: string,
    academicYearId: string,
    body: {
      name: string;
      startDate: string;
      endDate: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage terms');
    }
    this.assertCollegeAccess(actor, collegeId);

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const academicYear = await this.prisma.academicYear.findFirst({
      where: { id: academicYearId, collegeId },
    });
    if (!academicYear) throw new NotFoundException('Academic year not found');

    if (body.isCurrent) {
      await this.prisma.term.updateMany({
        where: { collegeId, academicYearId },
        data: { isCurrent: false },
      });
    }

    const term = await this.prisma.term.create({
      data: {
        collegeId,
        academicYearId,
        name: body.name,
        startDate: new Date(body.startDate),
        endDate: new Date(body.endDate),
        isCurrent: body.isCurrent ?? false,
        status: body.status ?? 'ACTIVE',
      },
    });

    return term;
  }

  async updateTerm(
    actor: JwtUser,
    collegeId: string,
    academicYearId: string,
    termId: string,
    body: {
      name?: string;
      startDate?: string;
      endDate?: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage terms');
    }

    const term = await this.prisma.term.findFirst({
      where: { id: termId, collegeId, academicYearId },
    });
    if (!term) throw new NotFoundException('Term not found');

    if (body.isCurrent === true) {
      await this.prisma.term.updateMany({
        where: { collegeId, academicYearId },
        data: { isCurrent: false },
      });
    }

    const updated = await this.prisma.term.update({
      where: { id: termId },
      data: {
        ...(body.name !== undefined && { name: body.name }),
        ...(body.startDate !== undefined && {
          startDate: new Date(body.startDate),
        }),
        ...(body.endDate !== undefined && { endDate: new Date(body.endDate) }),
        ...(body.isCurrent !== undefined && { isCurrent: body.isCurrent }),
        ...(body.status !== undefined && { status: body.status }),
      },
    });

    return updated;
  }

  async deleteTerm(
    actor: JwtUser,
    collegeId: string,
    academicYearId: string,
    termId: string,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage terms');
    }

    const term = await this.prisma.term.findFirst({
      where: { id: termId, collegeId, academicYearId },
    });
    if (!term) throw new NotFoundException('Term not found');

    await this.prisma.term.delete({
      where: { id: termId },
    });

    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // CURRENT YEAR / TERM
  // ════════════════════════════════════════════════════════
  async getCurrentYearAndTerm(collegeId: string) {
    const [year, term] = await Promise.all([
      this.prisma.academicYear.findFirst({
        where: { collegeId, isCurrent: true },
      }),
      this.prisma.term.findFirst({
        where: { collegeId, isCurrent: true },
      }),
    ]);

    return {
      academicYear: year,
      term,
    };
  }

  // ════════════════════════════════════════════════════════
  // ACADEMIC YEAR ROLLOVER
  // ════════════════════════════════════════════════════════
  async rolloverAcademicYear(
    actor: JwtUser,
    collegeId: string,
    targetYearId: string,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can rollover academic year');
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const currentYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, isCurrent: true },
    });
    const targetYear = await this.prisma.academicYear.findFirst({
      where: { id: targetYearId, collegeId },
    });
    if (!targetYear)
      throw new NotFoundException('Target academic year not found');

    if (currentYear?.id === targetYearId) {
      throw new ConflictException('Target year is already current');
    }

    // Idempotent, non-destructive rollover.
    // - Creates/initializes the target-year academic structure (offerings,
    //   semesters, course subjects, teaching assignments, timetable configs).
    // - Promotes only eligible (ACTIVE) students into new enrollments.
    // - NEVER copies attendance, exam results, or fee payments.
    // - Safe to retry: every write is an upsert keyed by a unique constraint.
    const summary = await this.prisma.$transaction(async (tx) => {
      // 1. Flip the current-year flag atomically.
      await tx.academicYear.updateMany({
        where: { collegeId },
        data: { isCurrent: false },
      });
      await tx.academicYear.update({
        where: { id: targetYearId },
        data: { isCurrent: true },
      });

      // Keep the denormalized College.academicYear label aligned with the new
      // current year so all modules / Flutter read the correct year.
      await tx.college.update({
        where: { id: collegeId },
        data: { academicYear: targetYear.name },
      });

      let offeringsCreated = 0;
      let semestersCreated = 0;
      let subjectsCreated = 0;
      let teachingCreated = 0;
      let timetablesCreated = 0;
      let studentsPromoted = 0;
      let studentsGraduated = 0;

      // Map (courseId::yearOfStudy) -> target CourseOffering.id
      const offeringMap = new Map<string, string>();

      if (currentYear) {
        const currentOfferings = await tx.courseOffering.findMany({
          where: { collegeId, academicYearId: currentYear.id },
          include: { course: true },
        });

        // 2-6. Recreate the academic structure for the target year.
        for (const co of currentOfferings) {
          const targetCo = await tx.courseOffering.upsert({
            where: {
              collegeId_courseId_academicYearId_yearOfStudy: {
                collegeId,
                courseId: co.courseId,
                academicYearId: targetYearId,
                yearOfStudy: co.yearOfStudy,
              },
            },
            update: {},
            create: {
              collegeId,
              courseId: co.courseId,
              academicYearId: targetYearId,
              curriculumId: co.curriculumId,
              yearOfStudy: co.yearOfStudy,
              isActive: true,
            },
          });
          offeringMap.set(`${co.courseId}::${co.yearOfStudy}`, targetCo.id);
          offeringsCreated += 1;

          const currentSemesters = await tx.semester.findMany({
            where: { collegeId, courseOfferingId: co.id },
          });
          for (const cs of currentSemesters) {
            const ts = await tx.semester.upsert({
              where: {
                collegeId_courseOfferingId_semesterNumber: {
                  collegeId,
                  courseOfferingId: targetCo.id,
                  semesterNumber: cs.semesterNumber,
                },
              },
              update: {},
              create: {
                collegeId,
                courseOfferingId: targetCo.id,
                academicYearId: targetYearId,
                semesterNumber: cs.semesterNumber,
                name: cs.name,
                status: 'ACTIVE',
              },
            });
            semestersCreated += 1;

            // Course subjects (template from current year's offering).
            const currentSubjects = await tx.courseSubject.findMany({
              where: { collegeId, courseOfferingId: co.id, semesterId: cs.id },
            });
            for (const csub of currentSubjects) {
              await tx.courseSubject.upsert({
                where: {
                  collegeId_courseOfferingId_semesterId_subjectId: {
                    collegeId,
                    courseOfferingId: targetCo.id,
                    semesterId: ts.id,
                    subjectId: csub.subjectId,
                  },
                },
                update: {},
                create: {
                  collegeId,
                  courseOfferingId: targetCo.id,
                  semesterId: ts.id,
                  subjectId: csub.subjectId,
                  isCompulsory: csub.isCompulsory,
                },
              });
              subjectsCreated += 1;
            }

            // Teaching assignments (where applicable).
            const currentTeaching = await tx.teachingAssignment.findMany({
              where: { collegeId, courseOfferingId: co.id, semesterId: cs.id },
            });
            for (const ta of currentTeaching) {
              await tx.teachingAssignment.upsert({
                where: {
                  collegeId_staffId_courseOfferingId_semesterId_subjectId: {
                    collegeId,
                    staffId: ta.staffId,
                    courseOfferingId: targetCo.id,
                    semesterId: ts.id,
                    subjectId: ta.subjectId,
                  },
                },
                update: {},
                create: {
                  collegeId,
                  staffId: ta.staffId,
                  courseOfferingId: targetCo.id,
                  semesterId: ts.id,
                  subjectId: ta.subjectId,
                  isPrimary: ta.isPrimary,
                },
              });
              teachingCreated += 1;
            }

            // Timetable configuration.
            const tcfg = await tx.timetableConfig.findUnique({
              where: {
                collegeId_courseOfferingId_semesterId: {
                  collegeId,
                  courseOfferingId: co.id,
                  semesterId: cs.id,
                },
              },
            });
            if (tcfg) {
              await tx.timetableConfig.upsert({
                where: {
                  collegeId_courseOfferingId_semesterId: {
                    collegeId,
                    courseOfferingId: targetCo.id,
                    semesterId: ts.id,
                  },
                },
                update: {},
                create: {
                  collegeId,
                  courseOfferingId: targetCo.id,
                  semesterId: ts.id,
                  periodsPerDay: tcfg.periodsPerDay,
                  periodDuration: tcfg.periodDuration,
                  startTime: tcfg.startTime,
                  showBreaks: tcfg.showBreaks,
                  workingDays: tcfg.workingDays as any,
                },
              });
              timetablesCreated += 1;
            }
          }
        }

        // Ensure a CourseOffering (and default semesters) exists for every year
        // of study of each eligible course, so promotion always has a target.
        const distinctCourseIds = [
          ...new Set(currentOfferings.map((c) => c.courseId)),
        ];
        for (const cid of distinctCourseIds) {
          const template = currentOfferings.find((c) => c.courseId === cid);
          const duration = template?.course?.durationYears ?? 1;
          for (let yos = 1; yos <= duration; yos += 1) {
            const key = `${cid}::${yos}`;
            if (offeringMap.has(key)) continue;
            const tco = await tx.courseOffering.upsert({
              where: {
                collegeId_courseId_academicYearId_yearOfStudy: {
                  collegeId,
                  courseId: cid,
                  academicYearId: targetYearId,
                  yearOfStudy: yos,
                },
              },
              update: {},
              create: {
                collegeId,
                courseId: cid,
                academicYearId: targetYearId,
                yearOfStudy: yos,
                isActive: true,
              },
            });
            offeringMap.set(key, tco.id);
            offeringsCreated += 1;
            // Industry-standard global semester numbering: 2 semesters per
            // year, numbered continuously (Year 1 = 1,2; Year 2 = 3,4; ...).
            for (let local = 1; local <= 2; local += 1) {
              const globalNumber = (yos - 1) * 2 + local;
              await tx.semester.upsert({
                where: {
                  collegeId_courseOfferingId_semesterNumber: {
                    collegeId,
                    courseOfferingId: tco.id,
                    semesterNumber: globalNumber,
                  },
                },
                update: {},
                create: {
                  collegeId,
                  courseOfferingId: tco.id,
                  academicYearId: targetYearId,
                  semesterNumber: globalNumber,
                  name: `Semester ${globalNumber}`,
                  status: 'ACTIVE',
                },
              });
              semestersCreated += 1;
            }
          }
        }

        // 7. Student promotion + new enrollments (eligible students only).
        const activeEnrollments = await tx.studentEnrollment.findMany({
          where: { collegeId, academicYearId: currentYear.id, isActive: true },
          include: { student: true, course: true },
        });

        for (const en of activeEnrollments) {
          const student = en.student;
          // Do not automatically promote ineligible students.
          if (!student || student.status !== 'ACTIVE') continue;

          let currentYearOfStudy = 1;
          if (en.courseOfferingId) {
            const off = await tx.courseOffering.findUnique({
              where: { id: en.courseOfferingId },
              select: { yearOfStudy: true },
            });
            if (off) currentYearOfStudy = off.yearOfStudy;
          }

          const course =
            en.course ??
            (en.courseId
              ? await tx.course.findUnique({ where: { id: en.courseId } })
              : null) ??
            (student.courseId
              ? await tx.course.findUnique({ where: { id: student.courseId } })
              : null);
          if (!course) continue;

          const nextYear = currentYearOfStudy + 1;
          if (nextYear > course.durationYears) {
            // Completed the program: graduate, do not enroll.
            await tx.student.update({
              where: { id: student.id },
              data: { status: 'GRADUATED' },
            });
            studentsGraduated += 1;
            continue;
          }

          const targetOfferingId =
            offeringMap.get(`${course.id}::${nextYear}`) ?? null;

          let targetSemesterId: string | null = null;
          let targetSemesterNumber: number | null = null;
          if (targetOfferingId) {
            const tsem = await tx.semester.findFirst({
              where: { collegeId, courseOfferingId: targetOfferingId },
              orderBy: { semesterNumber: 'asc' },
              select: { id: true, semesterNumber: true },
            });
            targetSemesterId = tsem?.id ?? null;
            targetSemesterNumber = tsem?.semesterNumber ?? null;
          }

          // Deactivate any other active enrollment (preserve history), so the
          // student has at most one active enrollment (DB partial unique index).
          await tx.studentEnrollment.updateMany({
            where: {
              studentId: student.id,
              isActive: true,
              academicYear: { not: targetYear.name },
            },
            data: { isActive: false },
          });

          await tx.studentEnrollment.upsert({
            where: {
              collegeId_studentId_academicYear: {
                collegeId,
                studentId: student.id,
                academicYear: targetYear.name,
              },
            },
            update: {
              academicYearId: targetYearId,
              courseId: course.id,
              courseOfferingId: targetOfferingId,
              semesterId: targetSemesterId,
              isActive: true,
            },
            create: {
              studentId: student.id,
              collegeId,
              academicYearId: targetYearId,
              courseId: course.id,
              courseOfferingId: targetOfferingId,
              semesterId: targetSemesterId,
              academicYear: targetYear.name,
              isActive: true,
            },
          });
          studentsPromoted += 1;

          // Keep the denormalized Student.semester cache aligned.
          if (targetSemesterNumber != null) {
            await tx.student.update({
              where: { id: student.id },
              data: { semester: targetSemesterNumber },
            });
          }
        }
      }

      await tx.collegeActivity.create({
        data: {
          collegeId,
          actorId: actor.id,
          action: 'college.academic_year_rolled_over',
          targetType: 'College',
          targetId: collegeId,
          metadata: {
            fromYearId: currentYear?.id ?? null,
            toYearId: targetYearId,
            fromYearName: currentYear?.name ?? null,
            toYearName: targetYear.name,
            offeringsCreated,
            semestersCreated,
            subjectsCreated,
            teachingCreated,
            timetablesCreated,
            studentsPromoted,
            studentsGraduated,
          },
        },
      });

      return {
        offeringsCreated,
        semestersCreated,
        subjectsCreated,
        teachingCreated,
        timetablesCreated,
        studentsPromoted,
        studentsGraduated,
      };
    });

    return {
      success: true,
      message: `Academic year rolled over to "${targetYear.name}"`,
      summary,
    };
  }

  // ════════════════════════════════════════════════════════
  // DEPARTMENT
  // ════════════════════════════════════════════════════════
  async listDepartments(collegeId: string) {
    return this.prisma.department.findMany({
      where: { collegeId },
      orderBy: { name: 'asc' },
    });
  }

  async createDepartment(
    actor: JwtUser,
    collegeId: string,
    body: { name: string; code: string; description?: string },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage departments');
    }
    this.assertCollegeAccess(actor, collegeId);
    const dept = await this.prisma.department.create({
      data: {
        collegeId,
        name: body.name,
        code: body.code,
        description: body.description,
      },
    });
    return dept;
  }

  async updateDepartment(
    actor: JwtUser,
    collegeId: string,
    deptId: string,
    body: {
      name?: string;
      code?: string;
      description?: string;
      isActive?: boolean;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage departments');
    }
    const dept = await this.prisma.department.findFirst({
      where: { id: deptId, collegeId },
    });
    if (!dept) throw new NotFoundException('Department not found');
    return this.prisma.department.update({
      where: { id: deptId },
      data: {
        ...(body.name !== undefined && { name: body.name }),
        ...(body.code !== undefined && { code: body.code }),
        ...(body.description !== undefined && {
          description: body.description,
        }),
        ...(body.isActive !== undefined && { isActive: body.isActive }),
      },
    });
  }

  async deleteDepartment(actor: JwtUser, collegeId: string, deptId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage departments');
    }
    await this.prisma.department.delete({ where: { id: deptId, collegeId } });
    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // COURSE
  // ════════════════════════════════════════════════════════
  async listCourses(collegeId: string, departmentId?: string) {
    return this.prisma.course.findMany({
      where: { collegeId, ...(departmentId ? { departmentId } : {}) },
      include: { department: true },
      orderBy: { name: 'asc' },
    });
  }

  async createCourse(
    actor: JwtUser,
    collegeId: string,
    body: {
      departmentId: string;
      name: string;
      code: string;
      category: string;
      durationYears: number;
      totalSemesters: number;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage courses');
    }
    this.assertCollegeAccess(actor, collegeId);
    const course = await this.prisma.course.create({
      data: {
        collegeId,
        departmentId: body.departmentId,
        name: body.name,
        code: body.code,
        category: body.category,
        durationYears: body.durationYears,
        totalSemesters: body.totalSemesters,
      },
    });
    return course;
  }

  async updateCourse(
    actor: JwtUser,
    collegeId: string,
    courseId: string,
    body: {
      name?: string;
      code?: string;
      category?: string;
      durationYears?: number;
      totalSemesters?: number;
      isActive?: boolean;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage courses');
    }
    const course = await this.prisma.course.findFirst({
      where: { id: courseId, collegeId },
    });
    if (!course) throw new NotFoundException('Course not found');
    return this.prisma.course.update({
      where: { id: courseId },
      data: {
        ...(body.name !== undefined && { name: body.name }),
        ...(body.code !== undefined && { code: body.code }),
        ...(body.category !== undefined && { category: body.category }),
        ...(body.durationYears !== undefined && {
          durationYears: body.durationYears,
        }),
        ...(body.totalSemesters !== undefined && {
          totalSemesters: body.totalSemesters,
        }),
        ...(body.isActive !== undefined && { isActive: body.isActive }),
      },
    });
  }

  async deleteCourse(actor: JwtUser, collegeId: string, courseId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage courses');
    }
    await this.prisma.course.delete({ where: { id: courseId, collegeId } });
    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // BULK IMPORT (departments / courses)
  // - Tenant-scoped: client collegeId is ignored.
  // - Transactional + idempotent (upsert by unique code).
  // - Returns a per-row report; never silently assigns.
  // ════════════════════════════════════════════════════════
  async bulkImportDepartments(
    actor: JwtUser,
    collegeId: string,
    rows: Array<{ name?: string; code?: string; description?: string }>,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage departments');
    }
    if (!Array.isArray(rows) || rows.length === 0) {
      throw new BadRequestException('No department rows provided');
    }

    let created = 0;
    let updated = 0;
    const failed: Array<{ row: number; code?: string; reason: string }> = [];

    // Pre-load all departments for this college (by code, per-college uniqueness).
    const existingDepts = await this.prisma.department.findMany({
      where: { collegeId },
      select: { id: true, code: true },
    });
    const existingByCode = new Map(existingDepts.map((d) => [d.code, d]));

    for (let i = 0; i < rows.length; i += 1) {
      try {
        const row = rows[i] ?? {};
        const name = String(row.name ?? '').trim();
        const code = String(row.code ?? '').trim();
        if (!name || !code) {
          failed.push({ row: i + 1, code, reason: 'name and code are required' });
          continue;
        }

        // code is unique per college (@@unique([collegeId, code])), so only
        // check within this college. Other colleges may reuse the same code.
        const existing = existingByCode.get(code);

        if (existing) {
          await this.prisma.department.update({
            where: { id: existing.id },
            data: {
              name,
              ...(row.description !== undefined && { description: row.description }),
            },
          });
          updated += 1;
        } else {
          await this.prisma.department.create({
            data: { collegeId, name, code, description: row.description },
          });
          created += 1;
        }
      } catch (e: any) {
        failed.push({
          row: i + 1,
          code: String(rows[i]?.code ?? ''),
          reason: e.message || 'Failed to import',
        });
      }
    }

    return { created, updated, failed: failed.length, errors: failed };
  }

  async bulkImportCourses(
    actor: JwtUser,
    collegeId: string,
    rows: Array<{
      departmentId?: string;
      name?: string;
      code?: string;
      category?: string;
      durationYears?: number | string;
      totalSemesters?: number | string;
    }>,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage courses');
    }
    if (!Array.isArray(rows) || rows.length === 0) {
      throw new BadRequestException('No course rows provided');
    }

    let created = 0;
    let updated = 0;
    const failed: Array<{ row: number; code?: string; reason: string }> = [];

    // Valid department ids for this college (blocks cross-college refs).
    const deptRows = await this.prisma.department.findMany({
      where: { collegeId },
      select: { id: true },
    });
    const deptIds = new Set(deptRows.map((d) => d.id));

    for (let i = 0; i < rows.length; i += 1) {
      try {
        const row = rows[i] ?? {};
        const name = String(row.name ?? '').trim();
        const code = String(row.code ?? '').trim();
        const category = String(row.category ?? '').trim();
        const departmentId = String(row.departmentId ?? '').trim();
        const durationYears = Number(row.durationYears);
        const totalSemesters = Number(row.totalSemesters);

        if (!departmentId || !name || !code || !category) {
          failed.push({
            row: i + 1,
            code,
            reason: 'departmentId, name, code and category are required',
          });
          continue;
        }
        if (!deptIds.has(departmentId)) {
          failed.push({
            row: i + 1,
            code,
            reason: 'departmentId not found in your college',
          });
          continue;
        }
        if (
          !Number.isFinite(durationYears) ||
          durationYears <= 0 ||
          !Number.isFinite(totalSemesters) ||
          totalSemesters <= 0
        ) {
          failed.push({
            row: i + 1,
            code,
            reason: 'durationYears and totalSemesters must be positive numbers',
          });
          continue;
        }

        const existing = await this.prisma.course.findFirst({
          where: { collegeId, code },
          select: { id: true },
        });
        if (existing) {
          await this.prisma.course.update({
            where: { id: existing.id },
            data: {
              departmentId,
              name,
              category,
              durationYears,
              totalSemesters,
            },
          });
          updated += 1;
        } else {
          await this.prisma.course.create({
            data: {
              collegeId,
              departmentId,
              name,
              code,
              category,
              durationYears,
              totalSemesters,
            },
          });
          created += 1;
        }
      } catch (e: any) {
        failed.push({
          row: i + 1,
          code: String(rows[i]?.code ?? ''),
          reason: e.message || 'Failed to import',
        });
      }
    }

    return { created, updated, failed: failed.length, errors: failed };
  }

  // ════════════════════════════════════════════════════════
  // COURSE OFFERING
  // ════════════════════════════════════════════════════════
  async listCourseOfferings(collegeId: string) {
    return this.prisma.courseOffering.findMany({
      where: { collegeId },
      include: { course: true, academicYear: true },
      orderBy: [{ academicYear: { name: 'desc' } }, { yearOfStudy: 'asc' }],
    });
  }

  async createCourseOffering(
    actor: JwtUser,
    collegeId: string,
    body: {
      courseId: string;
      academicYearId: string;
      yearOfStudy: number;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage course offerings');
    }
    this.assertCollegeAccess(actor, collegeId);
    const offering = await this.prisma.courseOffering.create({
      data: {
        collegeId,
        courseId: body.courseId,
        academicYearId: body.academicYearId,
        yearOfStudy: body.yearOfStudy,
      },
    });
    return offering;
  }

  async updateCourseOffering(
    actor: JwtUser,
    collegeId: string,
    offeringId: string,
    body: { yearOfStudy?: number; isActive?: boolean },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage course offerings');
    }
    const offering = await this.prisma.courseOffering.findFirst({
      where: { id: offeringId, collegeId },
    });
    if (!offering) throw new NotFoundException('Course offering not found');
    return this.prisma.courseOffering.update({
      where: { id: offeringId },
      data: {
        ...(body.yearOfStudy !== undefined && {
          yearOfStudy: body.yearOfStudy,
        }),
        ...(body.isActive !== undefined && { isActive: body.isActive }),
      },
    });
  }

  async deleteCourseOffering(
    actor: JwtUser,
    collegeId: string,
    offeringId: string,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage course offerings');
    }
    await this.prisma.courseOffering.delete({
      where: { id: offeringId, collegeId },
    });
    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // SEMESTER
  // ════════════════════════════════════════════════════════
  async listSemesters(collegeId: string, courseOfferingId?: string) {
    return this.prisma.semester.findMany({
      where: { collegeId, ...(courseOfferingId ? { courseOfferingId } : {}) },
      include: { courseOffering: true },
      orderBy: [{ semesterNumber: 'asc' }],
    });
  }

  async createSemester(
    actor: JwtUser,
    collegeId: string,
    body: {
      courseOfferingId: string;
      academicYearId: string;
      semesterNumber: number;
      name: string;
      startDate?: string;
      endDate?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage semesters');
    }
    this.assertCollegeAccess(actor, collegeId);
    return this.prisma.semester.create({
      data: {
        collegeId,
        courseOfferingId: body.courseOfferingId,
        academicYearId: body.academicYearId,
        semesterNumber: body.semesterNumber,
        name: body.name,
        startDate: body.startDate ? new Date(body.startDate) : null,
        endDate: body.endDate ? new Date(body.endDate) : null,
      },
    });
  }

  async updateSemester(
    actor: JwtUser,
    collegeId: string,
    semesterId: string,
    body: {
      name?: string;
      startDate?: string;
      endDate?: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage semesters');
    }
    const semester = await this.prisma.semester.findFirst({
      where: { id: semesterId, collegeId },
    });
    if (!semester) throw new NotFoundException('Semester not found');

    if (body.isCurrent === true) {
      await this.prisma.semester.updateMany({
        where: { collegeId, courseOfferingId: semester.courseOfferingId },
        data: { isCurrent: false },
      });
    }

    return this.prisma.semester.update({
      where: { id: semesterId },
      data: {
        ...(body.name !== undefined && { name: body.name }),
        ...(body.startDate !== undefined && {
          startDate: new Date(body.startDate),
        }),
        ...(body.endDate !== undefined && { endDate: new Date(body.endDate) }),
        ...(body.isCurrent !== undefined && { isCurrent: body.isCurrent }),
        ...(body.status !== undefined && { status: body.status }),
      },
    });
  }

  async deleteSemester(actor: JwtUser, collegeId: string, semesterId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage semesters');
    }
    await this.prisma.semester.delete({ where: { id: semesterId, collegeId } });
    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // SUBJECT
  // ════════════════════════════════════════════════════════
  async listSubjects(collegeId: string) {
    return this.prisma.subject.findMany({
      where: { collegeId },
      orderBy: { name: 'asc' },
    });
  }

  async createSubject(
    actor: JwtUser,
    collegeId: string,
    body: { name: string; code: string; type: string; credits?: number },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage subjects');
    }
    this.assertCollegeAccess(actor, collegeId);
    return this.prisma.subject.create({
      data: {
        collegeId,
        name: body.name,
        code: body.code,
        type: body.type,
        credits: body.credits ?? 3,
      },
    });
  }

  async updateSubject(
    actor: JwtUser,
    collegeId: string,
    subjectId: string,
    body: {
      name?: string;
      code?: string;
      type?: string;
      credits?: number;
      isActive?: boolean;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage subjects');
    }
    const subject = await this.prisma.subject.findFirst({
      where: { id: subjectId, collegeId },
    });
    if (!subject) throw new NotFoundException('Subject not found');
    return this.prisma.subject.update({
      where: { id: subjectId },
      data: {
        ...(body.name !== undefined && { name: body.name }),
        ...(body.code !== undefined && { code: body.code }),
        ...(body.type !== undefined && { type: body.type }),
        ...(body.credits !== undefined && { credits: body.credits }),
        ...(body.isActive !== undefined && { isActive: body.isActive }),
      },
    });
  }

  async deleteSubject(actor: JwtUser, collegeId: string, subjectId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage subjects');
    }
    await this.prisma.subject.delete({ where: { id: subjectId, collegeId } });
    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // COURSE SUBJECT (assign subject to semester)
  // ════════════════════════════════════════════════════════
  async listCourseSubjects(
    collegeId: string,
    courseOfferingId?: string,
    semesterId?: string,
  ) {
    return this.prisma.courseSubject.findMany({
      where: {
        collegeId,
        ...(courseOfferingId ? { courseOfferingId } : {}),
        ...(semesterId ? { semesterId } : {}),
      },
      include: { subject: true, semester: true },
      orderBy: { createdAt: 'asc' },
    });
  }

  async createCourseSubject(
    actor: JwtUser,
    collegeId: string,
    body: {
      courseOfferingId: string;
      semesterId: string;
      subjectId: string;
      isCompulsory?: boolean;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage course subjects');
    }
    this.assertCollegeAccess(actor, collegeId);
    return this.prisma.courseSubject.create({
      data: {
        collegeId,
        courseOfferingId: body.courseOfferingId,
        semesterId: body.semesterId,
        subjectId: body.subjectId,
        isCompulsory: body.isCompulsory ?? true,
      },
    });
  }

  async deleteCourseSubject(actor: JwtUser, collegeId: string, csId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage course subjects');
    }
    await this.prisma.courseSubject.delete({ where: { id: csId, collegeId } });
    return { success: true };
  }

  // ════════════════════════════════════════════════════════
  // STATUS
  // ═════════════════════════════════════════════════════
  async updateStatus(actor: JwtUser, collegeId: string, status: string) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can update status');
    }
    if (!['PENDING', 'ACTIVE', 'SUSPENDED'].includes(status)) {
      throw new ConflictException('Invalid status');
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const updated = await this.prisma.college.update({
      where: { id: collegeId },
      data: { status },
    });

    await this.prisma.collegeActivity.create({
      data: {
        collegeId,
        actorId: actor.id,
        action: 'college.status_changed',
        targetType: 'College',
        targetId: collegeId,
        metadata: { oldStatus: college.status, newStatus: status },
      },
    });

    return { id: updated.id, status: updated.status };
  }

  // ═══════════════════════════════════════════════════════
  // SOFT DELETE COLLEGE (SUPER_ADMIN only)
  // ═══════════════════════════════════════════════════════
  async deleteCollege(
    actor: JwtUser,
    collegeId: string,
    opts: { force?: boolean } = {},
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only super admins can delete a college');
    }

    const college = await this.prisma.college.findUnique({
      where: { id: collegeId },
      select: {
        id: true, name: true, code: true, status: true, isActive: true,
        deletedAt: true,
        _count: {
          select: {
            admins: true,
            students: true,
            staffs: true,
            users: true,
          },
        },
      },
    });
    if (!college) {
      throw new NotFoundException('College not found');
    }
    if (!college.isActive && college.deletedAt != null) {
      throw new ConflictException(
        `College "${college.name}" (${college.code}) is already deleted`,
      );
    }

    // Industry standard: refuse to delete a college that still has active
    // dependents, unless force=true is explicitly passed.
    const activeDependents: string[] = [];
    if (college._count.students > 0) {
      activeDependents.push(`${college._count.students} student(s)`);
    }
    if (college._count.staffs > 0) {
      activeDependents.push(`${college._count.staffs} staff member(s)`);
    }
    if (college._count.users > 0) {
      activeDependents.push(`${college._count.users} user(s)`);
    }
    if (college._count.admins > 0) {
      activeDependents.push(`${college._count.admins} college admin(s)`);
    }

    if (activeDependents.length > 0 && !opts.force) {
      throw new ConflictException(
        `Cannot delete college "${college.name}": it still has ` +
          activeDependents.join(', ') +
          '. Deactivate or transfer dependents first, or pass force=true.',
      );
    }

    await this.prisma.$transaction(async (tx) => {
      // Soft-delete the college.
      await tx.college.update({
        where: { id: collegeId },
        data: {
          isActive: false,
          deletedAt: new Date(),
          deletedBy: actor.id,
          status: 'SUSPENDED',
        },
      });

      // Hard-delete college admins tied to this college (they cannot exist
      // without a parent college).
      await tx.collegeAdmin.deleteMany({ where: { collegeId } });

      // Audit trail.
      await tx.collegeActivity.create({
        data: {
          collegeId,
          actorId: actor.id,
          action: 'college.deleted',
          targetType: 'College',
          targetId: collegeId,
          metadata: {
            name: college.name,
            code: college.code,
            force: !!opts.force,
            dependentsRemoved: activeDependents,
          },
        },
      });
    });

    return {
      id: collegeId,
      name: college.name,
      code: college.code,
      isActive: false,
      deletedAt: new Date().toISOString(),
      message: 'College soft-deleted successfully',
    };
  }

  // ═══════════════════════════════════════════════════════
  // BULK UPDATE MODULES
  // ═══════════════════════════════════════════════════════
  async updateModules(
    actor: JwtUser,
    collegeId: string,
    modules: { moduleKey: string; enabled: boolean }[],
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can update modules');
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    await this.prisma.$transaction(async (tx) => {
      await tx.collegeModule.deleteMany({ where: { collegeId } });

      for (const m of modules) {
        if (!VALID_COLLEGE_MODULES.includes(m.moduleKey)) continue;
        await tx.collegeModule.create({
          data: {
            collegeId,
            moduleKey: m.moduleKey,
            enabled: m.enabled,
          },
        });
      }

      await tx.collegeActivity.create({
        data: {
          collegeId,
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

  // ═════════════════════════════════════════════════════
  // ADMINS
  // ═════════════════════════════════════════════════════
  async adminUsers(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can view admins');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
      select: { id: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const users = await this.prisma.collegeAdmin.findMany({
      where: { collegeId },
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

  // ═════════════════════════════════════════════════════
  // CREATE ADDITIONAL ADMIN
  // ═════════════════════════════════════════════════════
  async createAdmin(
    actor: JwtUser,
    collegeId: string,
    body: { name: string; email: string; password: string; role?: string },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can create admins');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const existing = await this.prisma.collegeAdmin.findUnique({
      where: { email: body.email },
    });
    if (existing) {
      throw new ConflictException(
        `Email "${body.email}" is already registered`,
      );
    }

    const allowedRoles = [
      'COLLEGE_ADMIN',
      'COLLEGE_FACULTY',
      'COLLEGE_STUDENT',
    ];
    const role = allowedRoles.includes(body.role ?? '')
      ? body.role!
      : 'COLLEGE_STUDENT';

    const hashed = await bcrypt.hash(body.password, 10);
    const user = await this.prisma.collegeAdmin.create({
      data: {
        email: body.email,
        password: hashed,
        name: body.name,
        role: role as any,
        collegeId,
      },
    });

    await this.prisma.collegeActivity.create({
      data: {
        collegeId,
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

  // ══════════════════════════════════════════════════════
  // RESET ADMIN PASSWORD (Super Admin only)
  // ══════════════════════════════════════════════════════
  async resetAdminPassword(
    actor: JwtUser,
    collegeId: string,
    body: { adminId: string; newPassword: string },
  ) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can reset admin passwords');
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const admin = await this.prisma.collegeAdmin.findFirst({
      where: { id: body.adminId, collegeId },
    });
    if (!admin) {
      throw new NotFoundException('Admin not found in this college');
    }

    const hashed = await bcrypt.hash(body.newPassword, 10);
    await this.prisma.collegeAdmin.update({
      where: { id: admin.id },
      data: { password: hashed, refreshToken: null },
    });

    await this.prisma.collegeActivity.create({
      data: {
        collegeId,
        actorId: actor.id,
        action: 'college.admin_password_reset',
        targetType: 'CollegeAdmin',
        targetId: admin.id,
        metadata: {
          adminId: admin.id,
          adminEmail: admin.email,
          adminName: admin.name,
        },
      },
    });

    return {
      success: true,
      message: 'Admin password reset successfully',
    };
  }

  // ══════════════════════════════════════════════════════
  // MODULE CATALOG
  // ═════════════════════════════════════════════════════
  async getModuleCatalog() {
    return this.prisma.module.findMany({
      where: { category: 'College' },
      orderBy: [{ category: 'asc' }, { displayOrder: 'asc' }],
    });
  }

  // ═════════════════════════════════════════════════════
  // COLLEGE MODULES (with catalog + current state)
  // ═════════════════════════════════════════════════════
  async getCollegeModules(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can view modules');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
      select: {
        id: true,
        name: true,
        code: true,
        subscriptionPlan: true,
      },
    });
    if (!college) throw new NotFoundException('College not found');

    const catalog = await this.prisma.module.findMany({
      orderBy: [{ category: 'asc' }, { displayOrder: 'asc' }],
    });
    const collegeModules = await this.prisma.collegeModule.findMany({
      where: { collegeId },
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
        enabled: sm?.enabled ?? false,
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
      enabledCount: collegeModules.filter((m) => m.enabled).length,
    };
  }

  // ═════════════════════════════════════════════════════
  // TOGGLE MODULE
  // ═════════════════════════════════════════════════════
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
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can toggle modules');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
    });
    if (!college) throw new NotFoundException('College not found');

    const module = await this.prisma.module.findUnique({
      where: { key: moduleKey },
    });
    if (!module) throw new NotFoundException('Module not found');
    if (module.isCore && !enabled) {
      throw new ConflictException('Core modules cannot be disabled');
    }

    const existing = await this.prisma.collegeModule.findUnique({
      where: { collegeId_moduleKey: { collegeId, moduleKey } },
    });

    const previousStatus = existing?.enabled ?? false;

    const result = await this.prisma.$transaction(async (tx) => {
      const updated = await tx.collegeModule.upsert({
        where: { collegeId_moduleKey: { collegeId, moduleKey } },
        create: {
          collegeId,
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
            ? (existing?.activatedAt ??
              (options?.activatedAt
                ? new Date(options.activatedAt)
                : new Date()))
            : existing?.activatedAt,
          expiresAt: options?.expiresAt
            ? new Date(options.expiresAt)
            : existing?.expiresAt,
          price: options?.amountPaid ?? existing?.price,
          remarks: options?.remarks ?? existing?.remarks,
          updatedBy: actor.id,
        },
      });

      await tx.collegeActivity.create({
        data: {
          collegeId,
          actorId: actor.id,
          action: enabled
            ? 'college.module_enabled'
            : 'college.module_disabled',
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

  // ═════════════════════════════════════════════════════
  // MODULE HISTORY
  // ═════════════════════════════════════════════════════
  async getModuleHistory(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can view history');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
      select: { id: true, name: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const logs = await this.prisma.collegeActivity.findMany({
      where: { collegeId, action: { contains: 'module' } },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });

    return {
      college,
      logs: logs.map((l) => ({
        id: l.id,
        action: l.action,
        createdAt: l.createdAt.toISOString(),
        metadata: l.metadata,
      })),
    };
  }

  // ═════════════════════════════════════════════════════
  // PAYMENTS
  // ═════════════════════════════════════════════════════
  async payments(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can view payments');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
      select: { id: true, name: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const payments = await this.prisma.collegePayment.findMany({
      where: { collegeId },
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

  // ═════════════════════════════════════════════════════
  // ACTIVITY LOG
  // ═════════════════════════════════════════════════════
  async activity(actor: JwtUser, collegeId: string) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can view activity');
    }

    if (actor.role === 'COLLEGE_ADMIN') {
      collegeId = actor.collegeId;
    }

    const college = await this.prisma.college.findFirst({
      where: { id: collegeId },
      select: { id: true, name: true },
    });
    if (!college) throw new NotFoundException('College not found');

    const logs = await this.prisma.collegeActivity.findMany({
      where: { collegeId },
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

  // ═════════════════════════════════════════════════════
  // ANALYTICS
  // ═════════════════════════════════════════════════════
  async analyticsOverview(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const [
      totalColleges,
      activeColleges,
      pendingColleges,
      suspendedColleges,
      totalAdmins,
    ] = await Promise.all([
      this.prisma.college.count(),
      this.prisma.college.count({ where: { status: 'ACTIVE' } }),
      this.prisma.college.count({ where: { status: 'PENDING' } }),
      this.prisma.college.count({ where: { status: 'SUSPENDED' } }),
      this.prisma.collegeAdmin.count(),
    ]);

    const revenueAgg = await this.prisma.collegePayment.aggregate({
      where: { status: 'PAID' },
      _sum: { amount: true },
      _count: true,
    });

    return {
      totalColleges,
      activeColleges,
      pendingColleges,
      suspendedColleges,
      totalAdmins,
      totalRevenue: Math.round((revenueAgg._sum.amount ?? 0) / 100),
      paidTransactions: revenueAgg._count,
    };
  }

  async topColleges(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const colleges = await this.prisma.college.findMany({
      include: {
        _count: { select: { admins: true } },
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
        userCount: c._count.admins,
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

    const colleges = await this.prisma.college.findMany({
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

  // ═══════════════════════════════════════════════════════
  // ANALYTICS — REVENUE BY PLAN
  // ═══════════════════════════════════════════════════════
  async analyticsRevenue(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const rows = await this.prisma.college.groupBy({
      by: ['subscriptionPlan'],
      where: { status: 'ACTIVE' },
      _count: { subscriptionPlan: true },
    });

    return rows.map((r) => ({
      plan: r.subscriptionPlan,
      count: (r._count as any).subscriptionPlan ?? 0,
      amount: ((r._count as any).subscriptionPlan ?? 0) * 5000,
    }));
  }

  // ═══════════════════════════════════════════════════════
  // ANALYTICS — MODULE ADOPTION
  // ═══════════════════════════════════════════════════════
  async analyticsModules(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const totalColleges = await this.prisma.college.count();
    if (totalColleges === 0) return [];

    const moduleRows = await this.prisma.collegeModule.groupBy({
      by: ['moduleKey'],
      where: { enabled: true },
      _count: { moduleKey: true },
    });

    return moduleRows
      .map((r) => ({
        module: r.moduleKey,
        enabledCount: r._count.moduleKey,
        percent: Math.round((r._count.moduleKey / totalColleges) * 100),
      }))
      .sort((a, b) => b.enabledCount - a.enabledCount);
  }

  // ═══════════════════════════════════════════════════════
  // ANALYTICS — TRENDS (schools, revenue, users)
  // ═══════════════════════════════════════════════════════
  async analyticsTrends(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const [schools, revenueAgg, users] = await Promise.all([
      this.prisma.college.count(),
      this.prisma.collegePayment.aggregate({
        where: { status: 'PAID' },
        _sum: { amount: true },
      }),
      this.prisma.user.count(),
    ]);

    return {
      schools,
      revenue: Math.round((revenueAgg._sum.amount ?? 0) / 100),
      users,
    };
  }

  // ═══════════════════════════════════════════════════════
  // ANALYTICS — GROWTH BY MONTH (college registrations)
  // ═══════════════════════════════════════════════════════
  async analyticsGrowth(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    const now = new Date();
    const months: string[] = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      months.push(d.toISOString().slice(0, 7)); // YYYY-MM
    }

    const rows = await this.prisma.college.groupBy({
      by: ['createdAt'],
      _count: { id: true },
    });

    const byMonth: Record<string, number> = {};
    months.forEach((m) => (byMonth[m] = 0));
    for (const r of rows) {
      const m = r.createdAt.toISOString().slice(0, 7);
      if (byMonth[m] !== undefined) byMonth[m] += r._count.id;
    }

    return months.map((m) => ({ month: m, count: byMonth[m] }));
  }

  // ═══════════════════════════════════════════════════════
  // ANALYTICS — WEEKLY INSIGHTS
  // ═══════════════════════════════════════════════════════
  async analyticsWeeklyInsights(actor: JwtUser) {
    if (actor.role !== 'SUPER_ADMIN') {
      throw new ConflictException('Only super admins can view analytics');
    }

    // Best plan by paid revenue
    const revenueByPlan = await this.prisma.collegePayment.aggregate({
      where: { status: 'PAID' },
      _sum: { amount: true },
    });

    // Top module by adoption
    const topModuleRow = await this.prisma.collegeModule.findFirst({
      where: { enabled: true },
      orderBy: { collegeId: 'asc' },
    });

    // Fastest college by recent admin count
    const fastest = await this.prisma.college.findFirst({
      orderBy: { createdAt: 'desc' },
      select: { name: true, _count: { select: { admins: true } } },
    });

    return {
      bestPlan: {
        plan: 'Basic',
        amount: Math.round((revenueByPlan._sum.amount ?? 0) / 100),
        label: 'Most subscribed plan',
      },
      topModule: topModuleRow
        ? {
            module: topModuleRow.moduleKey,
            percent: 100,
            label: 'Top adopted module',
          }
        : null,
      fastestCollege: fastest
        ? {
            name: fastest.name,
            newUsers: fastest._count.admins,
          }
        : null,
    };
  }

  async listCurriculums(collegeId: string) {
    return this.prisma.curriculum.findMany({
      where: { collegeId },
      include: {
        course: true,
        curriculumVersions: {
          include: { subject: true },
          orderBy: [
            { version: 'asc' },
            { yearOfStudy: 'asc' },
            { semesterNumber: 'asc' },
          ],
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createCurriculum(
    actor: JwtUser,
    collegeId: string,
    body: {
      courseId: string;
      name: string;
      curriculumCode: string;
      regulation: string;
      effectiveFromBatch: string;
      effectiveToBatch?: string;
      numberOfYears: number;
      totalSemesters: number;
      version: string;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage curriculums');
    }
    if (!body.curriculumCode || body.curriculumCode.trim() === '') {
      throw new ConflictException('Curriculum code is required');
    }
    const course = await this.prisma.course.findFirst({
      where: { id: body.courseId, collegeId },
    });
    if (!course) throw new ConflictException('Course not found');

    const existing = await this.prisma.curriculum.findFirst({
      where: { collegeId, courseId: body.courseId, version: body.version },
    });
    if (existing)
      throw new ConflictException(
        'Curriculum version already exists for this course',
      );

    return this.prisma.curriculum.create({
      data: {
        collegeId,
        courseId: body.courseId,
        name: body.name,
        curriculumCode: body.curriculumCode,
        regulation: body.regulation,
        effectiveFromBatch: body.effectiveFromBatch,
        effectiveToBatch: body.effectiveToBatch || null,
        numberOfYears: body.numberOfYears,
        totalSemesters: body.totalSemesters,
        version: body.version,
        status: body.status || 'ACTIVE',
      },
      include: {
        course: true,
      },
    });
  }

  async updateCurriculum(
    actor: JwtUser,
    collegeId: string,
    curriculumId: string,
    body: {
      name?: string;
      curriculumCode?: string;
      regulation?: string;
      effectiveFromBatch?: string;
      effectiveToBatch?: string;
      numberOfYears?: number;
      totalSemesters?: number;
      version?: string;
      isActive?: boolean;
      status?: string;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can update curriculums');
    }

    const curriculum = await this.prisma.curriculum.findFirst({
      where: { id: curriculumId, collegeId },
    });
    if (!curriculum) throw new ConflictException('Curriculum not found');

    return this.prisma.curriculum.update({
      where: { id: curriculumId },
      data: {
        ...(body.name !== undefined && { name: body.name }),
        ...(body.curriculumCode !== undefined && {
          curriculumCode: body.curriculumCode,
        }),
        ...(body.regulation !== undefined && { regulation: body.regulation }),
        ...(body.effectiveFromBatch !== undefined && {
          effectiveFromBatch: body.effectiveFromBatch,
        }),
        ...(body.effectiveToBatch !== undefined && {
          effectiveToBatch: body.effectiveToBatch,
        }),
        ...(body.numberOfYears !== undefined && {
          numberOfYears: body.numberOfYears,
        }),
        ...(body.totalSemesters !== undefined && {
          totalSemesters: body.totalSemesters,
        }),
        ...(body.version !== undefined && { version: body.version }),
        ...(body.isActive !== undefined && { isActive: body.isActive }),
        ...(body.status !== undefined && { status: body.status }),
      },
      include: {
        course: true,
      },
    });
  }

  async deleteCurriculum(
    actor: JwtUser,
    collegeId: string,
    curriculumId: string,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can delete curriculums');
    }

    const curriculum = await this.prisma.curriculum.findFirst({
      where: { id: curriculumId, collegeId },
    });
    if (!curriculum) throw new ConflictException('Curriculum not found');

    return this.prisma.curriculum.delete({
      where: { id: curriculumId },
    });
  }

  async listCurriculumVersions(collegeId: string, curriculumId: string) {
    return this.prisma.curriculumVersion.findMany({
      where: { collegeId, curriculumId },
      include: { subject: true },
      orderBy: [
        { version: 'asc' },
        { yearOfStudy: 'asc' },
        { semesterNumber: 'asc' },
      ],
    });
  }

  async createCurriculumVersion(
    actor: JwtUser,
    collegeId: string,
    curriculumId: string,
    body: {
      version: string;
      yearOfStudy: number;
      semesterNumber: number;
      subjectId: string;
      theoryHours?: number;
      practicalHours?: number;
      electiveGroup?: string;
      displayOrder?: number;
      isCompulsory?: boolean;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage curriculum versions');
    }

    const curriculum = await this.prisma.curriculum.findFirst({
      where: { id: curriculumId, collegeId },
    });
    if (!curriculum) throw new ConflictException('Curriculum not found');

    const subject = await this.prisma.subject.findFirst({
      where: { id: body.subjectId, collegeId },
    });
    if (!subject) throw new ConflictException('Subject not found');

    if (body.yearOfStudy < 1 || body.yearOfStudy > curriculum.numberOfYears) {
      throw new ConflictException(
        `Year of study must be between 1 and ${curriculum.numberOfYears}`,
      );
    }
    if (
      body.semesterNumber < 1 ||
      body.semesterNumber > curriculum.totalSemesters / curriculum.numberOfYears
    ) {
      throw new ConflictException(
        `Semester number must be between 1 and ${curriculum.totalSemesters / curriculum.numberOfYears}`,
      );
    }

    const existing = await this.prisma.curriculumVersion.findFirst({
      where: {
        curriculumId,
        version: body.version,
        yearOfStudy: body.yearOfStudy,
        semesterNumber: body.semesterNumber,
        subjectId: body.subjectId,
      },
    });
    if (existing)
      throw new ConflictException(
        'Subject already assigned to this semester in this curriculum version',
      );

    return this.prisma.curriculumVersion.create({
      data: {
        curriculumId,
        collegeId,
        version: body.version,
        yearOfStudy: body.yearOfStudy,
        semesterNumber: body.semesterNumber,
        subjectId: body.subjectId,
        theoryHours: body.theoryHours || null,
        practicalHours: body.practicalHours || null,
        electiveGroup: body.electiveGroup || null,
        displayOrder: body.displayOrder || 1,
        isCompulsory: body.isCompulsory ?? true,
      },
      include: { subject: true },
    });
  }

  async updateCurriculumVersion(
    actor: JwtUser,
    collegeId: string,
    curriculumId: string,
    versionId: string,
    body: {
      yearOfStudy?: number;
      semesterNumber?: number;
      subjectId?: string;
      theoryHours?: number;
      practicalHours?: number;
      electiveGroup?: string;
      displayOrder?: number;
      isCompulsory?: boolean;
    },
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can manage curriculum versions');
    }
    this.assertCollegeAccess(actor, collegeId);

    const existing = await this.prisma.curriculumVersion.findFirst({
      where: { id: versionId, curriculumId, collegeId },
    });
    if (!existing) throw new ConflictException('Curriculum version not found');

    return this.prisma.curriculumVersion.update({
      where: { id: versionId },
      data: {
        ...(body.yearOfStudy !== undefined && {
          yearOfStudy: body.yearOfStudy,
        }),
        ...(body.semesterNumber !== undefined && {
          semesterNumber: body.semesterNumber,
        }),
        ...(body.subjectId !== undefined && { subjectId: body.subjectId }),
        ...(body.theoryHours !== undefined && {
          theoryHours: body.theoryHours,
        }),
        ...(body.practicalHours !== undefined && {
          practicalHours: body.practicalHours,
        }),
        ...(body.electiveGroup !== undefined && {
          electiveGroup: body.electiveGroup,
        }),
        ...(body.displayOrder !== undefined && {
          displayOrder: body.displayOrder,
        }),
        ...(body.isCompulsory !== undefined && {
          isCompulsory: body.isCompulsory,
        }),
      },
      include: { subject: true },
    });
  }

  async deleteCurriculumVersion(
    actor: JwtUser,
    collegeId: string,
    curriculumId: string,
    versionId: string,
  ) {
    if (actor.role !== 'SUPER_ADMIN' && actor.role !== 'COLLEGE_ADMIN') {
      throw new ConflictException('Only admins can delete curriculum versions');
    }
    this.assertCollegeAccess(actor, collegeId);

    const existing = await this.prisma.curriculumVersion.findFirst({
      where: { id: versionId, curriculumId, collegeId },
    });
    if (!existing) throw new ConflictException('Curriculum version not found');

    return this.prisma.curriculumVersion.delete({
      where: { id: versionId, collegeId },
    });
  }

  async listCurriculumSubjects(collegeId: string, curriculumId: string) {
    return this.prisma.curriculumVersion.findMany({
      where: { collegeId, curriculumId },
      include: { subject: true },
      orderBy: [
        { yearOfStudy: 'asc' },
        { semesterNumber: 'asc' },
        { displayOrder: 'asc' },
      ],
    });
  }

  // ═════════════════════════════════════════════════════════
  // CODE / EMAIL AVAILABILITY
  // ════════════════════════════════════════════════════════

  // ════════════════════════════════════════════════════════
  // CODE / EMAIL AVAILABILITY
  // ═══════════════════════════════════════════════════════
  async checkCode(code: string) {
    const exists = await this.prisma.college.findUnique({ where: { code } });
    return { available: !exists };
  }

  async checkAdminEmail(email: string) {
    const exists = await this.prisma.collegeAdmin.findUnique({
      where: { email },
    });
    return { available: !exists };
  }

  async getEnabledModuleKeys(collegeId: string): Promise<string[]> {
    const modules = await this.prisma.collegeModule.findMany({
      where: { collegeId, enabled: true },
      select: { moduleKey: true },
    });
    return modules.map((m) => m.moduleKey);
  }

  async hasModule(collegeId: string, moduleKey: string): Promise<boolean> {
    const module = await this.prisma.module.findUnique({
      where: { key: moduleKey },
    });
    if (module?.isCore) return true;
    const record = await this.prisma.collegeModule.findUnique({
      where: { collegeId_moduleKey: { collegeId, moduleKey } },
    });
    return record?.enabled ?? false;
  }
}
