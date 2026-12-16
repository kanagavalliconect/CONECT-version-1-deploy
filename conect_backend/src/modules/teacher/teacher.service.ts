import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AttendanceStatus } from '@prisma/client';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class TeacherService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly schoolScope: SchoolScopeService,
    private readonly notifications: NotificationsService,
  ) {}

  private async getTeacher(user: JwtUser) {
    if (user.role !== 'TEACHER') {
      throw new ForbiddenException('Teacher access only');
    }

    const { schoolId } = this.schoolScope.scope(user);

    const teacher = await this.prisma.teacherProfile.findFirst({
      where: {
        userId: user.id,
        schoolId,
        status: 'ACTIVE',
      },
      include: {
        user: {
          select: {
            id: true,
            name: true,
            email: true,
          },
        },
      },
    });

    if (!teacher) {
      throw new NotFoundException('Active teacher profile not found');
    }

    return teacher;
  }

  private async getAssignedClass(
    user: JwtUser,
    classRoomId: string,
  ) {
    const teacher = await this.getTeacher(user);
    const classroom = await this.prisma.classRoom.findFirst({
      where: {
        id: classRoomId,
        schoolId: teacher.schoolId,
      },
    });

    if (!classroom) {
      throw new NotFoundException('Classroom not found');
    }

    // Teachers can be assigned through the profile, as class teacher, or
    // through the subject/timetable assignment flows. Keep this check aligned
    // with the classes shown in the teacher app.
    const isAssigned =
      teacher.classRoomIds.includes(classRoomId) ||
      classroom.classTeacherId === user.id ||
      Boolean(
        await this.prisma.classSubject.findFirst({
          where: {
            classRoomId,
            teacherProfileId: teacher.id,
            isActive: true,
          },
          select: { id: true },
        }),
      ) ||
      Boolean(
        await this.prisma.timetable.findFirst({
          where: {
            schoolId: teacher.schoolId,
            classRoomId,
            teacherId: user.id,
          },
          select: { id: true },
        }),
      );

    if (!isAssigned) {
      throw new ForbiddenException(
        'You are not assigned to this class',
      );
    }

    return { teacher, classroom };
  }

  async profile(user: JwtUser) {
    const teacher = await this.getTeacher(user);

    return {
      id: teacher.id,
      userId: teacher.userId,
      name: teacher.user.name,
      email: teacher.user.email,
      employeeNo: teacher.employeeNo,
      qualification: teacher.qualification,
      specialization: teacher.specialization,
      joiningDate: teacher.joiningDate,
      subjects: teacher.subjects,
      classRoomIds: teacher.classRoomIds,
      status: teacher.status,
    };
  }

  async classes(user: JwtUser) {
    const teacher = await this.getTeacher(user);

    const classes = await this.prisma.classRoom.findMany({
      where: {
        schoolId: teacher.schoolId,
        OR: [
          { id: { in: teacher.classRoomIds } },
          { classTeacherId: user.id },
          {
            classSubjects: {
              some: {
                teacherProfileId: teacher.id,
                isActive: true,
              },
            },
          },
          {
            timetables: {
              some: {
                teacherId: user.id,
              },
            },
          },
        ],
      },
      include: {
        students: {
          where: { status: 'ACTIVE' },
          select: { id: true },
        },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    return classes.map((item) => ({
      id: item.id,
      name: item.name,
      section: item.section,
      academicYear: item.academicYear,
      studentCount: item.students.length,
    }));
  }

  private localAttendanceDay(now = new Date()) {
    return new Date(now.getFullYear(), now.getMonth(), now.getDate());
  }

  private minutesOfDay(date: Date) {
    return date.getHours() * 60 + date.getMinutes();
  }

  private cutoffMinutes(value: string) {
    const [hours, minutes] = value.split(':').map(Number);
    return hours * 60 + minutes;
  }

  async getSelfAttendance(user: JwtUser) {
    const teacher = await this.getTeacher(user);
    const today = this.localAttendanceDay();
    const [record, school] = await Promise.all([
      this.prisma.teacherAttendance.findUnique({
        where: { teacherId_date: { teacherId: user.id, date: today } },
      }),
      this.prisma.school.findUnique({
        where: { id: teacher.schoolId },
        select: { teacherAttendanceLateAfter: true },
      }),
    ]);

    return {
      date: today.toISOString(),
      lateAfter: school?.teacherAttendanceLateAfter ?? '09:00',
      record,
    };
  }

  async markSelfAttendance(user: JwtUser, requestedStatus: string) {
    const teacher = await this.getTeacher(user);
    const status = requestedStatus.trim().toUpperCase();
    if (!['PRESENT', 'ABSENT'].includes(status)) {
      throw new BadRequestException('Choose Present or Absent.');
    }

    const now = new Date();
    const date = this.localAttendanceDay(now);
    const school = await this.prisma.school.findUnique({
      where: { id: teacher.schoolId },
      select: { teacherAttendanceLateAfter: true },
    });
    const lateAfter = school?.teacherAttendanceLateAfter ?? '09:00';
    const recordedStatus = status === 'PRESENT' &&
        this.minutesOfDay(now) > this.cutoffMinutes(lateAfter)
      ? 'LATE'
      : status;

    try {
      const record = await this.prisma.teacherAttendance.create({
        data: {
          schoolId: teacher.schoolId,
          teacherId: user.id,
          date,
          status: recordedStatus,
          checkIn: status === 'PRESENT' ? now : null,
        },
      });

      return { success: true, date: date.toISOString(), lateAfter, record };
    } catch (error) {
      if ((error as any)?.code === 'P2002') {
        throw new ConflictException('Your attendance has already been marked for today.');
      }
      throw error;
    }
  }

  async checkoutSelfAttendance(user: JwtUser) {
    const teacher = await this.getTeacher(user);
    const date = this.localAttendanceDay();
    const existing = await this.prisma.teacherAttendance.findUnique({
      where: { teacherId_date: { teacherId: user.id, date } },
    });
    if (!existing || !existing.checkIn || existing.status === 'ABSENT') {
      throw new ConflictException('Mark Present before checking out.');
    }
    if (existing.checkOut) {
      throw new ConflictException('Your check-out has already been recorded for today.');
    }

    const checkOut = new Date();
    // Atomic conditional update prevents simultaneous taps from overwriting a checkout.
    const updated = await this.prisma.teacherAttendance.updateMany({
      where: {
        id: existing.id,
        schoolId: teacher.schoolId,
        teacherId: user.id,
        checkOut: null,
      },
      data: { checkOut },
    });
    if (updated.count !== 1) {
      throw new ConflictException('Your check-out has already been recorded for today.');
    }
    const record = await this.prisma.teacherAttendance.findUnique({
      where: { id: existing.id },
    });
    return { success: true, date: date.toISOString(), record };
  }


async subjects(user: JwtUser) {
  const teacher = await this.getTeacher(user);

  const timetableEntries = await this.prisma.timetable.findMany({
    where: {
      schoolId: teacher.schoolId,
      teacherId: user.id,
      classRoomId: { in: teacher.classRoomIds },
    },
    select: {
      subject: true,
      classRoom: {
        select: {
          id: true,
          name: true,
          section: true,
          academicYear: true,
        },
      },
    },
  });

  const subjectMap = new Map<
    string,
    {
      name: string;
      classes: {
        id: string;
        name: string;
        section: string;
        academicYear: string;
      }[];
    }
  >();

  // Include subjects assigned in the teacher profile.
  for (const subject of teacher.subjects) {
    subjectMap.set(subject, {
      name: subject,
      classes: [],
    });
  }

  // Add class assignments from the timetable.
  for (const entry of timetableEntries) {
    const subject = entry.subject;

    if (!subjectMap.has(subject)) {
      subjectMap.set(subject, {
        name: subject,
        classes: [],
      });
    }

    const assignment = subjectMap.get(subject)!;

    if (!assignment.classes.some(
      (classRoom) => classRoom.id === entry.classRoom.id,
    )) {
      assignment.classes.push({
        id: entry.classRoom.id,
        name: entry.classRoom.name,
        section: entry.classRoom.section,
        academicYear: entry.classRoom.academicYear,
      });
    }
  }

  return {
    // Keep this as strings for existing homework dropdowns.
    subjects: Array.from(subjectMap.keys()),

    // Detailed information for the My Subjects screen.
    subjectAssignments: Array.from(subjectMap.values()),
    totalSubjects: subjectMap.size,
  };
}


 
  async timetable(user: JwtUser, dayOfWeek?: string) {
    const teacher = await this.getTeacher(user);

    const day = dayOfWeek !== undefined
      ? Number(dayOfWeek)
      : undefined;

    if (
      day !== undefined &&
      (!Number.isInteger(day) || day < 1 || day > 7)
    ) {
      throw new BadRequestException('dayOfWeek must be between 1 and 7');
    }

    const plans = await this.prisma.timetablePlan.findMany({
      where: {
        schoolId: teacher.schoolId,
        status: 'PUBLISHED',
        allocations: { array_contains: [{ teacherId: user.id }] },
      },
      include: {
        classRoom: { select: { id: true, name: true, section: true } },
      },
    });
    return plans.flatMap((plan) =>
      ((plan.allocations as any[]) ?? [])
        .filter((entry) => entry.teacherId === user.id && (day === undefined || Number(entry.dayOfWeek) === day))
        .map((entry) => ({
          id: entry.id ?? `${plan.id}:${entry.dayOfWeek}:${entry.period}`,
          classRoomId: plan.classRoomId,
          dayOfWeek: Number(entry.dayOfWeek),
          period: Number(entry.period),
          subject: String(entry.subject ?? ''),
          teacherId: user.id,
          startTime: String(entry.startTime ?? ''),
          endTime: String(entry.endTime ?? ''),
          room: entry.room ?? null,
          classRoom: plan.classRoom,
        })),
    ).sort((a, b) => a.dayOfWeek - b.dayOfWeek || a.period - b.period);
  }

  async dashboard(user: JwtUser) {
    const teacher = await this.getTeacher(user);

    const [
      classes,
      timetablePeriods,
      assignments,
      pendingReviews,
      exams,
    ] = await Promise.all([
      this.prisma.classRoom.count({
        where: {
          id: { in: teacher.classRoomIds },
          schoolId: teacher.schoolId,
        },
      }),

      this.prisma.timetable.count({
        where: {
          schoolId: teacher.schoolId,
          teacherId: user.id,
        },
      }),

      this.prisma.homeworkAssignment.count({
        where: {
          schoolId: teacher.schoolId,
          classRoomId: { in: teacher.classRoomIds },
        },
      }),

      this.prisma.homeworkSubmission.count({
        where: {
          assignment: {
            schoolId: teacher.schoolId,
            classRoomId: { in: teacher.classRoomIds },
          },
          status: 'SUBMITTED',
        },
      }),

      this.prisma.exam.count({
        where: {
          schoolId: teacher.schoolId,
          classRoomId: { in: teacher.classRoomIds },
        },
      }),
    ]);

    return {
      teacher: {
        name: teacher.user.name,
        employeeNo: teacher.employeeNo,
      },
      summary: {
        totalClasses: classes,
        totalSubjects: teacher.subjects.length,
        timetablePeriods,
        totalHomework: assignments,
        pendingReviews,
        totalExams: exams,
      },
    };
  }

  async homework(user: JwtUser) {
    const teacher = await this.getTeacher(user);

    return this.prisma.homeworkAssignment.findMany({
      where: {
        schoolId: teacher.schoolId,
        // Include assignments created by this teacher even when the class was
        // granted through class-teacher or subject assignment rather than the
        // profile's classRoomIds list. Keep the school boundary on the query.
        OR: [
          { classRoomId: { in: teacher.classRoomIds } },
          { teacherId: user.id },
          { assignedTeacherId: user.id },
        ],
      },
      include: {
        classRoom: {
          select: {
            name: true,
            section: true,
          },
        },
        _count: {
          select: { submissions: true },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createHomework(user: JwtUser, body: any) {
    const { teacher, classroom } = await this.getAssignedClass(
      user,
      body.classRoomId,
    );

    if (
      !body.title?.trim() ||
      !body.subject?.trim() ||
      !body.description?.trim() ||
      !body.dueDate
    ) {
      throw new BadRequestException(
        'Title, subject, description and dueDate are required',
      );
    }

    const dueDate = new Date(body.dueDate);

    if (Number.isNaN(dueDate.getTime())) {
      throw new BadRequestException('Invalid dueDate');
    }

    const assignment = await this.prisma.homeworkAssignment.create({
      data: {
        schoolId: teacher.schoolId,
        teacherId: user.id,
        assignedTeacherId: user.id,
        classRoomId: classroom.id,
        title: body.title.trim(),
        subject: body.subject.trim(),
        description: body.description.trim(),
        dueDate,
        attachmentUrl: body.attachmentUrl ?? null,
        attachmentName: body.attachmentName ?? null,
      },
    });

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId: teacher.schoolId,
        classRoomId: classroom.id,
        status: 'ACTIVE',
      },
      select: { userId: true },
    });
    const studentIds = students.map((student) => student.userId);
    const parents = studentIds.length
      ? await this.prisma.parentChild.findMany({
          where: { childId: { in: studentIds } },
          select: { parentId: true },
        })
      : [];
    await this.notifications.createNotifications(
      [...studentIds, ...parents.map((parent) => parent.parentId)],
      {
        actorId: user.id,
        type: 'HOMEWORK_ASSIGNED',
        title: `New homework: ${assignment.title}`,
        message: `Your teacher assigned ${assignment.subject}. Due ${dueDate.toLocaleDateString('en-US')}.`,
        entityId: assignment.id,
        entityType: 'HOMEWORK',
      },
    );

    return assignment;
  }

  async updateHomework(
    user: JwtUser,
    id: string,
    body: any,
  ) {
    const teacher = await this.getTeacher(user);

    const assignment =
      await this.prisma.homeworkAssignment.findFirst({
        where: {
          id,
          schoolId: teacher.schoolId,
          classRoomId: { in: teacher.classRoomIds },
          OR: [
            { assignedTeacherId: user.id },
            { assignedTeacherId: null, teacherId: user.id },
          ],
        },
      });

    if (!assignment) {
      throw new NotFoundException('Homework assignment not found');
    }

    if (
      body.subject &&
      teacher.subjects.length > 0 &&
      !teacher.subjects.includes(body.subject)
    ) {
      throw new ForbiddenException(
        'You are not assigned to this subject',
      );
    }

    const dueDate = body.dueDate
      ? new Date(body.dueDate)
      : undefined;

    if (dueDate && Number.isNaN(dueDate.getTime())) {
      throw new BadRequestException('Invalid dueDate');
    }

    return this.prisma.homeworkAssignment.update({
      where: { id },
      data: {
        ...(body.title !== undefined && { title: body.title }),
        ...(body.subject !== undefined && { subject: body.subject }),
        ...(body.description !== undefined && {
          description: body.description,
        }),
        ...(dueDate && { dueDate }),
        ...(body.attachmentUrl !== undefined && {
          attachmentUrl: body.attachmentUrl,
        }),
        ...(body.attachmentName !== undefined && {
          attachmentName: body.attachmentName,
        }),
      },
    });
  }

  async deleteHomework(user: JwtUser, id: string) {
    const teacher = await this.getTeacher(user);

    const assignment =
      await this.prisma.homeworkAssignment.findFirst({
        where: {
          id,
          schoolId: teacher.schoolId,
          classRoomId: { in: teacher.classRoomIds },
          OR: [
            { assignedTeacherId: user.id },
            { assignedTeacherId: null, teacherId: user.id },
          ],
        },
      });

    if (!assignment) {
      throw new NotFoundException('Homework assignment not found');
    }

    return this.prisma.homeworkAssignment.delete({
      where: { id },
    });
  }

  async submissions(user: JwtUser, assignmentId: string) {
    const teacher = await this.getTeacher(user);

    const assignment =
      await this.prisma.homeworkAssignment.findFirst({
        where: {
          id: assignmentId,
          schoolId: teacher.schoolId,
          classRoomId: { in: teacher.classRoomIds },
        },
      });

    if (!assignment) {
      throw new NotFoundException('Homework assignment not found');
    }

    return this.prisma.homeworkSubmission.findMany({
  where: { assignmentId },
  include: {
    student: {
      select: {
        id: true,
        name: true,
        email: true,
      },
    },
    attachments: true,
  },
  orderBy: {
    submittedAt: 'desc',
  },
});

  }


async submitExamSubject(
  user: JwtUser,
  examId: string,
  subjectId: string,
) {
  const teacher = await this.prisma.user.findFirst({
    where: {
      id: user.id,
      role: 'TEACHER',
      status: 'ACTIVE',
    },
    select: {
      id: true,
      schoolId: true,
    },
  });

  if (!teacher) {
    throw new NotFoundException('Teacher not found');
  }

  const subject = await this.prisma.examSubject.findFirst({
    where: {
      id: subjectId,
      examId,
      teacherId: user.id,
      exam: {
        schoolId: teacher.schoolId,
        published: false,
      },
    },
    include: {
      exam: true,
    },
  });

  if (!subject) {
    throw new NotFoundException(
      'Assigned exam subject not found',
    );
  }

  if (
    subject.status === 'SUBMITTED' ||
    subject.status === 'VERIFIED'
  ) {
    throw new BadRequestException(
      'This subject has already been submitted',
    );
  }

  const students = await this.prisma.studentProfile.findMany({
    where: {
      schoolId: teacher.schoolId,
      classRoomId: subject.exam.classRoomId,
      status: 'ACTIVE',
    },
    select: {
      id: true,
    },
  });

  if (students.length === 0) {
    throw new BadRequestException(
      'No active students found in this class',
    );
  }

  const studentIds = students.map((student) => student.id);

  const marks = await this.prisma.examMark.findMany({
    where: {
      examId,
      subject: subject.subjectName,
      studentId: {
        in: studentIds,
      },
    },
    select: {
      studentId: true,
      marksObtained: true,
      maxMarks: true,
    },
  });

  if (marks.length !== students.length) {
    throw new BadRequestException(
      `Marks are missing for ${students.length - marks.length} student(s)`,
    );
  }

  const invalidMarks = marks.some(
    (mark) =>
      mark.marksObtained < 0 ||
      mark.marksObtained > subject.maxMarks ||
      mark.maxMarks !== subject.maxMarks,
  );

  if (invalidMarks) {
    throw new BadRequestException(
      'Some marks are outside the configured limits',
    );
  }

  await this.prisma.$transaction(async (tx) => {
    await tx.examSubject.update({
      where: {
        id: subjectId,
      },
      data: {
        status: 'SUBMITTED',
        submittedAt: new Date(),
        verifiedBy: null,
        verifiedAt: null,
      },
    });

    await tx.exam.update({
      where: {
        id: examId,
      },
      data: {
        workflowStatus: 'IN_PROGRESS',
      },
    });

    await tx.auditLog.create({
      data: {
        actorId: user.id,
        action: 'teacher.exam_subject_submitted',
        targetType: 'ExamSubject',
        targetId: subjectId,
        metadata: {
          examId,
          subjectName: subject.subjectName,
          marksCount: marks.length,
        },
      },
    });
  });

  return {
    success: true,
    message: 'Subject marks submitted for class teacher verification',
    subjectId,
    subjectName: subject.subjectName,
    submittedCount: marks.length,
  };
}


  async getAttendance(
    user: JwtUser,
    classRoomId: string,
    dateStr: string,
  ) {
    const { teacher, classroom } = await this.getAssignedClass(
      user,
      classRoomId,
    );

    if (!dateStr) {
      throw new BadRequestException('date is required (YYYY-MM-DD)');
    }

    const date = new Date(`${dateStr}T00:00:00.000Z`);

    if (Number.isNaN(date.getTime())) {
      throw new BadRequestException('Invalid date');
    }

    const nextDate = new Date(date);
    nextDate.setUTCDate(nextDate.getUTCDate() + 1);

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId: teacher.schoolId,
        classRoomId: classroom.id,
        status: 'ACTIVE',
      },
      include: {
        user: {
          select: {
            id: true,
            name: true,
            email: true,
          },
        },
      },
      orderBy: { rollNo: 'asc' },
    });

    const attendance = await this.prisma.attendance.findMany({
      where: {
        schoolId: teacher.schoolId,
        studentId: { in: students.map((s) => s.userId) },
        date: { gte: date, lt: nextDate },
      },
    });

    const attendanceMap = new Map(
      attendance.map((item) => [item.studentId, item]),
    );

    return {
      classRoom: {
        id: classroom.id,
        name: classroom.name,
        section: classroom.section,
      },
      date: dateStr,
      totalStudents: students.length,
      students: students.map((student) => {
        const record = attendanceMap.get(student.userId);

        return {
          studentId: student.userId,
          studentProfileId: student.id,
          name: student.user.name,
          email: student.user.email,
          rollNo: student.rollNo,
          status: record?.status ?? null,
          attendanceId: record?.id ?? null,
        };
      }),
    };
  }

  async markAttendance(user: JwtUser, body: any) {
    const { teacher, classroom } = await this.getAssignedClass(
      user,
      body.classRoomId,
    );

    if (!body.date || !Array.isArray(body.records)) {
      throw new BadRequestException(
        'date and records array are required',
      );
    }

    if (body.records.length === 0) {
      throw new BadRequestException('At least one attendance record is required');
    }

    const date = new Date(`${body.date}T00:00:00.000Z`);

    if (Number.isNaN(date.getTime())) {
      throw new BadRequestException('Invalid date');
    }

    const nextDate = new Date(date);
    nextDate.setUTCDate(nextDate.getUTCDate() + 1);

    const validStatuses = Object.values(AttendanceStatus);

    for (const record of body.records) {
      if (
        !record.studentId ||
        !validStatuses.includes(record.status)
      ) {
        throw new BadRequestException(
          'Each record needs a valid studentId and attendance status',
        );
      }
    }

    const studentIds: string[] = [
        ...new Set<string>(
        body.records.map((record: { studentId: string }) => record.studentId),
        ),
    ];

    

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId: teacher.schoolId,
        classRoomId: classroom.id,
        status: 'ACTIVE',
        userId: { in: studentIds },
      },
      select: { userId: true },
    });

    if (students.length !== studentIds.length) {
      throw new ForbiddenException(
        'One or more students do not belong to your assigned class',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const results: Awaited<
        ReturnType<typeof tx.attendance.create>
      >[] = [];

      for (const record of body.records) {
        const existing = await tx.attendance.findFirst({
          where: {
            schoolId: teacher.schoolId,
            studentId: record.studentId,
            date: { gte: date, lt: nextDate },
          },
        });

        if (existing) {
          const updated = await tx.attendance.update({
            where: { id: existing.id },
            data: { status: record.status },
          });
          results.push(updated);
        } else {
          const created = await tx.attendance.create({
            data: {
              schoolId: teacher.schoolId,
              studentId: record.studentId,
              date,
              status: record.status,
            },
          });
          results.push(created);
        }
      }

      return {
        message: 'Attendance saved successfully',
        classRoomId: classroom.id,
        date: body.date,
        updatedCount: results.length,
        records: results,
      };
    });
  }

  async attendanceHistory(
    user: JwtUser,
    classRoomId: string,
    monthStr: string,
  ) {
    const { teacher, classroom } = await this.getAssignedClass(
      user,
      classRoomId,
    );

    if (!/^\d{4}-\d{2}$/.test(monthStr || '')) {
      throw new BadRequestException('month must use YYYY-MM format');
    }

    const [year, month] = monthStr.split('-').map(Number);

    if (month < 1 || month > 12) {
      throw new BadRequestException('Invalid month');
    }

    const start = new Date(Date.UTC(year, month - 1, 1));
    const end = new Date(Date.UTC(year, month, 1));

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId: teacher.schoolId,
        classRoomId: classroom.id,
        status: 'ACTIVE',
      },
      include: {
        user: {
          select: { id: true, name: true },
        },
      },
      orderBy: { rollNo: 'asc' },
    });

    const records = await this.prisma.attendance.findMany({
      where: {
        schoolId: teacher.schoolId,
        studentId: { in: students.map((s) => s.userId) },
        date: { gte: start, lt: end },
      },
      orderBy: { date: 'asc' },
    });

    return {
      classRoom: {
        id: classroom.id,
        name: classroom.name,
        section: classroom.section,
      },
      month: monthStr,
      students: students.map((student) => {
        const studentRecords = records.filter(
          (record) => record.studentId === student.userId,
        );

        return {
          studentId: student.userId,
          name: student.user.name,
          rollNo: student.rollNo,
          totalRecords: studentRecords.length,
          present: studentRecords.filter(
            (r) => r.status === 'PRESENT',
          ).length,
          absent: studentRecords.filter(
            (r) => r.status === 'ABSENT',
          ).length,
          late: studentRecords.filter(
            (r) => r.status === 'LATE',
          ).length,
          halfDay: studentRecords.filter(
            (r) => r.status === 'HALF_DAY',
          ).length,
          leave: studentRecords.filter(
            (r) => r.status === 'LEAVE',
          ).length,
          records: studentRecords,
        };
      }),
    };
  }

