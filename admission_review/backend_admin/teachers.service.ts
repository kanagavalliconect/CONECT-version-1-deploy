import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import * as bcrypt from 'bcrypt';

@Injectable()
export class TeachersService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  async list(user: JwtUser, search?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId };
    if (search) {
      where.OR = [
        { employeeNo: { contains: search, mode: 'insensitive' } },
        { user: { name: { contains: search, mode: 'insensitive' } } },
      ];
    }
    const items = await this.prisma.teacherProfile.findMany({
      where,
      include: { user: true },
      orderBy: { createdAt: 'desc' },
    });
    return items.map((t) => ({
      id: t.id,
      userId: t.userId,
      name: t.user.name,
      email: t.user.email,
      employeeNo: t.employeeNo,
      qualification: t.qualification,
      specialization: t.specialization,
      subjects: t.subjects,
      status: t.status,
    }));
  }

  async detail(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({
      where: { id, schoolId },
      include: { user: true },
    });
    if (!t) throw new NotFoundException('Teacher not found');
    return t;
  }

  async create(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const email = body.email?.trim().toLowerCase();
    if (!email) throw new ConflictException('Email required');
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException('Email already registered');
    const hashed = await bcrypt.hash(body.password || 'Welcome@123', 10);
    return this.prisma.$transaction(async (tx) => {
      const u = await tx.user.create({
        data: { email, password: hashed, name: body.name, role: 'TEACHER', schoolId },
      });
      const profile = await tx.teacherProfile.create({
        data: {
          schoolId,
          userId: u.id,
          employeeNo: body.employeeNo,
          qualification: body.qualification ?? null,
          specialization: body.specialization ?? null,
          joiningDate: body.joiningDate ? new Date(body.joiningDate) : null,
          subjects: body.subjects ?? [],
          classRoomIds: body.classRoomIds ?? [],
        },
      });
      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'teacher.created',
          targetType: 'TeacherProfile',
          targetId: profile.id,
        },
      });
      return { id: profile.id, userId: u.id };
    });
  }

  async update(user: JwtUser, id: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({ where: { id, schoolId } });
    if (!t) throw new NotFoundException('Teacher not found');
    return this.prisma.$transaction(async (tx) => {
      if (body.name) {
        await tx.user.update({ where: { id: t.userId }, data: { name: body.name } });
      }
      return tx.teacherProfile.update({
        where: { id },
        data: {
          ...(body.qualification !== undefined && { qualification: body.qualification }),
          ...(body.specialization !== undefined && { specialization: body.specialization }),
          ...(body.subjects && { subjects: body.subjects }),
          ...(body.classRoomIds && { classRoomIds: body.classRoomIds }),
          ...(body.status && { status: body.status }),
        },
      });
    });
  }

  async archive(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({ where: { id, schoolId } });
    if (!t) throw new NotFoundException('Teacher not found');
    return this.prisma.teacherProfile.update({
      where: { id },
      data: { status: 'INACTIVE' },
    });
  }

  // ── INDIVIDUAL PERFORMANCE ────────────────────────────
  async performance(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({
      where: { id, schoolId },
      include: { user: true },
    });
    if (!t) throw new NotFoundException('Teacher not found');

    const ninetyDaysAgo = new Date(Date.now() - 90 * 86400000);
    const attendance = await this.prisma.teacherAttendance.findMany({
      where: { schoolId, teacherId: t.userId, date: { gte: ninetyDaysAgo } },
    });
    const present = attendance.filter((a) => a.status === 'PRESENT').length;
    const late = attendance.filter((a) => a.status === 'LATE').length;
    const attendancePercent =
      attendance.length > 0 ? Math.round((present / attendance.length) * 100) : 0;

    // ── Workload
    const classes = await this.prisma.classRoom.findMany({
      where: { id: { in: t.classRoomIds } },
      select: { id: true, name: true, section: true },
    });
    const timetableCount = await this.prisma.timetable.count({
      where: { schoolId, teacherId: t.userId },
    });

    // ── Class results — exams in the teacher's classes
    const exams = await this.prisma.exam.findMany({
      where: {
        schoolId,
        classRoomId: { in: t.classRoomIds },
        published: true,
      },
      orderBy: { startDate: 'desc' },
      take: 6,
      include: { classRoom: { select: { name: true, section: true } } },
    });
    const examResultSummaries = await Promise.all(
      exams.map(async (e) => {
        const marks = await this.prisma.examMark.findMany({
          where: { examId: e.id },
        });
        const total = marks.reduce((s, m) => s + m.marksObtained, 0);
        const max = marks.reduce((s, m) => s + m.maxMarks, 0);
        const avg = max > 0 ? Math.round((total / max) * 100) : 0;
        return {
          examId: e.id,
          examName: e.name,
          classLabel: `${e.classRoom.name}-${e.classRoom.section}`,
          averagePercent: avg,
          studentsEvaluated: new Set(marks.map((m) => m.studentId)).size,
        };
      }),
    );

    // ── Monthly trend (last 6 months)
    const monthlyTrend: { month: string; attendancePercent: number }[] = [];
    for (let i = 5; i >= 0; i--) {
      const start = new Date();
      start.setMonth(start.getMonth() - i);
      start.setDate(1);
      start.setHours(0, 0, 0, 0);
      const end = new Date(start);
      end.setMonth(end.getMonth() + 1);

      const records = await this.prisma.teacherAttendance.findMany({
        where: { schoolId, teacherId: t.userId, date: { gte: start, lt: end } },
      });
      const p = records.filter((r) => r.status === 'PRESENT').length;
      monthlyTrend.push({
        month: `${start.getFullYear()}-${String(start.getMonth() + 1).padStart(2, '0')}`,
        attendancePercent: records.length > 0 ? Math.round((p / records.length) * 100) : 0,
      });
    }

    return {
      teacher: {
        id: t.id,
        name: t.user.name,
        employeeNo: t.employeeNo,
        specialization: t.specialization,
      },
      attendancePercent,
      totalDays: attendance.length,
      presentDays: present,
      lateDays: late,
      subjects: t.subjects,
      classes: classes.map((c) => ({
        id: c.id,
        label: `${c.name}-${c.section}`,
      })),
      workload: {
        classesCount: classes.length,
        timetablePeriods: timetableCount,
        subjectsCount: t.subjects.length,
      },
      examResults: examResultSummaries,
      monthlyTrend,
    };
  }

  // ── SCHOOL-WIDE PERFORMANCE DASHBOARD ─────────────────
  async performanceDashboard(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const ninetyDaysAgo = new Date(Date.now() - 90 * 86400000);

    const teachers = await this.prisma.teacherProfile.findMany({
      where: { schoolId, status: 'ACTIVE' },
      include: { user: true },
    });

    const stats = await Promise.all(
      teachers.map(async (t) => {
        const attendance = await this.prisma.teacherAttendance.findMany({
          where: { schoolId, teacherId: t.userId, date: { gte: ninetyDaysAgo } },
        });
        const present = attendance.filter((a) => a.status === 'PRESENT').length;
        const attendancePercent =
          attendance.length > 0 ? Math.round((present / attendance.length) * 100) : 0;

        const classes = await this.prisma.classRoom.count({
          where: { id: { in: t.classRoomIds } },
        });
        const periods = await this.prisma.timetable.count({
          where: { schoolId, teacherId: t.userId },
        });

        return {
          id: t.id,
          name: t.user.name,
          employeeNo: t.employeeNo,
          specialization: t.specialization,
          attendancePercent,
          totalDays: attendance.length,
          classesCount: classes,
          subjectsCount: t.subjects.length,
          timetablePeriods: periods,
        };
      }),
    );

    const schoolAvg =
      stats.length > 0
        ? Math.round(stats.reduce((s, x) => s + x.attendancePercent, 0) / stats.length)
        : 0;

    const topPerformers = [...stats]
      .sort((a, b) => b.attendancePercent - a.attendancePercent)
      .slice(0, 5);
    const atRisk = [...stats]
      .sort((a, b) => a.attendancePercent - b.attendancePercent)
      .slice(0, 5);

    return {
      schoolAverageAttendance: schoolAvg,
      totalTeachers: teachers.length,
      stats,
      topPerformers,
      atRisk,
    };
  }

  // ── CLASS RESULT ANALYSIS ─────────────────────────────
  async classResults(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const result = await Promise.all(
      classes.map(async (c) => {
        const exams = await this.prisma.exam.findMany({
          where: { schoolId, classRoomId: c.id, published: true },
          orderBy: { startDate: 'desc' },
          take: 5,
        });

        const examAverages = await Promise.all(
          exams.map(async (e) => {
            const marks = await this.prisma.examMark.findMany({
              where: { examId: e.id },
            });
            const total = marks.reduce((s, m) => s + m.marksObtained, 0);
            const max = marks.reduce((s, m) => s + m.maxMarks, 0);
            return {
              examId: e.id,
              name: e.name,
              averagePercent: max > 0 ? Math.round((total / max) * 100) : 0,
            };
          }),
        );

        const overall =
          examAverages.length > 0
            ? Math.round(
                examAverages.reduce((s, x) => s + x.averagePercent, 0) /
                  examAverages.length,
              )
            : 0;

        return {
          classId: c.id,
          classLabel: `${c.name}-${c.section}`,
          overallPercent: overall,
          exams: examAverages,
        };
      }),
    );

    return { classes: result };
  }

  // ── MONTHLY PERFORMANCE REPORT ────────────────────────
  async monthlyPerformance(user: JwtUser, monthStr: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const [year, month] = (monthStr || '').split('-').map(Number);
    const start = new Date(year || new Date().getFullYear(), (month || new Date().getMonth() + 1) - 1, 1);
    const end = new Date(start.getFullYear(), start.getMonth() + 1, 1);

    const teachers = await this.prisma.teacherProfile.findMany({
      where: { schoolId, status: 'ACTIVE' },
      include: { user: true },
    });

    const rows = await Promise.all(
      teachers.map(async (t) => {
        const records = await this.prisma.teacherAttendance.findMany({
          where: { schoolId, teacherId: t.userId, date: { gte: start, lt: end } },
        });
        const present = records.filter((r) => r.status === 'PRESENT').length;
        const late = records.filter((r) => r.status === 'LATE').length;
        const absent = records.filter((r) => r.status === 'ABSENT').length;
        return {
          teacherId: t.id,
          name: t.user.name,
          employeeNo: t.employeeNo,
          totalDays: records.length,
          present,
          late,
          absent,
          percent:
            records.length > 0 ? Math.round((present / records.length) * 100) : 0,
        };
      }),
    );

    return {
      month: `${start.getFullYear()}-${String(start.getMonth() + 1).padStart(2, '0')}`,
      rows,
    };
  }
}