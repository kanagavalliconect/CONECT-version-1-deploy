import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AttendanceStatus } from '@prisma/client';

@Injectable()
export class TeacherService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly schoolScope: SchoolScopeService,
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

    if (!teacher.classRoomIds.includes(classRoomId)) {
      throw new ForbiddenException(
        'You are not assigned to this class',
      );
    }

    const classroom = await this.prisma.classRoom.findFirst({
      where: {
        id: classRoomId,
        schoolId: teacher.schoolId,
      },
    });

    if (!classroom) {
      throw new NotFoundException('Classroom not found');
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
        id: { in: teacher.classRoomIds },
        schoolId: teacher.schoolId,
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

    return this.prisma.timetable.findMany({
      where: {
        schoolId: teacher.schoolId,
        teacherId: user.id,
        classRoomId: { in: teacher.classRoomIds },
        ...(day !== undefined && { dayOfWeek: day }),
      },
      include: {
        classRoom: {
          select: {
            id: true,
            name: true,
            section: true,
          },
        },
      },
      orderBy: [
        { dayOfWeek: 'asc' },
        { period: 'asc' },
      ],
    });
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
          teacherId: user.id,
        },
      }),

      this.prisma.homeworkSubmission.count({
        where: {
          assignment: {
            schoolId: teacher.schoolId,
            teacherId: user.id,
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
        teacherId: user.id,
        classRoomId: { in: teacher.classRoomIds },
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

    if (
      teacher.subjects.length > 0 &&
      !teacher.subjects.includes(body.subject)
    ) {
      throw new ForbiddenException(
        'You are not assigned to this subject',
      );
    }

    const dueDate = new Date(body.dueDate);

    if (Number.isNaN(dueDate.getTime())) {
      throw new BadRequestException('Invalid dueDate');
    }

    return this.prisma.homeworkAssignment.create({
      data: {
        schoolId: teacher.schoolId,
        teacherId: user.id,
        classRoomId: classroom.id,
        title: body.title.trim(),
        subject: body.subject.trim(),
        description: body.description.trim(),
        dueDate,
        attachmentUrl: body.attachmentUrl ?? null,
        attachmentName: body.attachmentName ?? null,
      },
    });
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
          teacherId: user.id,
          classRoomId: { in: teacher.classRoomIds },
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
          teacherId: user.id,
          classRoomId: { in: teacher.classRoomIds },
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
          teacherId: user.id,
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
      },
      orderBy: { submittedAt: 'desc' },
    });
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
        classRoomId: { in: teacher.classRoomIds },
      },
      include: {
        classRoom: {
          select: {
            id: true,
            name: true,
            section: true,
          },
        },
        _count: {
          select: { marks: true },
        },
      },
      orderBy: { startDate: 'desc' },
    });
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
          assignment: {
            schoolId: teacher.schoolId,
            teacherId: user.id,
            classRoomId: { in: teacher.classRoomIds },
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

    return this.prisma.homeworkSubmission.update({
      where: { id: submissionId },
      data: {
        marks,
        feedback: body.feedback ?? null,
        status: 'REVIEWED',
        reviewedById: user.id,
        reviewedAt: new Date(),
      },
    });
  }
}