async exams(user: JwtUser) {
  const teacher = await this.getTeacher(user);

  return this.prisma.exam.findMany({
    where: {
      schoolId: teacher.schoolId,
      OR: [
        // Examinations where this teacher is assigned a subject.
        {
          examSubjects: {
            some: {
              teacherId: user.id,
            },
          },
        },

        // Current and historical exams for classes assigned to this teacher.
        { classRoomId: { in: teacher.classRoomIds } },
      ],
    },
    include: {
      classRoom: {
        select: {
          id: true,
          name: true,
          section: true,
          academicYear: true,
        },
      },
      examSubjects: {
        select: {
          id: true,
          subjectName: true,
          teacherId: true,
          maxMarks: true,
          passMarks: true,
          status: true,
          submittedAt: true,
          verifiedAt: true,
        },
        orderBy: {
          subjectName: 'asc',
        },
      },
      _count: {
        select: {
          marks: true,
        },
      },
    },
    orderBy: {
      startDate: 'desc',
    },
  });
}






  // ==========================================
  // ADMIN EXAM REVIEW WORKFLOW
  // School Admin can review any class in their school.
  // ==========================================

  private getAdminSchoolId(user: JwtUser): string {
    if (user.role !== 'ADMIN' && user.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Admin access only');
    }

    const { schoolId } = this.schoolScope.scope(user);

    if (!schoolId) {
      throw new ForbiddenException(
        'No active school context found for this admin',
      );
    }

    return schoolId;
  }

  async adminExamReview(user: JwtUser, examId: string) {
    const schoolId = this.getAdminSchoolId(user);

    const exam = await this.prisma.exam.findFirst({
      where: {
        id: examId,
        schoolId,
      },
      include: {
        classRoom: true,
        examSubjects: {
          orderBy: {
            subjectName: 'asc',
          },
        },
      },
    });

    if (!exam) {
      throw new NotFoundException('Exam not found in your school');
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        classRoomId: exam.classRoomId,
        status: 'ACTIVE',
      },
      include: {
        user: {
          select: {
            name: true,
          },
        },
      },
      orderBy: {
        rollNo: 'asc',
      },
    });

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        studentId: {
          in: students.map((student) => student.id),
        },
      },
    });

    return {
      exam: {
        id: exam.id,
        name: exam.name,
        category: exam.category,
        classRoomId: exam.classRoomId,
        classLabel: `${exam.classRoom.name} - ${exam.classRoom.section}`,
        startDate: exam.startDate,
        endDate: exam.endDate,
        published: exam.published,
        workflowStatus: exam.workflowStatus,
      },

      subjects: exam.examSubjects.map((subject) => ({
        id: subject.id,
        subjectName: subject.subjectName,
        teacherId: subject.teacherId,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
        status: subject.status,
        submittedAt: subject.submittedAt,
        verifiedAt: subject.verifiedAt,

        marks: marks
          .filter((mark) => mark.subject === subject.subjectName)
          .map((mark) => ({
            studentProfileId: mark.studentId,
            marksObtained: mark.marksObtained,
            maxMarks: mark.maxMarks,
            grade: mark.grade,
            remarks: mark.remarks,
          })),
      })),

      students: students.map((student) => ({
        studentProfileId: student.id,
        name: student.user.name,
        rollNo: student.rollNo,
        admissionNo: student.admissionNo,
      })),
    };
  }

  async adminVerifyExamSubject(
    user: JwtUser,
    examId: string,
    subjectId: string,
  ) {
    const schoolId = this.getAdminSchoolId(user);

    const subject = await this.prisma.examSubject.findFirst({
      where: {
        id: subjectId,
        examId,
        status: 'SUBMITTED',
        exam: {
          schoolId,
          published: false,
        },
      },
      include: {
        exam: true,
      },
    });

    if (!subject) {
      throw new NotFoundException(
        'Submitted subject not found in your school',
      );
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        classRoomId: subject.exam.classRoomId,
        status: 'ACTIVE',
      },
      select: {
        id: true,
      },
    });

    if (students.length === 0) {
      throw new BadRequestException('No active students found');
    }

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        subject: subject.subjectName,
        studentId: {
          in: students.map((student) => student.id),
        },
      },
    });

    if (
      marks.length !== students.length ||
      marks.some(
        (mark) =>
          mark.marksObtained < 0 ||
          mark.marksObtained > subject.maxMarks ||
          mark.maxMarks !== subject.maxMarks,
      )
    ) {
      throw new BadRequestException(
        'Cannot verify: marks are missing or invalid',
      );
    }

    const result = await this.prisma.$transaction(async (tx) => {
      const updated = await tx.examSubject.update({
        where: {
          id: subjectId,
        },
        data: {
          status: 'VERIFIED',
          verifiedBy: user.id,
          verifiedAt: new Date(),
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.subject_verified_by_admin',
          targetType: 'ExamSubject',
          targetId: subjectId,
          metadata: {
            examId,
            subjectName: subject.subjectName,
          },
        },
      });

      return updated;
    });

    return {
      success: true,
      message: 'Subject verified successfully by admin',
      subject: result,
    };
  }

  async adminReturnExamSubject(
    user: JwtUser,
    examId: string,
    subjectId: string,
    body: { reason?: string },
  ) {
    const schoolId = this.getAdminSchoolId(user);

    const reason = String(body?.reason ?? '').trim();

    if (!reason) {
      throw new BadRequestException(
        'A return reason is required',
      );
    }

    const subject = await this.prisma.examSubject.findFirst({
      where: {
        id: subjectId,
        examId,
        status: 'SUBMITTED',
        exam: {
          schoolId,
          published: false,
        },
      },
    });

    if (!subject) {
      throw new NotFoundException(
        'Submitted subject not found in your school',
      );
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      const result = await tx.examSubject.update({
        where: {
          id: subjectId,
        },
        data: {
          status: 'RETURNED',
          submittedAt: null,
          verifiedBy: null,
          verifiedAt: null,
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.subject_returned_by_admin',
          targetType: 'ExamSubject',
          targetId: subjectId,
          metadata: {
            examId,
            subjectName: subject.subjectName,
            reason,
          },
        },
      });

      return result;
    });

    return {
      success: true,
      message: 'Subject returned to teacher successfully',
      reason,
      subject: updated,
    };
  }

 

