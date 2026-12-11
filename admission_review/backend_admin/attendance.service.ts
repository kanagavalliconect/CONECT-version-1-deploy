import { Injectable, NotFoundException } from '@nestjs/common';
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
    const d = new Date(dateStr);
    d.setHours(0, 0, 0, 0);
    return d;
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
        totalClasses: classes.length,
      },
      classStats,
    };
  }

  async dailyForClass(user: JwtUser, classRoomId: string, dateStr: string) {
    const { schoolId } = this.schoolScope.scope(user);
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
      where: { schoolId, date: { gte: date, lt: next } },
    });
    const existingMap = new Map(existing.map((a) => [a.studentId, a]));

    return {
      date: date.toISOString(),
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
        };
      }),
    };
  }

  async markDaily(user: JwtUser, body: { classRoomId: string; date: string; records: { studentUserId: string; status: string }[] }) {
    const { schoolId } = this.schoolScope.scope(user);
    const date = this.startOfDay(body.date);
    const next = new Date(date.getTime() + 86400000);

    // Because the schema has no @@unique on (studentId, date), we handle manually:
    let created = 0;
    let updated = 0;
    await this.prisma.$transaction(async (tx) => {
      for (const r of body.records) {
        const status = r.status as AttendanceStatus;
        const existing = await tx.attendance.findFirst({
          where: { schoolId, studentId: r.studentUserId, date: { gte: date, lt: next } },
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
          metadata: { date: date.toISOString(), created, updated },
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
        metadata: { before, after: body.status, note: body.note ?? null },
      },
    });
    return { success: true };
  }
}