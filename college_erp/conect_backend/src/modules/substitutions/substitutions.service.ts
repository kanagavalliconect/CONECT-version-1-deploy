import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  CreateSubstitutionDto,
  ListSubstitutionsDto,
  StaffOptionDto,
  SubjectOptionDto,
  TimetableSlotDto,
  SubstitutionResponseDto,
  SubstitutionsPageDto,
  SubstitutionStatus,
  SubstituteCoverageReportQueryDto,
  SubstituteCoverageReportDto,
  SubstituteCoverageReportItemDto,
} from './dto/substitution.dto';

@Injectable()
export class SubstitutionsService {
  constructor(private readonly prisma: PrismaService) {}

  // ────────────────────────────────────────────────────────────────
  //  College scope resolution
  // ────────────────────────────────────────────────────────────────
  private resolveCollege(user: JwtUser, override?: string) {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId || (override && override !== user.collegeId)) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private dateOnly(value: string | Date) {
    const input = new Date(value);
    if (Number.isNaN(input.getTime())) throw new ConflictException('Invalid date');
    return new Date(Date.UTC(input.getUTCFullYear(), input.getUTCMonth(), input.getUTCDate()));
  }

  private dayOfWeek(date: Date) {
    return ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][date.getUTCDay()];
  }

  private async assertAdmin(user: JwtUser) {
    if (!['SUPER_ADMIN', 'COLLEGE_ADMIN'].includes(user.role)) {
      throw new ForbiddenException('Only college administrators can assign a substitute teacher');
    }
  }

  private async assertStaff(collegeId: string, staffId: string, label: string) {
    const staff = await this.prisma.staff.findFirst({
      where: { id: staffId, collegeId, status: 'ACTIVE' },
      select: { id: true, name: true, employeeId: true },
    });
    if (!staff) throw new ConflictException(`${label} must be an active staff member of this college`);
    return staff;
  }

  // ────────────────────────────────────────────────────────────────
  //  Dropdown: staff options
  // ────────────────────────────────────────────────────────────────
  async getStaffOptions(user: JwtUser, overrideCollegeId?: string): Promise<StaffOptionDto[]> {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const staff = await this.prisma.staff.findMany({
      where: { collegeId, status: 'ACTIVE' },
      orderBy: { name: 'asc' },
      select: { id: true, name: true, employeeId: true },
    });
    return staff.map((s) => ({ id: s.id, name: s.name, employeeId: s.employeeId ?? undefined }));
  }

  // ────────────────────────────────────────────────────────────────
  //  Dropdown: subject options for an offering + semester
  // ────────────────────────────────────────────────────────────────
  async getSubjectOptions(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    overrideCollegeId?: string,
  ): Promise<SubjectOptionDto[]> {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    // Verify offering + semester belong to this college
    const [offering, semester] = await Promise.all([
      this.prisma.courseOffering.findFirst({ where: { id: courseOfferingId, collegeId }, select: { id: true } }),
      this.prisma.semester.findFirst({ where: { id: semesterId, collegeId, courseOfferingId }, select: { id: true } }),
    ]);
    if (!offering || !semester) throw new ConflictException('Invalid course offering or semester');

    const subjects = await this.prisma.courseSubject.findMany({
      where: { collegeId, courseOfferingId, semesterId },
      include: { subject: { select: { id: true, name: true, code: true } } },
      orderBy: { subject: { name: 'asc' } },
    });
    return subjects.map((cs) => ({
      id: cs.subject.id,
      name: cs.subject.name,
      code: cs.subject.code,
    }));
  }

  // ────────────────────────────────────────────────────────────────
  //  Timetable slots scheduled for a given date (dayOfWeek + period)
  //  ────────────────────────────────────────────────────────────────
  async getTimetableSlots(
    user: JwtUser,
    dateValue: string,
    overrideCollegeId?: string,
    courseOfferingId?: string,
    semesterId?: string,
  ): Promise<TimetableSlotDto[]> {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const date = this.dateOnly(dateValue);
    const dayOfWeek = this.dayOfWeek(date);

    const where: any = { collegeId, dayOfWeek };
    if (courseOfferingId) where.courseOfferingId = courseOfferingId;
    if (semesterId) where.semesterId = semesterId;

    const entries = await this.prisma.timetableEntry.findMany({
      where,
      include: {
        subject: { select: { id: true, name: true, code: true } },
        staff: { select: { id: true, name: true } },
        courseOffering: { include: { course: { select: { id: true, name: true, code: true, departmentId: true } } } },
        semester: { select: { id: true, name: true } },
      },
      orderBy: [{ period: 'asc' }],
    });
    return entries.map((e) => ({
      subjectId: e.subjectId,
      subjectName: e.subject.name,
      subjectCode: e.subject.code,
      staffId: e.staffId ?? '',
      staffName: e.staff?.name ?? '',
      period: e.period,
      dayOfWeek,
      courseOfferingId: e.courseOfferingId,
      courseName: e.courseOffering.course.name,
      courseCode: e.courseOffering.course.code,
      departmentId: e.courseOffering.course.departmentId,
      semesterId: e.semesterId,
    }));
  }

  // ────────────────────────────────────────────────────────────────
  //  CREATE — assign a substitute
  // ────────────────────────────────────────────────────────────────
  async create(user: JwtUser, dto: CreateSubstitutionDto, overrideCollegeId?: string) {
    await this.assertAdmin(user);
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const date = this.dateOnly(dto.date);
    if (dto.originalStaffId === dto.substituteStaffId) {
      throw new ConflictException('The substitute teacher must be different from the scheduled teacher');
    }

    const [offering, semester, subject, original, substitute] = await Promise.all([
      this.prisma.courseOffering.findFirst({ where: { id: dto.courseOfferingId, collegeId }, select: { id: true } }),
      this.prisma.semester.findFirst({ where: { id: dto.semesterId, collegeId, courseOfferingId: dto.courseOfferingId }, select: { id: true } }),
      this.prisma.courseSubject.findFirst({ where: { collegeId, courseOfferingId: dto.courseOfferingId, semesterId: dto.semesterId, subjectId: dto.subjectId }, select: { id: true } }),
      this.assertStaff(collegeId, dto.originalStaffId, 'Scheduled teacher'),
      this.assertStaff(collegeId, dto.substituteStaffId, 'Substitute teacher'),
    ]);
    if (!offering || !semester || !subject) throw new ConflictException('The class, semester, or subject is invalid');

    const dayOfWeek = this.dayOfWeek(date);
    const scheduled = await this.prisma.timetableEntry.findFirst({
      where: { collegeId, courseOfferingId: dto.courseOfferingId, semesterId: dto.semesterId, subjectId: dto.subjectId, dayOfWeek, period: dto.period, staffId: dto.originalStaffId },
      select: { id: true },
    });
    if (!scheduled) throw new ConflictException('This teacher is not scheduled for the selected class period');

    const [timetableClash, leave] = await Promise.all([
      this.prisma.timetableEntry.findFirst({ where: { collegeId, staffId: dto.substituteStaffId, dayOfWeek, period: dto.period }, select: { id: true } }),
      this.prisma.staffLeave.findFirst({ where: { collegeId, staffId: dto.substituteStaffId, status: 'APPROVED', startDate: { lte: date }, endDate: { gte: date } }, select: { id: true } }),
    ]);
    if (timetableClash) throw new ConflictException('The substitute teacher already has a scheduled class in this period');
    if (leave) throw new ConflictException('The substitute teacher is on approved leave for this date');

    // Check for duplicate substitution on same date+period (any class)
    const existing = await this.prisma.substituteAssignment.findFirst({
      where: { collegeId, substituteStaffId: dto.substituteStaffId, date, period: dto.period, status: 'ASSIGNED' },
      select: { id: true },
    });
    if (existing) throw new ConflictException('The substitute teacher is already covering another class at this period');

    try {
      const assignment = await this.prisma.substituteAssignment.create({
        data: {
          collegeId,
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
          subjectId: dto.subjectId,
          date,
          period: dto.period,
          originalStaffId: original.id,
          substituteStaffId: substitute.id,
          reason: dto.reason?.trim() || null,
          assignedBy: user.id,
        },
        include: {
          originalStaff: { select: { id: true, name: true } },
          substituteStaff: { select: { id: true, name: true } },
          subject: { select: { name: true, code: true } },
        },
      });
      await this.prisma.auditLog.create({
        data: {
          actorId: user.id,
          action: 'substitution.assigned',
          targetType: 'SubstituteAssignment',
          targetId: assignment.id,
          metadata: { collegeId, date: date.toISOString().slice(0, 10), period: dto.period, originalStaffId: original.id, substituteStaffId: substitute.id },
        },
      });
      return assignment;
    } catch (error: any) {
      if (error?.code === 'P2002') throw new ConflictException('This class period or substitute teacher is already assigned for this date');
      throw error;
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  LIST — paginated with filters
  // ────────────────────────────────────────────────────────────────
  async list(user: JwtUser, dto: ListSubstitutionsDto, overrideCollegeId?: string): Promise<SubstitutionsPageDto> {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { page = 1, limit = 20 } = dto;
    const skip = (page - 1) * limit;

    const where: any = { collegeId };

    // Date filter
    if (dto.fromDate && dto.toDate) {
      const from = this.dateOnly(dto.fromDate);
      const to = this.dateOnly(dto.toDate);
      to.setUTCHours(23, 59, 59, 999);
      where.date = { gte: from, lte: to };
    } else if (dto.date) {
      where.date = this.dateOnly(dto.date);
    }

    // Status filter
    if (dto.status) where.status = dto.status;

    // Staff filter (original or substitute)
    if (dto.staffId) {
      where.OR = [{ originalStaffId: dto.staffId }, { substituteStaffId: dto.staffId }];
    }

    if (dto.courseOfferingId) where.courseOfferingId = dto.courseOfferingId;
    if (dto.semesterId) where.semesterId = dto.semesterId;

    const [rows, total] = await Promise.all([
      this.prisma.substituteAssignment.findMany({
        where,
        orderBy: [{ date: 'desc' }, { period: 'asc' }, { createdAt: 'asc' }],
        skip,
        take: limit,
        include: {
          originalStaff: { select: { id: true, name: true, employeeId: true } },
          substituteStaff: { select: { id: true, name: true, employeeId: true } },
          subject: { select: { id: true, name: true, code: true } },
        },
      }),
      this.prisma.substituteAssignment.count({ where }),
    ]);

    const items = rows.map((r) => ({
      id: r.id,
      date: r.date.toISOString().split('T')[0],
      period: r.period,
      status: r.status,
      subjectName: r.subject.name,
      subjectCode: r.subject.code,
      originalTeacher: r.originalStaff.name,
      substituteTeacher: r.substituteStaff.name,
      reason: r.reason ?? undefined,
      createdAt: r.createdAt.toISOString(),
    }));

    return {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      items,
    };
  }

  // ────────────────────────────────────────────────────────────────
  //  MINE — faculty view of own substitutions
  // ────────────────────────────────────────────────────────────────
  async mine(user: JwtUser, dto: ListSubstitutionsDto, overrideCollegeId?: string): Promise<SubstitutionsPageDto> {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    // Use explicit staffId if provided, otherwise resolve from user's linked staff profile
    let staffId = dto.staffId;
    if (!staffId) {
      const staff = await this.prisma.staff.findFirst({ where: { collegeId, userId: user.id }, select: { id: true } });
      if (!staff) return { items: [], total: 0, page: dto.page ?? 1, limit: dto.limit ?? 20, totalPages: 0 };
      staffId = staff.id;
    }

    return this.list(
      user,
      { ...dto, staffId },
      overrideCollegeId,
    );
  }

  // ────────────────────────────────────────────────────────────────
  //  REPORT — substitute coverage vs attendance marked
  // ────────────────────────────────────────────────────────────────
  async getSubstituteCoverageReport(
    user: JwtUser,
    dto: SubstituteCoverageReportQueryDto,
    overrideCollegeId?: string,
  ): Promise<SubstituteCoverageReportDto> {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    // Build where for substitute assignments
    const where: any = { collegeId };
    if (dto.fromDate && dto.toDate) {
      const from = this.dateOnly(dto.fromDate);
      const to = this.dateOnly(dto.toDate);
      to.setUTCHours(23, 59, 59, 999);
      where.date = { gte: from, lte: to };
    } else if (dto.date) {
      where.date = this.dateOnly(dto.date);
    }
    if (dto.courseOfferingId) where.courseOfferingId = dto.courseOfferingId;
    if (dto.semesterId) where.semesterId = dto.semesterId;
    if (dto.subjectId) where.subjectId = dto.subjectId;
    if (dto.staffId) {
      where.OR = [{ originalStaffId: dto.staffId }, { substituteStaffId: dto.staffId }];
    }

    const assignments = await this.prisma.substituteAssignment.findMany({
      where,
      orderBy: [{ date: 'asc' }, { period: 'asc' }],
      include: {
        courseOffering: { include: { course: { select: { name: true } } } },
        semester: true,
        subject: true,
        originalStaff: true,
        substituteStaff: true,
      },
    });

    // Collect unique (subjectId, date, period) combos to fetch attendance in one query
    const combos = new Map<string, any>();
    for (const a of assignments) {
      const key = `${a.subjectId}|${a.date.toISOString().split('T')[0]}|${a.period}`;
      if (!combos.has(key)) {
        combos.set(key, a);
      }
    }

    const comboKeys = Array.from(combos.keys());
    const attendanceByKey = new Map<string, any[]>();
    if (comboKeys.length > 0) {
      // Query periodAttendance for all matching combos
      const orConditions = comboKeys.map((key) => {
        const [subjectId, dateStr, periodStr] = key.split('|');
        return {
          collegeId,
          subjectId,
          date: new Date(dateStr + 'T00:00:00.000Z'),
          period: parseInt(periodStr, 10),
        };
      });

      const attendanceRecords = await this.prisma.periodAttendance.findMany({
        where: { OR: orConditions },
        select: { subjectId: true, date: true, period: true, status: true, markedBy: true },
      });

      for (const rec of attendanceRecords) {
        const key = `${rec.subjectId}|${rec.date.toISOString().split('T')[0]}|${rec.period}`;
        if (!attendanceByKey.has(key)) attendanceByKey.set(key, []);
        attendanceByKey.get(key)!.push(rec);
      }
    }

    // Build report items
    const items: SubstituteCoverageReportItemDto[] = [];
    for (const a of assignments) {
      const key = `${a.subjectId}|${a.date.toISOString().split('T')[0]}|${a.period}`;
      const records = attendanceByKey.get(key) ?? [];
      const presentCount = records.filter((r) => r.status === 'PRESENT').length;
      const absentCount = records.filter((r) => r.status === 'ABSENT').length;
      const lateCount = records.filter((r) => r.status === 'LATE').length;

      // Use the markedBy from the first attendance record (or substitute staff if none marked)
      const markedByRecord = records[0];
      const attendanceMarkedBy = markedByRecord?.markedBy ?? a.substituteStaffId;

      items.push({
        date: a.date.toISOString().split('T')[0],
        courseOfferingId: a.courseOfferingId,
        courseOfferingName: a.courseOffering?.course?.name ?? '',
        semesterId: a.semesterId,
        semesterName: a.semester?.name ?? '',
        period: a.period,
        subjectId: a.subjectId,
        subjectName: a.subject?.name ?? '',
        subjectCode: a.subject?.code ?? '',
        scheduledTeacherId: a.originalStaffId,
        scheduledTeacherName: a.originalStaff?.name ?? '',
        coverTeacherId: a.substituteStaffId,
        coverTeacherName: a.substituteStaff?.name ?? '',
        attendanceMarkedBy,
        attendanceMarkedByName: markedByRecord?.markedBy
          ? (await this.prisma.staff.findFirst({ where: { id: markedByRecord.markedBy }, select: { name: true } }))?.name ?? ''
          : a.substituteStaff?.name ?? '',
        totalStudents: records.length,
        presentCount,
        absentCount,
        lateCount,
      });
    }

    return { items, total: items.length };
  }

  // ────────────────────────────────────────────────────────────────
  //  CANCEL
  // ────────────────────────────────────────────────────────────────
  async cancel(user: JwtUser, id: string, overrideCollegeId?: string) {
    await this.assertAdmin(user);
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const assignment = await this.prisma.substituteAssignment.findFirst({ where: { id, collegeId } });
    if (!assignment) throw new NotFoundException('Substitute assignment not found');
    if (assignment.status !== 'ASSIGNED') throw new ConflictException(`Assignment is already ${assignment.status.toLowerCase()}`);
    const updated = await this.prisma.substituteAssignment.update({
      where: { id },
      data: { status: 'CANCELLED', cancelledBy: user.id, cancelledAt: new Date() },
    });
    await this.prisma.auditLog.create({
      data: { actorId: user.id, action: 'substitution.cancelled', targetType: 'SubstituteAssignment', targetId: id, metadata: { collegeId } },
    });
    return updated;
  }
}