async classTeacherExamReview(user: JwtUser, examId: string) {
  if (user.role !== 'TEACHER') {
    throw new ForbiddenException('Teacher access only');
  }

  const { schoolId } = this.schoolScope.scope(user);

  const exam = await this.prisma.exam.findFirst({
    where: {
      id: examId,
      schoolId,
      classRoom: {
        classTeacherId: user.id,
      },
    },
    include: {
      classRoom: true,
      examSubjects: {
        orderBy: { subjectName: 'asc' },
      },
    },
  });

  if (!exam) {
    throw new NotFoundException(
      'Exam not found or you are not the class teacher',
    );
  }

  const students = await this.prisma.studentProfile.findMany({
    where: {
      schoolId,
      classRoomId: exam.classRoomId,
      status: 'ACTIVE',
    },
    include: {
      user: {
        select: { name: true },
      },
    },
    orderBy: { rollNo: 'asc' },
  });

  const marks = await this.prisma.examMark.findMany({
    where: {
      examId,
      studentId: { in: students.map((s) => s.id) },
    },
  });

  return {
    exam: {
      id: exam.id,
      name: exam.name,
      category: exam.category,
      classRoomId: exam.classRoomId,
      classLabel: `${exam.classRoom.name} - ${exam.classRoom.section}`,
      startDate: exam.startDate,
      endDate: exam.endDate,
      published: exam.published,
      workflowStatus: exam.workflowStatus,
    },
    subjects: exam.examSubjects.map((subject) => ({
      id: subject.id,
      subjectName: subject.subjectName,
      teacherId: subject.teacherId,
      maxMarks: subject.maxMarks,
      passMarks: subject.passMarks,
      status: subject.status,
      submittedAt: subject.submittedAt,
      verifiedAt: subject.verifiedAt,
      marks: marks
        .filter((m) => m.subject === subject.subjectName)
        .map((m) => ({
          studentProfileId: m.studentId,
          marksObtained: m.marksObtained,
          maxMarks: m.maxMarks,
          grade: m.grade,
          remarks: m.remarks,
        })),
    })),
    students: students.map((student) => ({
      studentProfileId: student.id,
      name: student.user.name,
      rollNo: student.rollNo,
      admissionNo: student.admissionNo,
    })),
  };
}

