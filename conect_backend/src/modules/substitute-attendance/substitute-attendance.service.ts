import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AttendanceStatus } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class SubstituteAttendanceService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly schoolScope: SchoolScopeService,
    private readonly notifications: NotificationsService,
  ) {}

  private dateRange(dateText?: string) {
    const date = dateText ?? this.formatLocalDate(new Date());
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) {
      throw new BadRequestException('Date must use YYYY-MM-DD format');
    }
    const [year, month, day] = date.split('-').map(Number);
    const start = new Date(year, month - 1, day);
    if (
      Number.isNaN(start.getTime()) ||
      start.getFullYear() !== year ||
      start.getMonth() !== month - 1 ||
      start.getDate() !== day
    ) {
      throw new BadRequestException('Date is invalid');
    }
    const end = new Date(year, month - 1, day + 1);
    return { date, start, end };
  }

  private formatLocalDate(value: Date) {
    return `${value.getFullYear()}-${String(value.getMonth() + 1).padStart(2, '0')}-${String(value.getDate()).padStart(2, '0')}`;
  }

  private async attendanceCoverage(
    schoolId: string,
    assignments: Array<{ classRoomId: string; date: Date }>,
  ) {
    const coverage = new Map<string, number>();
    if (!assignments.length) return coverage;
    const classRoomIds = [...new Set(assignments.map((item) => item.classRoomId))];
    const { start, end } = this.dateRange(this.formatLocalDate(assignments[0].date));
    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId, classRoomId: { in: classRoomIds }, status: 'ACTIVE' },
      select: { userId: true, classRoomId: true },
    });
    if (!students.length) return coverage;
    const studentClass = new Map(students.map((item) => [item.userId, item.classRoomId] as const));
    const records = await this.prisma.attendance.findMany({
      where: {
        schoolId,
        studentId: { in: students.map((item) => item.userId) },
        date: { gte: start, lt: end },
        OR: [{ classRoomId: { in: classRoomIds } }, { classRoomId: null }],
      },
      select: { studentId: true, classRoomId: true },
    });
    const byClass = new Map<string, Set<string>>();
    for (const record of records) {
      const classRoomId = record.classRoomId ?? studentClass.get(record.studentId);
      if (!classRoomId || !classRoomIds.includes(classRoomId)) continue;
      const classStudents = byClass.get(classRoomId) ?? new Set<string>();
      classStudents.add(record.studentId);
      byClass.set(classRoomId, classStudents);
    }
    for (const [classRoomId, classStudents] of byClass) coverage.set(classRoomId, classStudents.size);
    return coverage;
  }

  private async classAndAbsentTeacher(schoolId: string, classRoomId: string, start: Date, end: Date) {
    const classRoom = await this.prisma.classRoom.findFirst({
      where: { id: classRoomId, schoolId },
      include: { classTeacher: { select: { id: true, name: true, email: true, status: true } } },
    });
    if (!classRoom) throw new NotFoundException('Class not found in this school');
    const originalTeacher = classRoom.classTeacher;
    if (!classRoom.classTeacherId || !originalTeacher) {
      throw new ConflictException('Assign a class teacher before arranging a substitute');
    }
    if (originalTeacher.status !== 'ACTIVE') {
      throw new ConflictException('The class teacher account is inactive');
    }
    const originalProfile = await this.prisma.teacherProfile.findFirst({
      where: { userId: classRoom.classTeacherId, schoolId, status: 'ACTIVE' },
      select: { id: true },
    });
    if (!originalProfile) throw new ConflictException('The class teacher profile is unavailable');
    const absence = await this.prisma.teacherAttendance.findFirst({
      where: {
        schoolId,
        teacherId: classRoom.classTeacherId,
        date: { gte: start, lt: end },
        status: { in: ['ABSENT', 'LEAVE'] },
      },
      select: { id: true, status: true },
    });
    if (!absence) {
      throw new ConflictException('The class teacher must be marked Absent or Leave for this date first');
    }
    return { classRoom, originalProfile, originalTeacher, absence };
  }

  async availableTeachers(admin: JwtUser, classRoomId: string, dateText?: string) {
    const { schoolId } = this.schoolScope.scope(admin);
    if (!classRoomId) throw new BadRequestException('classRoomId is required');
    const { date, start, end } = this.dateRange(dateText);
    const { classRoom, originalProfile, originalTeacher, absence } = await this.classAndAbsentTeacher(
      schoolId,
      classRoomId,
      start,
      end,
    );
    const teachers = await this.prisma.teacherProfile.findMany({
      where: {
        schoolId,
        status: 'ACTIVE',
        id: { not: originalProfile.id },
        user: { status: 'ACTIVE' },
      },
      include: { user: { select: { id: true, name: true, email: true } } },
      orderBy: { user: { name: 'asc' } },
    });
    const userIds = teachers.map((teacher) => teacher.userId);
    const [absentRows, assignedRows] = await Promise.all([
      userIds.length
        ? this.prisma.teacherAttendance.findMany({
            where: {
              schoolId,
              teacherId: { in: userIds },
              date: { gte: start, lt: end },
              status: { in: ['ABSENT', 'LEAVE'] },
            },
            select: { teacherId: true },
          })
        : Promise.resolve([]),
      this.prisma.substituteAttendanceAssignment.findMany({
        where: { schoolId, date: start, status: 'ASSIGNED' },
        select: { substituteTeacherId: true },
      }),
    ]);
    const unavailable = new Set([
      ...absentRows.map((row) => row.teacherId),
      ...assignedRows.map((row) => row.substituteTeacherId),
    ]);
    return {
      date,
      classRoom: {
        id: classRoom.id,
        name: classRoom.name,
        section: classRoom.section,
        academicYear: classRoom.academicYear,
      },
      originalTeacher: {
        id: originalTeacher.id,
        teacherProfileId: originalProfile.id,
        name: originalTeacher.name,
        email: originalTeacher.email,
        absenceStatus: absence.status,
      },
      teachers: teachers
        .filter((teacher) => !unavailable.has(teacher.userId))
        .map((teacher) => ({
          id: teacher.id,
          userId: teacher.userId,
          name: teacher.user.name,
          email: teacher.user.email,
          subjects: teacher.subjects,
        })),
    };
  }

  async assign(admin: JwtUser, body: { classRoomId: string; substituteTeacherProfileId: string; date?: string }) {
    const { schoolId } = this.schoolScope.scope(admin);
    if (!body?.classRoomId || !body?.substituteTeacherProfileId) {
      throw new BadRequestException('classRoomId and substituteTeacherProfileId are required');
    }
    const available = await this.availableTeachers(admin, body.classRoomId, body.date);
    const substitute = available.teachers.find((teacher) => teacher.id === body.substituteTeacherProfileId);
    if (!substitute) throw new ConflictException('Selected substitute teacher is not available for this date');
    const { start } = this.dateRange(body.date);
    let assignment;
    try {
      assignment = await this.prisma.substituteAttendanceAssignment.create({
        data: {
          schoolId,
          classRoomId: available.classRoom.id,
          originalTeacherId: available.originalTeacher.id,
          substituteTeacherId: substitute.userId,
          assignedById: admin.id,
          date: start,
        },
      });
    } catch (error: any) {
      if (error?.code === 'P2002') {
        throw new ConflictException('A substitute is already assigned to this class for that date');
      }
      throw error;
    }
    await this.prisma.auditLog.create({
      data: {
        actorId: admin.id,
        action: 'substitute_attendance.assigned',
        targetType: 'SubstituteAttendanceAssignment',
        targetId: assignment.id,
        details: `${substitute.name} assigned to ${available.classRoom.name}-${available.classRoom.section}`,
        metadata: {
          schoolId,
          date: available.date,
          classRoomId: available.classRoom.id,
          originalTeacherId: available.originalTeacher.id,
          substituteTeacherId: substitute.userId,
        },
      },
    });
    const admins = await this.prisma.user.findMany({
      where: { schoolId, status: 'ACTIVE', role: { in: ['ADMIN', 'SUPER_ADMIN'] } },
      select: { id: true },
    });
    await this.notifications.createNotifications(
      [...admins.map((item) => item.id), substitute.userId],
      {
        type: 'SUBSTITUTE_ASSIGNMENT_ASSIGNED',
        title: 'Substitute teacher assigned',
        message: `${substitute.name} is assigned to ${available.classRoom.name}-${available.classRoom.section} on ${available.date}.`,
        entityId: assignment.id,
        entityType: 'SUBSTITUTE_ATTENDANCE_ASSIGNMENT',
      },
    );
    return { ...assignment, classRoom: available.classRoom, originalTeacher: available.originalTeacher, substituteTeacher: substitute };
  }

  async adminAssignments(admin: JwtUser, dateText?: string) {
    const { schoolId } = this.schoolScope.scope(admin);
    const { date, start, end } = this.dateRange(dateText);
    const assignments = await this.prisma.substituteAttendanceAssignment.findMany({
      where: { schoolId, date: { gte: start, lt: end } },
      include: { classRoom: { select: { id: true, name: true, section: true, academicYear: true } } },
      orderBy: { createdAt: 'desc' },
    });
    if (!assignments.length) return { date, assignments: [] };
    const ids = [...new Set(assignments.flatMap((item) => [item.originalTeacherId, item.substituteTeacherId, item.assignedById]))];
    const [users, studentCounts, coverage] = await Promise.all([
      this.prisma.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true, email: true } }),
      this.prisma.studentProfile.groupBy({
        by: ['classRoomId'],
        where: { schoolId, classRoomId: { in: [...new Set(assignments.map((item) => item.classRoomId))] }, status: 'ACTIVE' },
        _count: { _all: true },
      }),
      this.attendanceCoverage(schoolId, assignments),
    ]);
    const userById = new Map(users.map((item) => [item.id, item] as const));
    const totalByClass = new Map(studentCounts.map((item) => [item.classRoomId, item._count._all] as const));
    return {
      date,
      assignments: assignments.map((item) => ({
        id: item.id,
        date: this.formatLocalDate(item.date),
        status: item.status,
        completedAt: item.completedAt,
        createdAt: item.createdAt,
        classRoom: item.classRoom,
        originalTeacher: userById.get(item.originalTeacherId),
        substituteTeacher: userById.get(item.substituteTeacherId),
        assignedBy: userById.get(item.assignedById),
        totalStudents: totalByClass.get(item.classRoomId) ?? 0,
        markedStudents: coverage.get(item.classRoomId) ?? 0,
      })),
    };
  }

  async teacherAssignments(teacher: JwtUser, dateText?: string) {
    const { schoolId } = this.schoolScope.scope(teacher);
    const { date, start, end } = this.dateRange(dateText);
    const assignments = await this.prisma.substituteAttendanceAssignment.findMany({
      where: { schoolId, substituteTeacherId: teacher.id, date: { gte: start, lt: end } },
      include: { classRoom: { select: { id: true, name: true, section: true, academicYear: true } } },
      orderBy: { createdAt: 'desc' },
    });
    const originalIds = [...new Set(assignments.map((item) => item.originalTeacherId))];
    const [users, studentCounts, coverage] = await Promise.all([
      originalIds.length
        ? this.prisma.user.findMany({ where: { id: { in: originalIds } }, select: { id: true, name: true } })
        : Promise.resolve([]),
      assignments.length
        ? this.prisma.studentProfile.groupBy({
            by: ['classRoomId'],
            where: { schoolId, classRoomId: { in: [...new Set(assignments.map((item) => item.classRoomId))] }, status: 'ACTIVE' },
            _count: { _all: true },
          })
        : Promise.resolve([]),
      this.attendanceCoverage(schoolId, assignments),
    ]);
    const userById = new Map(users.map((item) => [item.id, item] as const));
    const totalByClass = new Map(studentCounts.map((item) => [item.classRoomId, item._count._all] as const));
    return assignments.map((item) => ({
      id: item.id,
      date: this.formatLocalDate(item.date),
      status: item.status,
      completedAt: item.completedAt,
      classRoom: item.classRoom,
      originalTeacher: userById.get(item.originalTeacherId),
      totalStudents: totalByClass.get(item.classRoomId) ?? 0,
      markedStudents: coverage.get(item.classRoomId) ?? 0,
    }));
  }

  private async assignmentForTeacher(teacher: JwtUser, assignmentId: string) {
    const { schoolId } = this.schoolScope.scope(teacher);
    const assignment = await this.prisma.substituteAttendanceAssignment.findFirst({
      where: { id: assignmentId, schoolId, substituteTeacherId: teacher.id },
      include: { classRoom: { select: { id: true, name: true, section: true, academicYear: true } } },
    });
    if (!assignment) throw new NotFoundException('Substitute assignment not found');
    return assignment;
  }

  async roster(teacher: JwtUser, assignmentId: string) {
    const assignment = await this.assignmentForTeacher(teacher, assignmentId);
    const assignmentDate = this.formatLocalDate(assignment.date);
    const { start, end } = this.dateRange(assignmentDate);
    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId: assignment.schoolId, classRoomId: assignment.classRoomId, status: 'ACTIVE' },
      include: { user: { select: { id: true, name: true, email: true } } },
      orderBy: { rollNo: 'asc' },
    });
    const studentIds = students.map((item) => item.userId);
    const attendance = studentIds.length
      ? await this.prisma.attendance.findMany({
          where: {
            schoolId: assignment.schoolId,
            studentId: { in: studentIds },
            date: { gte: start, lt: end },
            OR: [{ classRoomId: assignment.classRoomId }, { classRoomId: null }],
          },
          orderBy: { createdAt: 'asc' },
        })
      : [];
    const recordByStudent = new Map<string, (typeof attendance)[number]>();
    for (const record of attendance) if (!recordByStudent.has(record.studentId)) recordByStudent.set(record.studentId, record);
    return {
      assignment: {
        id: assignment.id,
        date: assignmentDate,
        status: assignment.status,
        classRoom: assignment.classRoom,
      },
      students: students.map((student) => {
        const record = recordByStudent.get(student.userId);
        return {
          studentId: student.userId,
          name: student.user.name,
          email: student.user.email,
          rollNo: student.rollNo,
          status: record?.status ?? null,
          attendanceId: record?.id ?? null,
          markedById: record?.markedById ?? null,
          markedAt: record?.createdAt ?? null,
        };
      }),
    };
  }

  async mark(teacher: JwtUser, assignmentId: string, records: Array<{ studentId: string; status: string }>) {
    if (!Array.isArray(records) || records.length === 0) throw new BadRequestException('Select attendance for at least one student');
    const uniqueRecords = [...new Map(records.map((item) => [item?.studentId, item] as const)).values()];
    const validStatuses = new Set(['PRESENT', 'ABSENT', 'LATE']);
    if (uniqueRecords.some((item) => !item?.studentId || !validStatuses.has(item.status))) {
      throw new BadRequestException('Each student needs a valid Present, Absent, or Late status');
    }
    const assignment = await this.assignmentForTeacher(teacher, assignmentId);
    if (assignment.status === 'COMPLETED') throw new ConflictException('Attendance for this substitute assignment is already complete');
    const assignmentDate = this.formatLocalDate(assignment.date);
    const { start, end } = this.dateRange(assignmentDate);
    const ids = uniqueRecords.map((item) => item.studentId);
    const validStudents = await this.prisma.studentProfile.findMany({
      where: { schoolId: assignment.schoolId, classRoomId: assignment.classRoomId, status: 'ACTIVE', userId: { in: ids } },
      select: { userId: true },
    });
    if (validStudents.length !== ids.length) throw new ForbiddenException('One or more selected students are not in the assigned class');

    const result = await this.prisma.$transaction(async (tx) => {
      // Serialize marking attempts for this assignment, then append only missing rows.
      await tx.$queryRaw`SELECT "id" FROM "SubstituteAttendanceAssignment" WHERE "id" = ${assignment.id} FOR UPDATE`;
      let created = 0;
      let skippedExisting = 0;
      for (const item of uniqueRecords) {
        const existing = await tx.attendance.findFirst({
          where: {
            schoolId: assignment.schoolId,
            studentId: item.studentId,
            date: { gte: start, lt: end },
            OR: [{ classRoomId: assignment.classRoomId }, { classRoomId: null }],
          },
          select: { id: true },
        });
        if (existing) {
          skippedExisting++;
          continue;
        }
        const now = new Date();
        await tx.attendance.create({
          data: {
            schoolId: assignment.schoolId,
            studentId: item.studentId,
            date: start,
            status: item.status as AttendanceStatus,
            classRoomId: assignment.classRoomId,
            markedById: teacher.id,
            substituteAssignmentId: assignment.id,
            checkIn: item.status === 'PRESENT' || item.status === 'LATE' ? now : null,
            createdAt: now,
          },
        });
        created++;
      }
      const activeStudents = await tx.studentProfile.findMany({
        where: { schoolId: assignment.schoolId, classRoomId: assignment.classRoomId, status: 'ACTIVE' },
        select: { userId: true },
      });
      const activeStudentCount = activeStudents.length;
      const attendanceRows = activeStudentCount
        ? await tx.attendance.findMany({
            where: {
              schoolId: assignment.schoolId,
              studentId: { in: activeStudents.map((student) => student.userId) },
              date: { gte: start, lt: end },
              OR: [{ classRoomId: assignment.classRoomId }, { classRoomId: null }],
            },
            select: { studentId: true },
          })
        : [];
      const coveredStudentIds = new Set(attendanceRows.map((row) => row.studentId));
      const markedStudentCount = coveredStudentIds.size;
      let completedNow = false;
      if (activeStudentCount > 0 && markedStudentCount >= activeStudentCount) {
        const updated = await tx.substituteAttendanceAssignment.updateMany({
          where: { id: assignment.id, status: 'ASSIGNED' },
          data: { status: 'COMPLETED', completedAt: new Date() },
        });
        completedNow = updated.count === 1;
      }
      return { created, skippedExisting, activeStudentCount, markedStudentCount, completedNow };
    }, { isolationLevel: 'Serializable' });

    if (result.completedNow) {
      const admins = await this.prisma.user.findMany({
        where: { schoolId: assignment.schoolId, status: 'ACTIVE', role: { in: ['ADMIN', 'SUPER_ADMIN'] } },
        select: { id: true },
      });
      await this.notifications.createNotifications(admins.map((item) => item.id), {
        actorId: teacher.id,
        type: 'SUBSTITUTE_ATTENDANCE_COMPLETED',
        title: 'Substitute attendance completed',
        message: `Attendance was completed for ${assignment.classRoom.name}-${assignment.classRoom.section} on ${assignmentDate}.`,
        entityId: assignment.id,
        entityType: 'SUBSTITUTE_ATTENDANCE_ASSIGNMENT',
      });
      await this.prisma.auditLog.create({
        data: {
          actorId: teacher.id,
          action: 'substitute_attendance.completed',
          targetType: 'SubstituteAttendanceAssignment',
          targetId: assignment.id,
          details: `Substitute attendance completed for ${assignment.classRoom.name}-${assignment.classRoom.section}`,
          metadata: {
            schoolId: assignment.schoolId,
            date: assignmentDate,
            classRoomId: assignment.classRoomId,
            markedById: teacher.id,
            count: result.markedStudentCount,
          },
        },
      });
    }
    return {
      message: result.completedNow ? 'Attendance saved and assignment completed' : 'Attendance saved without changing existing records',
      ...result,
    };
  }
}
