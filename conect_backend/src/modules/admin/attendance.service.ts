import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { AttendanceStatus } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';


@Injectable()
export class AttendanceService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private startOfDay(dateStr: string) {
    const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateStr ?? '');
    if (!match) throw new BadRequestException('Date must use YYYY-MM-DD format.');
    const date = new Date(Number(match[1]), Number(match[2]) - 1, Number(match[3]));
    if (
      date.getFullYear() !== Number(match[1]) ||
      date.getMonth() !== Number(match[2]) - 1 ||
      date.getDate() !== Number(match[3])
    ) {
      throw new BadRequestException('Date is not valid.');
    }
    return date;
  }

  private attendanceSession(value?: string): 'MORNING' | 'EVENING' {
    const session = String(value ?? 'MORNING').trim().toUpperCase();
    if (session !== 'MORNING' && session !== 'EVENING') {
      throw new BadRequestException('Session must be MORNING or EVENING.');
    }
    return session;
  }

  async teacherAttendanceRecords(
    user: JwtUser,
    filters: {
      date?: string;
      teacherId?: string;
      department?: string;
      session?: string;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const session = this.attendanceSession(filters.session);
    const today = new Date();
    const defaultDate = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`;
    const date = this.startOfDay(filters.date ?? defaultDate);
    const next = new Date(date);
    next.setDate(next.getDate() + 1);
    const [profiles, school] = await Promise.all([
      this.prisma.teacherProfile.findMany({
        where: { schoolId, status: 'ACTIVE' },
        include: {
          user: {
            select: {
              id: true,
              name: true,
              email: true,
              staffProfile: { select: { department: true } },
            },
          },
        },
        orderBy: { employeeNo: 'asc' },
      }),
      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: { teacherAttendanceLateAfter: true },
      }),
    ]);

    const teachers = profiles.map((profile) => ({
      id: profile.user.id,
      name: profile.user.name,
      email: profile.user.email,
      employeeNo: profile.employeeNo,
      department: profile.user.staffProfile?.department?.trim() ||
          profile.specialization?.trim() || 'Unassigned',
    }));
    const departments = [...new Set(teachers.map((teacher) => teacher.department))]
      .sort((a, b) => a.localeCompare(b));
    const visibleTeachers = teachers.filter((teacher) =>
      (!filters.teacherId || teacher.id === filters.teacherId) &&
      (!filters.department || teacher.department === filters.department),
    );
    const visibleIds = visibleTeachers.map((teacher) => teacher.id);
    const attendance = visibleIds.length
      ? await this.prisma.teacherAttendance.findMany({
          where: {
            schoolId,
            teacherId: { in: visibleIds },
            date: { gte: date, lt: next },
            session,
          },
        })
      : [];
    const recordByTeacher = new Map(attendance.map((record) => [record.teacherId, record]));
    const items = visibleTeachers.map((teacher) => {
      const record = recordByTeacher.get(teacher.id);
      return {
        teacher,
        id: record?.id ?? null,
        date: date.toISOString(),
        session,
        status: record?.status ?? 'UNMARKED',
        checkIn: record?.checkIn?.toISOString() ?? null,
        checkOut: record?.checkOut?.toISOString() ?? null,
      };
    });
    const count = (status: string) => items.filter((item) => item.status === status).length;

    return {
      date: date.toISOString(),
      lateAfter: school?.teacherAttendanceLateAfter ?? '09:00',
      teachers,
      departments,
      stats: {
        total: items.length,
        present: count('PRESENT'),
        absent: count('ABSENT'),
        late: count('LATE'),
        unmarked: count('UNMARKED'),
      },
      items,
    };
  }

  async markTeacherAttendance(
    user: JwtUser,
    input: {
      teacherId: string;
      date: string;
      session?: string;
      status: string;
      note?: string;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const teacherId = String(input?.teacherId ?? '').trim();
    const status = String(input?.status ?? '').trim().toUpperCase();
    const allowedStatuses = new Set(['PRESENT', 'ABSENT', 'LATE', 'LEAVE']);
    if (!teacherId) throw new BadRequestException('Teacher is required.');
    if (!allowedStatuses.has(status)) {
      throw new BadRequestException('Status must be Present, Absent, Late, or Leave.');
    }

    const date = this.startOfDay(input.date);
    const session = this.attendanceSession(input.session);
    const teacher = await this.prisma.teacherProfile.findFirst({
      where: { userId: teacherId, schoolId, status: 'ACTIVE' },
      select: { userId: true },
    });
    if (!teacher) throw new NotFoundException('Active teacher not found in this school.');
    const existing = await this.prisma.teacherAttendance.findUnique({
      where: { teacherId_date_session: { teacherId, date, session } },
      select: { schoolId: true },
    });
    if (existing && existing.schoolId !== schoolId) {
      throw new NotFoundException('Teacher attendance record not found in this school.');
    }

    const record = await this.prisma.teacherAttendance.upsert({
      where: { teacherId_date_session: { teacherId, date, session } },
      create: {
        schoolId,
        teacherId,
        date,
        session,
        status,
        note: input.note?.trim() || null,
      },
      update: {
        schoolId,
        session,
        status,
        note: input.note?.trim() || null,
        checkIn: null,
        checkOut: null,
      },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'teacher_attendance.marked_by_admin',
        targetType: 'TeacherAttendance',
        targetId: record.id,
        metadata: { teacherId, date: date.toISOString(), session, status },
      },
    });
    return { success: true, record };
  }

  async setTeacherAttendanceLateAfter(user: JwtUser, value: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const lateAfter = String(value ?? '').trim();
    if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(lateAfter)) {
      throw new BadRequestException('Late cutoff must use 24-hour HH:MM format.');
    }
    await this.prisma.school.update({
      where: { id: schoolId },
      data: { teacherAttendanceLateAfter: lateAfter },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'teacher_attendance.late_cutoff_updated',
        targetType: 'School',
        targetId: schoolId,
        metadata: { lateAfter },
      },
    });
    return { success: true, lateAfter };
  }

  async dashboard(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today.getTime() + 86400000);

    const [
      presentStudents,
      absentStudents,
      lateStudents,
      presentTeachers,
      absentTeachers,
      lateTeachers,
      totalTeachers,
      classes,
    ] = await Promise.all([
      this.prisma.attendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'PRESENT' },
      }),
      this.prisma.attendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'ABSENT' },
      }),
      this.prisma.attendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'LATE' },
      }),
      this.prisma.teacherAttendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'PRESENT' },
      }),
      this.prisma.teacherAttendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'ABSENT' },
      }),
      this.prisma.teacherAttendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'LATE' },
      }),
      this.prisma.teacherProfile.count({
        where: { schoolId, status: 'ACTIVE' },
      }),
      this.prisma.classRoom.findMany({
        where: { schoolId },
        orderBy: [{ name: 'asc' }, { section: 'asc' }],
      }),
    ]);

    // per-class today
    const classStats = await Promise.all(
      classes.map(async (c) => {
        const [present, absent] = await Promise.all([
          this.prisma.attendance.count({
            where: {
              schoolId,
              date: { gte: today, lt: tomorrow },
              status: 'PRESENT',
              student: { studentProfile: { classRoomId: c.id } },
            },
          }),
          this.prisma.attendance.count({
            where: {
              schoolId,
              date: { gte: today, lt: tomorrow },
              status: 'ABSENT',
              student: { studentProfile: { classRoomId: c.id } },
            },
          }),
        ]);
        const total = present + absent;
        return {
          id: c.id,
          label: `${c.name}-${c.section}`,
          present,
          absent,
          total,
          percent: total > 0 ? Math.round((present / total) * 100) : 0,
        };
      }),
    );

    return {
      stats: {
        presentStudents,
        absentStudents,
        lateStudents,
        presentTeachers,
        absentTeachers,
        lateTeachers,
        totalTeachers,
        totalClasses: classes.length,
      },
      classStats,
    };
  }

  async dailyForClass(
    user: JwtUser,
    classRoomId: string,
    dateStr: string,
    sessionValue?: string,
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const session = this.attendanceSession(sessionValue);
    const date = this.startOfDay(dateStr);
    const next = new Date(date.getTime() + 86400000);

    const classRoom = await this.prisma.classRoom.findFirst({
      where: { id: classRoomId, schoolId },
    });
    if (!classRoom) throw new NotFoundException('Class not found');

    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId, classRoomId, status: 'ACTIVE' },
      include: { user: true },
      orderBy: { rollNo: 'asc' },
    });

    const existing = await this.prisma.attendance.findMany({
      where: { schoolId, date: { gte: date, lt: next }, session },
    });
    const existingMap = new Map(existing.map((a) => [a.studentId, a]));

    return {
      date: date.toISOString(),
      session,
      classRoom: { id: classRoom.id, label: `${classRoom.name}-${classRoom.section}` },
      students: students.map((s) => {
        const rec = existingMap.get(s.userId);
        return {
          studentProfileId: s.id,
          studentUserId: s.userId,
          name: s.user.name,
          admissionNo: s.admissionNo,
          rollNo: s.rollNo,
          status: rec?.status ?? null,
          attendanceId: rec?.id ?? null,
          checkIn: rec?.checkIn?.toISOString() ?? null,
          checkOut: rec?.checkOut?.toISOString() ?? null,
        };
      }),
    };
  }

  async markDaily(
    user: JwtUser,
    body: {
      classRoomId: string;
      date: string;
      session?: string;
      records: { studentUserId: string; status: string }[];
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const session = this.attendanceSession(body.session);
    const date = this.startOfDay(body.date);
    const next = new Date(date.getTime() + 86400000);

    // Attendance is stored once per student, date, and session.
    let created = 0;
    let updated = 0;
    await this.prisma.$transaction(async (tx) => {
      for (const r of body.records) {
        const status = r.status as AttendanceStatus;
        const existing = await tx.attendance.findFirst({
          where: {
            schoolId,
            studentId: r.studentUserId,
            date: { gte: date, lt: next },
            session,
          },
        });
        if (existing) {
          await tx.attendance.update({
            where: { id: existing.id },
            data: { status },
          });
          updated++;
        } else {
          await tx.attendance.create({
            data: {
              schoolId,
              studentId: r.studentUserId,
              date,
              session,
              status,
              checkIn: r.status === 'PRESENT' || r.status === 'LATE' ? new Date() : null,
            },
          });
          created++;
        }
      }
      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'attendance.marked',
          targetType: 'Attendance',
          targetId: body.classRoomId,
          metadata: { date: date.toISOString(), session, created, updated },
        },
      });
    });
    return { created, updated, total: body.records.length };
  }

  async monthlyReport(user: JwtUser, classRoomId: string, monthStr: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const [year, month] = monthStr.split('-').map(Number);
    const start = new Date(year, month - 1, 1);
    const end = new Date(year, month, 1);

    const classRoom = await this.prisma.classRoom.findFirst({
      where: { id: classRoomId, schoolId },
    });
    if (!classRoom) throw new NotFoundException('Class not found');

    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId, classRoomId, status: 'ACTIVE' },
      include: { user: true },
      orderBy: { rollNo: 'asc' },
    });

    const records = await this.prisma.attendance.findMany({
      where: {
        schoolId,
        student: { studentProfile: { classRoomId } },
        date: { gte: start, lt: end },
      },
    });

    const byStudent = new Map<string, { present: number; absent: number; late: number; total: number }>();
    for (const r of records) {
      const cur = byStudent.get(r.studentId) ?? { present: 0, absent: 0, late: 0, total: 0 };
      cur.total++;
      if (r.status === 'PRESENT') cur.present++;
      else if (r.status === 'ABSENT') cur.absent++;
      else if (r.status === 'LATE') cur.late++;
      byStudent.set(r.studentId, cur);
    }

    return {
      month: monthStr,
      classRoom: { id: classRoom.id, label: `${classRoom.name}-${classRoom.section}` },
      rows: students.map((s) => {
        const st = byStudent.get(s.userId) ?? { present: 0, absent: 0, late: 0, total: 0 };
        return {
          studentProfileId: s.id,
          name: s.user.name,
          rollNo: s.rollNo,
          admissionNo: s.admissionNo,
          ...st,
          percent: st.total > 0 ? Math.round((st.present / st.total) * 100) : 0,
        };
      }),
    };
  }

  async corrections(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const records = await this.prisma.auditLog.findMany({
      where: {
        actorId: user.id,
        targetType: 'Attendance',
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
    return records.map((r) => ({
      id: r.id,
      action: r.action,
      metadata: r.metadata,
      createdAt: r.createdAt.toISOString(),
    }));
  }

  async correct(user: JwtUser, attendanceId: string, body: { status: string; note?: string }) {
    const { schoolId } = this.schoolScope.scope(user);
    const att = await this.prisma.attendance.findFirst({
      where: { id: attendanceId, schoolId },
    });
    if (!att) throw new NotFoundException('Attendance not found');

    const before = att.status;
    const status = body.status as AttendanceStatus;
    await this.prisma.attendance.update({
      where: { id: attendanceId },
      data: { status, checkIn: body.status === 'PRESENT' ? new Date() : att.checkIn },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'attendance.corrected',
        targetType: 'Attendance',
        targetId: attendanceId,
        metadata: {
          before,
          after: body.status,
          session: att.session,
          note: body.note ?? null,
        },
      },
    });
    return { success: true };
  }
}