async classTeacherVerifySubject(
  user: JwtUser,
  examId: string,
  subjectId: string,
) {
  if (user.role !== 'TEACHER') {
    throw new ForbiddenException('Teacher access only');
  }

  const { schoolId } = this.schoolScope.scope(user);

  const subject = await this.prisma.examSubject.findFirst({
    where: {
      id: subjectId,
      examId,
      status: 'SUBMITTED',
      exam: {
        schoolId,
        published: false,
        classRoom: {
          classTeacherId: user.id,
        },
      },
    },
    include: {
      exam: true,
    },
  });

  if (!subject) {
    throw new NotFoundException(
      'Submitted subject not found or class-teacher access denied',
    );
  }

  const students = await this.prisma.studentProfile.findMany({
    where: {
      schoolId,
      classRoomId: subject.exam.classRoomId,
      status: 'ACTIVE',
    },
    select: { id: true },
  });

  if (students.length === 0) {
    throw new BadRequestException('No active students found');
  }

  const marks = await this.prisma.examMark.findMany({
    where: {
      examId,
      subject: subject.subjectName,
      studentId: { in: students.map((s) => s.id) },
    },
  });

  if (
    marks.length !== students.length ||
    marks.some(
      (mark) =>
        mark.marksObtained < 0 ||
        mark.marksObtained > subject.maxMarks ||
        mark.maxMarks !== subject.maxMarks,
    )
  ) {
    throw new BadRequestException(
      'Cannot verify: marks are missing or invalid',
    );
  }

  const updated = await this.prisma.$transaction(async (tx) => {
    const result = await tx.examSubject.update({
      where: { id: subjectId },
      data: {
        status: 'VERIFIED',
        verifiedBy: user.id,
        verifiedAt: new Date(),
      },
    });

    await tx.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.subject_verified_by_class_teacher',
        targetType: 'ExamSubject',
        targetId: subjectId,
        metadata: {
          examId,
          subjectName: subject.subjectName,
        },
      },
    });

    return result;
  });

  return {
    success: true,
    message: 'Subject verified successfully',
    subject: updated,
  };
}

