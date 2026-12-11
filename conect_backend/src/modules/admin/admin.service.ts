import {
  Injectable,
  BadRequestException,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';


@Injectable()
export class AdminService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

    // ═══════════════════════════════════════════════════
  // CLASS-WISE ANALYTICS
  // ═══════════════════════════════════════════════════

    async classWiseAnalytics(user: JwtUser) {
    const schoolId = user.schoolId;
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    const classRooms = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: {
        students: {
          select: {
            id: true,
            gender: true,
          },
        },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    return Promise.all(
      classRooms.map(async (cr) => {
        const total = cr.students.length;
        const boys = cr.students.filter((s) => s.gender === 'MALE').length;
        const girls = cr.students.filter((s) => s.gender === 'FEMALE').length;
        const studentIds = cr.students.map((s) => s.id);

        if (total === 0) {
          return {
            classRoomId: cr.id,
            className: cr.name,
            section: cr.section,
            total: 0,
            boys: 0,
            girls: 0,
            present: 0,
            absent: 0,
            percent: 0,
          };
        }

        const [presentCount, absentCount] = await Promise.all([
          this.prisma.attendance.count({
            where: {
              schoolId,
              date: { gte: today, lt: tomorrow },
              status: 'PRESENT',
              studentId: { in: studentIds },
            },
          }),
          this.prisma.attendance.count({
            where: {
              schoolId,
              date: { gte: today, lt: tomorrow },
              status: 'ABSENT',
              studentId: { in: studentIds },
            },
          }),
        ]);

        return {
          classRoomId: cr.id,
          className: cr.name,
          section: cr.section,
          total,
          boys,
          girls,
          present: presentCount,
          absent: absentCount,
          percent: Math.round((presentCount / total) * 100),
        };
      }),
    );
  }

  // ADMIN: Get all homework assignments in the logged-in school.
async getAdminHomework(user: JwtUser) {
  const { schoolId } = this.schoolScope.scope(user);

  const assignments = await this.prisma.homeworkAssignment.findMany({
    where: { schoolId },
    include: {
      classRoom: {
        select: {
          name: true,
          section: true,
          students: {
            where: {
              schoolId,
              status: 'ACTIVE',
            },
            select: { id: true },
          },
        },
      },
      teacher: {
        select: {
          name: true,
        },
      },
      _count: {
        select: {
          submissions: true,
        },
      },
      submissions: {
        where: {
          status: 'REVIEWED',
        },
        select: { id: true },
      },
    },
    orderBy: { createdAt: 'desc' },
  });

  return assignments.map((assignment) => ({
    id: assignment.id,
    title: assignment.title,
    subject: assignment.subject,
    description: assignment.description,
    classRoomId: assignment.classRoomId,
    className: assignment.classRoom.name,
    section: assignment.classRoom.section,
    teacherId: assignment.teacherId,
    teacherName: assignment.teacher.name,
    dueDate: assignment.dueDate,
    attachmentUrl: assignment.attachmentUrl,
    attachmentName: assignment.attachmentName,
    createdAt: assignment.createdAt,
    totalStudents: assignment.classRoom.students.length,
    submittedCount: assignment._count.submissions,
    reviewedCount: assignment.submissions.length,
  }));
}

// ADMIN: Get submissions for an assignment in this school.
async getAdminHomeworkSubmissions(
  user: JwtUser,
  assignmentId: string,
) {
  const { schoolId } = this.schoolScope.scope(user);

  const assignment = await this.prisma.homeworkAssignment.findFirst({
    where: {
      id: assignmentId,
      schoolId,
    },
    select: { id: true },
  });

  if (!assignment) {
    throw new NotFoundException('Homework assignment not found');
  }

  return this.prisma.homeworkSubmission.findMany({
    where: {
      assignmentId,
      assignment: {
        schoolId,
      },
    },
    include: {
      student: {
        select: {
          id: true,
          name: true,
          studentProfile: {
            select: {
              admissionNo: true,
            },
          },
        },
      },
    },
    orderBy: {
      submittedAt: 'desc',
    },
  });
}

async getAdminClasses(user: any) {
  const schoolId = user.schoolId;

  if (!schoolId) {
    throw new BadRequestException('Institution not found');
  }

  return this.prisma.classRoom.findMany({
    where: { schoolId },
    select: {
      id: true,
      name: true,
      section: true,
    },
    orderBy: [
      { name: 'asc' },
      { section: 'asc' },
    ],
  });
}

// ADMIN: Review a submission belonging to this school.
async reviewAdminHomeworkSubmission(
  user: JwtUser,
  submissionId: string,
  body: any,
) {
  const { schoolId } = this.schoolScope.scope(user);

  const submission = await this.prisma.homeworkSubmission.findFirst({
    where: {
      id: submissionId,
      assignment: {
        schoolId,
      },
    },
    select: {
      id: true,
    },
  });

  if (!submission) {
    throw new NotFoundException('Homework submission not found');
  }

  const marks = Number(body?.marks);

  if (!Number.isFinite(marks) || marks < 0) {
    throw new BadRequestException('Valid marks are required');
  }

  return this.prisma.homeworkSubmission.update({
    where: {
      id: submissionId,
    },
    data: {
      marks,
      feedback: body.feedback ?? null,
      status: 'REVIEWED',
      reviewedById: user.id,
      reviewedAt: new Date(),
    },
  });
}

    // ═══════════════════════════════════════════════════
  // SMART ALERTS
  // ═══════════════════════════════════════════════════
  async smartAlerts(user: JwtUser) {
    const schoolId = user.schoolId;
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    const alerts: Array<{
      type: string;
      priority: 'HIGH' | 'MEDIUM' | 'LOW';
      title: string;
      description: string;
      actionPath?: string;
      count?: number;
    }> = [];

    // 1. High absenteeism by class
    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: { students: { select: { id: true } } },
    });

    for (const cr of classes) {
      const studentIds = cr.students.map((s) => s.id);
      if (studentIds.length === 0) continue;
      const absentCount = await this.prisma.attendance.count({
        where: {
          schoolId,
          date: { gte: today, lt: tomorrow },
          status: 'ABSENT',
          studentId: { in: studentIds },
        },
      });
      if (absentCount >= 10) {
        alerts.push({
          type: 'ABSENTEEISM',
          priority: absentCount >= 20 ? 'HIGH' : 'MEDIUM',
          title: `${cr.name}-${cr.section}: ${absentCount} students absent today`,
          description: 'Review attendance and contact parents',
          actionPath: '/admin/attendance/daily',
          count: absentCount,
        });
      }
    }

    // 2. Teacher attendance not marked
    const activeTeachers = await this.prisma.user.count({
      where: { schoolId, role: 'TEACHER', status: 'ACTIVE' },
    });
    const markedTeachers = await this.prisma.teacherAttendance.count({
      where: { schoolId, date: { gte: today, lt: tomorrow } },
    });
    const unmarked = activeTeachers - markedTeachers;
    if (unmarked > 0) {
      alerts.push({
        type: 'ATTENDANCE_UNMARKED',
        priority: 'MEDIUM',
        title: `${unmarked} teacher attendance not marked`,
        description: 'Mark today\'s teacher attendance',
        actionPath: '/admin/attendance',
        count: unmarked,
      });
    }

    // 3. Overdue fees
    const overdue = await this.prisma.fee.aggregate({
      where: { schoolId, status: 'OVERDUE' },
      _sum: { amount: true },
      _count: true,
    });
    if (overdue._count > 0) {
      alerts.push({
        type: 'OVERDUE_FEES',
        priority: 'HIGH',
        title: `₹${(overdue._sum.amount ?? 0).toLocaleString('en-IN')} overdue across ${overdue._count} fees`,
        description: 'Send reminders and follow up',
        actionPath: '/admin/fees',
        count: overdue._count,
      });
    }

    // 4. Unpublished exams with ended date
    const unpublishedExams = await this.prisma.exam.count({
      where: { schoolId, published: false, endDate: { lt: today } },
    });
    if (unpublishedExams > 0) {
      alerts.push({
        type: 'MARKS_UNPUBLISHED',
        priority: 'MEDIUM',
        title: `${unpublishedExams} exams with unpublished marks`,
        description: 'Publish results when ready',
        actionPath: '/admin/exams',
        count: unpublishedExams,
      });
    }

    // 5. Pending feed reports
    const pendingReports = await this.prisma.reportedPost.count({
      where: { schoolId, status: 'PENDING' },
    });
    if (pendingReports > 0) {
      alerts.push({
        type: 'PENDING_REPORTS',
        priority: 'MEDIUM',
        title: `${pendingReports} feed reports pending review`,
        description: 'Review reported posts',
        actionPath: '/admin/moderation',
        count: pendingReports,
      });
    }

    // Sort by priority
    const priorityOrder = { HIGH: 0, MEDIUM: 1, LOW: 2 };
    alerts.sort((a, b) => priorityOrder[a.priority] - priorityOrder[b.priority]);

    return alerts;
  }
  
    // ═══════════════════════════════════════════════════
  // ACADEMIC PERFORMANCE ANALYTICS
  // ═══════════════════════════════════════════════════
  async academicAnalytics(user: JwtUser) {
    const schoolId = user.schoolId;

    const exams = await this.prisma.exam.findMany({
      where: { schoolId, published: true },
      include: {
        classRoom: { select: { id: true, name: true, section: true } },
        marks: {
          include: {
            student: { include: { user: { select: { name: true } } } },
          },
        },
      },
      orderBy: { startDate: 'desc' },
      take: 20,
    });

    let totalMarks = 0;
    let totalCount = 0;
    let totalPassed = 0;
    let totalFailed = 0;

    const examSummaries = exams.map((exam) => {
      let examTotal = 0;
      let examCount = 0;
      let examPassed = 0;
      let examFailed = 0;

      exam.marks.forEach((m) => {
        examTotal += m.marksObtained;
        examCount += 1;
        if (m.marksObtained >= exam.passMarks) examPassed += 1;
        else examFailed += 1;
      });

      totalMarks += examTotal;
      totalCount += examCount;
      totalPassed += examPassed;
      totalFailed += examFailed;

      return {
        examId: exam.id,
        examName: exam.name,
        classRoom: `${exam.classRoom.name}-${exam.classRoom.section}`,
        startDate: exam.startDate.toISOString(),
        maxMarks: exam.maxMarks,
        passMarks: exam.passMarks,
        studentsAppeared: examCount,
        passed: examPassed,
        failed: examFailed,
        averageScore: examCount > 0 ? Math.round((examTotal / examCount) * 100) / 100 : 0,
        passPercent: examCount > 0 ? Math.round((examPassed / examCount) * 100) : 0,
      };
    });

    // Class-wise performance
    const classRooms = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: {
        exams: {
          where: { published: true },
          include: {
            marks: { select: { marksObtained: true, maxMarks: true } },
          },
        },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const classWise = classRooms.map((cr) => {
      let total = 0;
      let count = 0;
      cr.exams.forEach((e) => {
        e.marks.forEach((m) => {
          total += m.marksObtained;
          count += 1;
        });
      });
      return {
        classRoomId: cr.id,
        className: cr.name,
        section: cr.section,
        examsCount: cr.exams.length,
        studentsMarksCount: count,
        averageMarks: count > 0 ? Math.round((total / count) * 100) / 100 : 0,
      };
    });

    // Subject-wise performance
    const subjectMarks = await this.prisma.examMark.groupBy({
      by: ['subject'],
      where: { exam: { schoolId, published: true } },
      _avg: { marksObtained: true },
      _count: { id: true },
    });

    const subjectWise = subjectMarks.map((s) => ({
      subject: s.subject,
      averageMarks: Math.round((s._avg.marksObtained ?? 0) * 100) / 100,
      studentsCount: s._count.id,
    }));

    return {
      summary: {
        totalExams: exams.length,
        totalStudents: totalCount,
        passed: totalPassed,
        failed: totalFailed,
        averageScore: totalCount > 0 ? Math.round((totalMarks / totalCount) * 100) / 100 : 0,
        passPercent: totalCount > 0 ? Math.round((totalPassed / totalCount) * 100) : 0,
      },
      exams: examSummaries,
      classWise,
      subjectWise,
    };
  }

  // ═══════════════════════════════════════════════════
  // FEE ANALYTICS
  // ═══════════════════════════════════════════════════
  async feeAnalytics(user: JwtUser) {
    const schoolId = user.schoolId;

    const [collected, pending, overdue, total] = await Promise.all([
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'PAID' },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'PENDING' },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'OVERDUE' },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { schoolId },
        _sum: { amount: true },
      }),
    ]);

    const classRooms = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: { students: { select: { id: true } } },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const classWise = await Promise.all(
      classRooms.map(async (cr) => {
        const studentIds = cr.students.map((s) => s.id);
        if (studentIds.length === 0) {
          return {
            classRoomId: cr.id,
            className: cr.name,
            section: cr.section,
            totalStudents: 0,
            expected: 0,
            collected: 0,
            pending: 0,
          };
        }

        const [totalFees, paidFees, pendingFees] = await Promise.all([
          this.prisma.fee.aggregate({
            where: { schoolId, studentId: { in: studentIds } },
            _sum: { amount: true },
          }),
          this.prisma.fee.aggregate({
            where: { schoolId, studentId: { in: studentIds }, status: 'PAID' },
            _sum: { amount: true },
          }),
          this.prisma.fee.aggregate({
            where: { schoolId, studentId: { in: studentIds }, status: 'PENDING' },
            _sum: { amount: true },
          }),
        ]);

        return {
          classRoomId: cr.id,
          className: cr.name,
          section: cr.section,
          totalStudents: studentIds.length,
          expected: totalFees._sum.amount ?? 0,
          collected: paidFees._sum.amount ?? 0,
          pending: pendingFees._sum.amount ?? 0,
        };
      }),
    );

    return {
      summary: {
        collected: collected._sum.amount ?? 0,
        collectedCount: collected._count,
        pending: pending._sum.amount ?? 0,
        pendingCount: pending._count,
        overdue: overdue._sum.amount ?? 0,
        overdueCount: overdue._count,
        total: total._sum.amount ?? 0,
      },
      classWise,
    };
  }

  // ═══════════════════════════════════════════════════
  // TEACHER ATTENDANCE ANALYTICS
  // ═══════════════════════════════════════════════════
  async teacherAttendanceAnalytics(user: JwtUser) {
    const schoolId = user.schoolId;
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    const [present, absent, onLeave, totalTeachers] = await Promise.all([
      this.prisma.teacherAttendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'PRESENT' },
      }),
      this.prisma.teacherAttendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'ABSENT' },
      }),
      this.prisma.teacherAttendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'LEAVE' },
      }),
      this.prisma.user.count({
        where: { schoolId, role: 'TEACHER', status: 'ACTIVE' },
      }),
    ]);

    const marked = present + absent + onLeave;
    const unmarked = Math.max(0, totalTeachers - marked);

    return {
      total: totalTeachers,
      present,
      absent,
      onLeave,
      unmarked,
      percent: totalTeachers > 0 ? Math.round((present / totalTeachers) * 100) : 0,
    };
  }


    // ═══════════════════════════════════════════════════
  
  async feeInstallments(user: JwtUser, feeId: string) {
    const schoolId = user.schoolId;
    const fee = await this.prisma.fee.findFirst({
      where: { id: feeId, schoolId },
      include: {
        student: { select: { name: true } },        // ✅ Fee.student is a User
        installments: { orderBy: { dueDate: 'asc' } },
      },
    });
    if (!fee) throw new Error('Fee not found');
    return {
      feeId: fee.id,
      title: fee.title,
      totalAmount: fee.amount,
      studentName: fee.student.name,                 // ✅ no .user
      status: fee.status,
      dueDate: fee.dueDate.toISOString(),
      installments: fee.installments.map((i) => ({
        id: i.id,
        amount: i.amount,
        dueDate: i.dueDate.toISOString(),
        status: i.status,
        paidAt: i.paidAt?.toISOString() ?? null,
        paidAmount: i.paidAmount,
        remarks: i.remarks,
      })),
    };
  }

    // ═══════════════════════════════════════════════════
  // DASHBOARD V2 — date-range aware, single header, maroon-only
  // Uses real data only. No dummy numbers.
  // ═══════════════════════════════════════════════════
  async dashboardV2(user: JwtUser, range: string, from?: string, to?: string) {
    const { schoolId } = this.schoolScope.scope(user);

    // ── Resolve date window from range ────────────────────
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    let start = new Date(today);
    let end = new Date(today.getTime() + 86400000); // exclusive

    if (range === 'yesterday') {
      start = new Date(today.getTime() - 86400000);
      end = new Date(today);
    } else if (range === 'week') {
      start = new Date(today.getTime() - 6 * 86400000);
    } else if (range === 'month') {
      start = new Date(today.getFullYear(), today.getMonth(), 1);
    } else if (range === 'custom' && from && to) {
      start = new Date(from);
      start.setHours(0, 0, 0, 0);
      end = new Date(to);
      end.setHours(0, 0, 0, 0);
      end = new Date(end.getTime() + 86400000);
    }

    // Previous period (same length) for comparison
    const spanMs = end.getTime() - start.getTime();
    const prevStart = new Date(start.getTime() - spanMs);
    const prevEnd = new Date(start);

    const [
      school,
      adminUser,
      totalStudents,
      boysCount,
      girlsCount,
      inactiveStudents,
      newAdmissions,
      totalTeachers,
      activeTeachers,
      studentPresent,
      studentAbsent,
      studentLate,
      studentLeave,
      teacherPresent,
      teacherAbsent,
      teacherLeave,
      feesPaid,
      feesPending,
      feesOverdue,
      pendingReports,
      upcomingExams,
    ] = await Promise.all([
      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: {
          name: true,
          logoUrl: true,
          academicYear: true,
        },
      }),
      this.prisma.user.findUnique({
        where: { id: user.id },
        select: { name: true, avatarUrl: true },
      }),
      this.prisma.studentProfile.count({
        where: { schoolId, status: 'ACTIVE' },
      }),
      this.prisma.studentProfile.count({
        where: { schoolId, status: 'ACTIVE', gender: 'MALE' },
      }),
      this.prisma.studentProfile.count({
        where: { schoolId, status: 'ACTIVE', gender: 'FEMALE' },
      }),
      this.prisma.studentProfile.count({
        where: { schoolId, status: 'INACTIVE' },
      }),
      this.prisma.studentProfile.count({
        where: {
          schoolId,
          admissionDate: { gte: start, lt: end },
        },
      }),
      this.prisma.teacherProfile.count({ where: { schoolId } }),
      this.prisma.teacherProfile.count({
        where: { schoolId, status: 'ACTIVE' },
      }),
      this.prisma.attendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'PRESENT',
        },
      }),
      this.prisma.attendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'ABSENT',
        },
      }),
      this.prisma.attendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'LATE',
        },
      }),
      this.prisma.attendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'LEAVE',
        },
      }),
      this.prisma.teacherAttendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'PRESENT',
        },
      }),
      this.prisma.teacherAttendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'ABSENT',
        },
      }),
      this.prisma.teacherAttendance.count({
        where: {
          schoolId,
          date: { gte: start, lt: end },
          status: 'LEAVE',
        },
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'PAID' },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'PENDING' },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'OVERDUE' },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.reportedPost.count({
        where: { schoolId, status: 'PENDING' },
      }),
      this.prisma.exam.findMany({
        where: { schoolId, startDate: { gte: today } },
        orderBy: { startDate: 'asc' },
        take: 5,
        include: { classRoom: { select: { name: true, section: true } } },
      }),
    ]);

    // ── Previous-period student attendance for comparison ─
    const prevStudentPresent = await this.prisma.attendance.count({
      where: {
        schoolId,
        date: { gte: prevStart, lt: prevEnd },
        status: 'PRESENT',
      },
    });

    const studentMarked = studentPresent + studentAbsent + studentLate + studentLeave;
    const studentAttendancePercent =
      totalStudents > 0 ? Math.round((studentPresent / totalStudents) * 100) : 0;
    const prevStudentPercent =
      totalStudents > 0
        ? Math.round((prevStudentPresent / totalStudents) * 100)
        : 0;

    const teacherMarked = teacherPresent + teacherAbsent + teacherLeave;
    const unmarkedTeachers = Math.max(0, activeTeachers - teacherMarked);

    return {
      meta: {
        range,
        startDate: start.toISOString(),
        endDate: end.toISOString(),
        generatedAt: new Date().toISOString(),
      },
      welcome: {
        adminName: adminUser?.name ?? 'Admin',
        adminAvatarUrl: adminUser?.avatarUrl ?? null,
        institutionName: school?.name ?? 'Your Institution',
        institutionLogoUrl: school?.logoUrl ?? null,
        academicYear: school?.academicYear ?? '2026-2027',
        todayLabel: new Date().toLocaleDateString('en-IN', {
          weekday: 'long',
          day: 'numeric',
          month: 'short',
          year: 'numeric',
        }),
      },
      students: {
        total: totalStudents,
        boys: boysCount,
        girls: girlsCount,
        inactive: inactiveStudents,
        newAdmissions,
      },
      teachers: {
        total: totalTeachers,
        active: activeTeachers,
        inactive: totalTeachers - activeTeachers,
      },
      attendance: {
        students: {
          present: studentPresent,
          absent: studentAbsent,
          late: studentLate,
          onLeave: studentLeave,
          unmarked: Math.max(0, totalStudents - studentMarked),
          presentPercent: studentAttendancePercent,
          previousPercent: prevStudentPercent,
          trend: studentAttendancePercent - prevStudentPercent,
        },
        teachers: {
          present: teacherPresent,
          absent: teacherAbsent,
          onLeave: teacherLeave,
          unmarked: unmarkedTeachers,
          presentPercent:
            activeTeachers > 0
              ? Math.round((teacherPresent / activeTeachers) * 100)
              : 0,
        },
      },
      fees: {
        collected: feesPaid._sum.amount ?? 0,
        collectedCount: feesPaid._count,
        pending: feesPending._sum.amount ?? 0,
        pendingCount: feesPending._count,
        overdue: feesOverdue._sum.amount ?? 0,
        overdueCount: feesOverdue._count,
      },
      alerts: {
        pendingReports,
        unmarkedTeacherAttendance: unmarkedTeachers,
        overdueFeesCount: feesOverdue._count,
      },
      upcomingExams: upcomingExams.map((e) => ({
        id: e.id,
        name: e.name,
        classLabel: `${e.classRoom.name}-${e.classRoom.section}`,
        startDate: e.startDate.toISOString(),
      })),
    };
  }

    // ═══════════════════════════════════════════════════
  // FEE INSTALLMENTS DRILL-DOWN
  // ═══════════════════════════════════════════════════
 

  async dashboard(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today.getTime() + 86400000);

    const [
      totalStudents,
      totalTeachers,
      totalParents,
      totalClasses,
      studentPresentToday,
      studentAbsentToday,
      teacherPresentToday,
      pendingFeesAgg,
      collectedAgg,
      upcomingExams,
      recentActivities,
      upcomingEvents,
    ] = await Promise.all([
      this.prisma.user.count({ where: { schoolId, role: 'STUDENT' } }),
      this.prisma.user.count({ where: { schoolId, role: 'TEACHER' } }),
      this.prisma.user.count({ where: { schoolId, role: 'PARENT' } }),
      this.prisma.classRoom.count({ where: { schoolId } }),
      this.prisma.attendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'PRESENT' },
      }),
      this.prisma.attendance.count({
        where: { schoolId, date: { gte: today, lt: tomorrow }, status: 'ABSENT' },
      }),
      this.prisma.attendance.count({
        where: {
          schoolId,
          date: { gte: today, lt: tomorrow },
          status: 'PRESENT',
          student: { role: 'TEACHER' },
        },
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: { in: ['PENDING', 'OVERDUE'] } },
        _sum: { amount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { schoolId, status: 'PAID' },
        _sum: { amount: true },
      }),
      this.prisma.exam.findMany({
        where: { schoolId, startDate: { gte: today } },
        orderBy: { startDate: 'asc' },
        take: 5,
        include: { classRoom: { select: { name: true, section: true } } },
      }),
      this.prisma.auditLog.findMany({
        where: { actorId: user.id },
        orderBy: { createdAt: 'desc' },
        take: 10,
      }),
      this.prisma.event.findMany({
        where: { schoolId, startAt: { gte: today } },
        orderBy: { startAt: 'asc' },
        take: 5,
      }),
    ]);

    return {
      stats: {
        totalStudents,
        totalTeachers,
        totalParents,
        totalClasses,
        todayStudentAttendance: studentPresentToday,
        todayTeacherAttendance: teacherPresentToday,
        studentsAbsentToday: studentAbsentToday,
        pendingFeesAmount: pendingFeesAgg._sum.amount ?? 0,
        pendingFeesCount: pendingFeesAgg._count,
        totalFeeCollection: collectedAgg._sum.amount ?? 0,
        upcomingExamsCount: upcomingExams.length,
      },
      upcomingExams: upcomingExams.map((e) => ({
        id: e.id,
        name: e.name,
        class: `${e.classRoom.name}-${e.classRoom.section}`,
        startDate: e.startDate.toISOString(),
      })),
      recentActivities: recentActivities.map((a) => ({
        id: a.id,
        action: a.action,
        targetType: a.targetType,
        createdAt: a.createdAt.toISOString(),
      })),
      upcomingEvents: upcomingEvents.map((e) => ({
        id: e.id,
        title: e.title,
        startAt: e.startAt.toISOString(),
        location: e.location,
      })),
    };
  }
}