async classTeacherReturnSubject(
  user: JwtUser,
  examId: string,
  subjectId: string,
  body: { reason?: string },
) {
  if (user.role !== 'TEACHER') {
    throw new ForbiddenException('Teacher access only');
  }

  const reason = String(body?.reason ?? '').trim();

  if (!reason) {
    throw new BadRequestException(
      'A return reason is required',
    );
  }

  const { schoolId } = this.schoolScope.scope(user);

  const subject = await this.prisma.examSubject.findFirst({
    where: {
      id: subjectId,
      examId,
      status: 'SUBMITTED',
      exam: {
        schoolId,
        published: false,
        classRoom: {
          classTeacherId: user.id,
        },
      },
    },
  });

  if (!subject) {
    throw new NotFoundException(
      'Submitted subject not found or class-teacher access denied',
    );
  }

  const updated = await this.prisma.$transaction(async (tx) => {
    const result = await tx.examSubject.update({
      where: { id: subjectId },
      data: {
        status: 'RETURNED',
        submittedAt: null,
        verifiedBy: null,
        verifiedAt: null,
      },
    });

    await tx.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.subject_returned_by_class_teacher',
        targetType: 'ExamSubject',
        targetId: subjectId,
        metadata: {
          examId,
          subjectName: subject.subjectName,
          reason,
        },
      },
    });

    return result;
  });

  return {
    success: true,
    message: 'Subject returned to teacher',
    reason,
    subject: updated,
  };
}


async examDetail(user: JwtUser, examId: string) {
  const teacher = await this.getTeacher(user);

  const exam = await this.prisma.exam.findFirst({
    where: {
      id: examId,
      schoolId: teacher.schoolId,
      OR: [
        {
          examSubjects: {
            some: {
              teacherId: user.id,
            },
          },
        },
        { classRoomId: { in: teacher.classRoomIds } },
      ],
    },
    include: {
      classRoom: {
        select: {
          id: true,
          name: true,
          section: true,
          academicYear: true,
        },
      },
      examSubjects: {
        include: {
          verifier: {
            select: {
              id: true,
              name: true,
            },
          },
        },
        orderBy: {
          subjectName: 'asc',
        },
      },
    },
  });

  if (!exam) {
    throw new NotFoundException(
      'Exam not found or you are not assigned to this examination',
    );
  }

  const assignedSubjects = exam.examSubjects;

  const subjectNames = assignedSubjects.map(
    (subject) => subject.subjectName,
  );

  const students = await this.prisma.studentProfile.findMany({
    where: {
      schoolId: teacher.schoolId,
      classRoomId: exam.classRoomId,
      status: 'ACTIVE',
    },
    include: {
      user: {
        select: {
          name: true,
        },
      },
    },
    orderBy: {
      rollNo: 'asc',
    },
  });

  const existingMarks =
    subjectNames.length > 0
      ? await this.prisma.examMark.findMany({
          where: {
            examId: exam.id,
            subject: {
              in: subjectNames,
            },
            studentId: {
              in: students.map((student) => student.id),
            },
          },
        })
      : [];

  const marksByStudent = new Map<
    string,
    Record<string, number>
  >();
  const absentSubjectsByStudent = new Map<string, string[]>();

  for (const mark of existingMarks) {
    const studentMarks =
      marksByStudent.get(mark.studentId) ?? {};

    studentMarks[mark.subject] = mark.marksObtained;
    marksByStudent.set(mark.studentId, studentMarks);
    if (mark.remarks?.trim().toUpperCase() === 'ABSENT') {
      const absent = absentSubjectsByStudent.get(mark.studentId) ?? [];
      absent.push(mark.subject);
      absentSubjectsByStudent.set(mark.studentId, absent);
    }
  }

  return {
    id: exam.id,
    name: exam.name,
    category: exam.category,
    classRoomId: exam.classRoomId,

    classLabel: exam.classRoom.section
      ? `${exam.classRoom.name} - ${exam.classRoom.section}`
      : exam.classRoom.name,

    academicYear: exam.classRoom.academicYear,

    startDate: exam.startDate.toISOString(),
    endDate: exam.endDate.toISOString(),

    maxMarks: exam.maxMarks,
    passMarks: exam.passMarks,

    published: exam.published,
    workflowStatus: exam.workflowStatus,

    subjects: subjectNames,

    subjectDetails: assignedSubjects.map((subject) => ({
      id: subject.id,
      subjectName: subject.subjectName,
      maxMarks: subject.maxMarks,
      passMarks: subject.passMarks,
      status: subject.status,
      submittedAt: subject.submittedAt,
      verifiedBy: subject.verifiedBy,
      verifierName: subject.verifier?.name ?? null,
      verifiedAt: subject.verifiedAt,

      canEdit:
        !exam.published &&
        subject.status !== 'SUBMITTED' &&
        subject.status !== 'VERIFIED',

      canSubmit:
        !exam.published &&
        subject.status !== 'SUBMITTED' &&
        subject.status !== 'VERIFIED',
    })),

    students: students.map((student) => ({
      studentProfileId: student.id,
      name: student.user.name,
      rollNo: student.rollNo,
      admissionNo: student.admissionNo,
      marks: marksByStudent.get(student.id) ?? {},
      absentSubjects: absentSubjectsByStudent.get(student.id) ?? [],
    })),
  };
}








  

async enterExamMarks(
  user: JwtUser,
  examId: string,
  body: { marks: any[] },
) {
  const teacher = await this.prisma.user.findFirst({
    where: {
      id: user.id,
      role: 'TEACHER',
      status: 'ACTIVE',
    },
    select: {
      id: true,
      schoolId: true,
    },
  });

  if (!teacher) {
    throw new NotFoundException('Teacher not found');
  }

  if (!Array.isArray(body?.marks) || body.marks.length === 0) {
    throw new BadRequestException('Marks are required');
  }

  const exam = await this.prisma.exam.findFirst({
    where: {
      id: examId,
      schoolId: teacher.schoolId,
      published: false,
    },
    include: {
      examSubjects: true,
    },
  });

  if (!exam) {
    throw new NotFoundException('Exam not found or already published');
  }

  const subjectNames = body.marks.map((mark) =>
    String(mark.subject ?? '').trim(),
  );

  if (subjectNames.some((name) => !name)) {
    throw new BadRequestException('Subject name is required');
  }

  const uniqueSubjects = [...new Set(subjectNames)];

  if (uniqueSubjects.length !== 1) {
    throw new BadRequestException(
      'Enter marks for one subject at a time',
    );
  }

  const subjectName = uniqueSubjects[0];

  const configuredSubject = exam.examSubjects.find(
    (subject) =>
      subject.subjectName === subjectName &&
      subject.teacherId === user.id,
  );

  if (!configuredSubject) {
    throw new BadRequestException(
      'You are not assigned to this exam subject',
    );
  }

  if (
    configuredSubject.status === 'SUBMITTED' ||
    configuredSubject.status === 'VERIFIED'
  ) {
    throw new BadRequestException(
      'Marks are locked because this subject has been submitted',
    );
  }

  const studentIds = body.marks.map((mark) =>
    String(mark.studentProfileId ?? ''),
  );

  if (
    studentIds.some((id) => !id) ||
    new Set(studentIds).size !== studentIds.length
  ) {
    throw new BadRequestException(
      'Student IDs must be valid and unique',
    );
  }

  const students = await this.prisma.studentProfile.findMany({
    where: {
      id: { in: studentIds },
      schoolId: teacher.schoolId,
      classRoomId: exam.classRoomId,
      status: 'ACTIVE',
    },
    select: {
      id: true,
    },
  });

  if (students.length !== studentIds.length) {
    throw new BadRequestException(
      'One or more students are invalid or do not belong to this class',
    );
  }

  for (const mark of body.marks) {
    const isAbsent = mark.isAbsent === true;
    const obtained = Number(mark.marksObtained);

    if (
      !Number.isFinite(obtained) ||
      obtained < 0 ||
      obtained > configuredSubject.maxMarks ||
      (isAbsent && obtained !== 0)
    ) {
      throw new BadRequestException(
        `Invalid marks for student ${mark.studentProfileId}`,
      );
    }
  }

  await this.prisma.$transaction(async (tx) => {
    for (const mark of body.marks) {
      await tx.examMark.upsert({
        where: {
          examId_studentId_subject: {
            examId,
            studentId: mark.studentProfileId,
            subject: subjectName,
          },
        },
        create: {
          examId,
          studentId: mark.studentProfileId,
          subject: subjectName,
          marksObtained: Number(mark.marksObtained),
          maxMarks: configuredSubject.maxMarks,
          grade: mark.isAbsent === true ? 'AB' : mark.grade ?? null,
          remarks: mark.isAbsent === true ? 'ABSENT' : mark.remarks ?? null,
        },
        update: {
          marksObtained: Number(mark.marksObtained),
          maxMarks: configuredSubject.maxMarks,
          grade: mark.isAbsent === true ? 'AB' : mark.grade ?? null,
          remarks: mark.isAbsent === true ? 'ABSENT' : mark.remarks ?? null,
        },
      });
    }

    await tx.auditLog.create({
      data: {
        actorId: user.id,
        action: 'teacher.exam_marks_entered',
        targetType: 'Exam',
        targetId: examId,
        metadata: {
          subject: subjectName,
          count: body.marks.length,
        },
      },
    });
  });

  return {
    success: true,
    message: 'Exam marks saved successfully',
    examId,
    subject: subjectName,
    updatedCount: body.marks.length,
  };
}



  // TEACHER: Get students belonging to an assigned class
async classStudents(user: JwtUser, classRoomId: string) {
  const { teacher, classroom } = await this.getAssignedClass(
    user,
    classRoomId,
  );

  const students = await this.prisma.studentProfile.findMany({
    where: {
      schoolId: teacher.schoolId,
      classRoomId: classroom.id,
      status: 'ACTIVE',
    },
    include: {
      user: {
        select: {
          id: true,
          name: true,
          email: true,
        },
      },
    },
    orderBy: {
      rollNo: 'asc',
    },
  });

  return {
    classRoom: {
      id: classroom.id,
      name: classroom.name,
      section: classroom.section,
      academicYear: classroom.academicYear,
    },
    totalStudents: students.length,
    students: students.map((student) => ({
      id: student.id,
      studentId: student.userId,
      name: student.user.name,
      email: student.user.email,
      rollNo: student.rollNo,
      status: student.status,
    })),
  };
}


  async reviewSubmission(
    user: JwtUser,
    submissionId: string,
    body: any,
  ) {
    const teacher = await this.getTeacher(user);

    const submission =
      await this.prisma.homeworkSubmission.findFirst({
        where: {
          id: submissionId,
          status: 'SUBMITTED',
          reviewedAt: null,
          assignment: {
            schoolId: teacher.schoolId,
            classRoomId: { in: teacher.classRoomIds },
            OR: [
              { assignedTeacherId: user.id },
              { assignedTeacherId: null, teacherId: user.id },
            ],
          },
        },
      });

    if (!submission) {
      throw new NotFoundException('Submission not found');
    }

    const marks = Number(body.marks);

    if (!Number.isFinite(marks) || marks < 0) {
      throw new BadRequestException('Valid marks are required');
    }

    const reviewed = await this.prisma.homeworkSubmission.update({
      where: { id: submissionId },
      data: {
        marks,
        feedback: body.feedback ?? null,
        status: 'REVIEWED',
        reviewedById: user.id,
        reviewedAt: new Date(),
      },
    });

    const parents = await this.prisma.parentChild.findMany({
      where: { childId: submission.studentId },
      select: { parentId: true },
    });
    const feedback =
      typeof body.feedback === 'string' ? body.feedback.trim() : '';
    await this.notifications.createNotifications(
      [submission.studentId, ...parents.map((parent) => parent.parentId)],
      {
        actorId: user.id,
        type: 'HOMEWORK_REVIEWED',
        title: 'Homework reviewed',
        message: feedback
          ? `Your homework was reviewed. Feedback: ${feedback}`
          : 'Your homework has been reviewed.',
        entityId: submission.assignmentId,
        entityType: 'HOMEWORK',
      },
    );
    return reviewed;
  }
}
