import {
  ConflictException,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
  Injectable,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class CampusService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

    private async getStudentProfile(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const profile = await this.prisma.studentProfile.findFirst({
      where: {
        userId: user.id,
        schoolId,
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
    });

    if (!profile) {
      throw new NotFoundException(
        'Student profile not found for this account',
      );
    }

    return { schoolId, profile };
  }

  async getDashboard(user: JwtUser) {
  if (!user) {
    throw new ForbiddenException('Authentication required');
  }

  if (user.role === 'PUBLIC') {
    throw new ForbiddenException('Public users cannot access this dashboard');
  }

  const now = new Date();
  const todayStart = new Date(now);
  todayStart.setHours(0, 0, 0, 0);

  const tomorrow = new Date(todayStart);
  tomorrow.setDate(tomorrow.getDate() + 1);

  // ============================================
  // SUPER ADMIN — PLATFORM-WIDE DASHBOARD
  // ============================================
  if (user.role === 'SUPER_ADMIN') {
    const [
      totalInstitutions,
      activeInstitutions,
      pendingInstitutions,
      schools,
      colleges,
      totalStudents,
      totalTeachers,
      totalAdmins,
      totalStaff,
      recentInstitutions,
    ] = await Promise.all([
      this.prisma.school.count(),

      this.prisma.school.count({
        where: { status: 'ACTIVE' },
      }),

      this.prisma.school.count({
        where: { status: 'PENDING' },
      }),

      this.prisma.school.count({
        where: { institutionType: 'SCHOOL' },
      }),

      this.prisma.school.count({
        where: { institutionType: 'COLLEGE' },
      }),

      this.prisma.user.count({
        where: {
          role: { in: ['STUDENT', 'COLLEGE_STUDENT'] },
        },
      }),

      this.prisma.user.count({
        where: {
          role: { in: ['TEACHER', 'COLLEGE_FACULTY'] },
        },
      }),

      this.prisma.user.count({
        where: {
          role: { in: ['ADMIN', 'COLLEGE_ADMIN'] },
        },
      }),

      this.prisma.user.count({
        where: { role: 'STAFF' },
      }),

      this.prisma.school.findMany({
        orderBy: { createdAt: 'desc' },
        take: 5,
        select: {
          id: true,
          name: true,
          code: true,
          institutionType: true,
          status: true,
          city: true,
          createdAt: true,
        },
      }),
    ]);

    return {
      scope: 'PLATFORM',
      role: user.role,
      generatedAt: now.toISOString(),

      institutions: {
        total: totalInstitutions,
        active: activeInstitutions,
        pending: pendingInstitutions,
        schools,
        colleges,
      },

      users: {
        students: totalStudents,
        teachers: totalTeachers,
        admins: totalAdmins,
        staff: totalStaff,
        total:
          totalStudents +
          totalTeachers +
          totalAdmins +
          totalStaff,
      },

      recentInstitutions,
    };
  }

  // ============================================
  // ALL OTHER ROLES — OWN INSTITUTION ONLY
  // ============================================
  const { schoolId } = this.schoolScope.scope(user);

  const school = await this.prisma.school.findUnique({
    where: { id: schoolId },
    select: {
      id: true,
      name: true,
      code: true,
      institutionType: true,
      logoUrl: true,
      bannerUrl: true,
      academicYear: true,
      status: true,
    },
  });

  if (!school) {
    throw new NotFoundException('Institution not found');
  }

  // ============================================
  // STUDENT / COLLEGE STUDENT / PARENT
  // ============================================
  if (
    user.role === 'STUDENT' ||
    user.role === 'COLLEGE_STUDENT' ||
    user.role === 'PARENT'
  ) {
    return {
      scope: 'PERSONAL',
      role: user.role,
      school,
      data: await this.summary(user),
    };
  }

  // ============================================
  // TEACHER / COLLEGE FACULTY
  // ============================================
  if (
    user.role === 'TEACHER' ||
    user.role === 'COLLEGE_FACULTY'
  ) {
    const profile = await this.prisma.teacherProfile.findUnique({
      where: { userId: user.id },
      select: {
        subjects: true,
        classRoomIds: true,
        employeeNo: true,
      },
    });

    const classRoomIds = profile?.classRoomIds ?? [];

    const [
      assignedClasses,
      homeworkAssignments,
      upcomingHomework,
      todayAttendance,
    ] = await Promise.all([
      classRoomIds.length
        ? this.prisma.classRoom.count({
            where: {
              id: { in: classRoomIds },
              schoolId,
            },
          })
        : 0,

      this.prisma.homeworkAssignment.count({
        where: {
          schoolId,
          teacherId: user.id,
        },
      }),

      this.prisma.homeworkAssignment.findMany({
        where: {
          schoolId,
          teacherId: user.id,
          dueDate: { gte: now },
        },
        orderBy: { dueDate: 'asc' },
        take: 5,
        select: {
          id: true,
          title: true,
          subject: true,
          dueDate: true,
        },
      }),

      this.prisma.teacherAttendance.findFirst({
        where: {
          schoolId,
          teacherId: user.id,
          date: {
            gte: todayStart,
            lt: tomorrow,
          },
        },
        select: {
          status: true,
          checkIn: true,
          checkOut: true,
        },
      }),
    ]);

    return {
      scope: 'TEACHER',
      role: user.role,
      school,

      teacher: {
        employeeNo: profile?.employeeNo ?? null,
        subjects: profile?.subjects ?? [],
        assignedClasses,
        homeworkAssignments,
        todayAttendance: todayAttendance?.status ?? 'NO_DATA',
        checkIn: todayAttendance?.checkIn?.toISOString() ?? null,
        checkOut: todayAttendance?.checkOut?.toISOString() ?? null,
      },

      upcomingHomework: upcomingHomework.map((item) => ({
        ...item,
        dueDate: item.dueDate.toISOString(),
      })),
    };
  }

  if (
  user.role !== 'ADMIN' &&
  user.role !== 'COLLEGE_ADMIN'
) {
  throw new ForbiddenException(
    'Dashboard access not permitted',
  );
}

  // ============================================
  // ADMIN / COLLEGE ADMIN / STAFF
  // ============================================

  const [
  totalStudents,
  totalTeachers,
  totalStaff,
  totalAdmins,
  totalClasses,
  classRooms,
  studentAttendance,
  teacherAttendance,
  pendingFees,
  collectedFees,
  unreadMessages,
  recentPosts,
] = await Promise.all([
  
    this.prisma.user.count({
      where: {
        schoolId,
        role: {
          in: ['STUDENT', 'COLLEGE_STUDENT'],
        },
      },
    }),

    this.prisma.user.count({
      where: {
        schoolId,
        role: {
          in: ['TEACHER', 'COLLEGE_FACULTY'],
        },
      },
    }),

    this.prisma.user.count({
      where: {
        schoolId,
        role: 'STAFF',
      },
    }),

    this.prisma.user.count({
      where: {
        schoolId,
        role: {
          in: ['ADMIN', 'COLLEGE_ADMIN'],
        },
      },
    }),

    this.prisma.classRoom.count({
      where: { schoolId },
    }),

    this.prisma.classRoom.findMany({
      where: { schoolId },
      orderBy: [
        { name: 'asc' },
        { section: 'asc' },
      ],
      select: {
        id: true,
        name: true,
        section: true,
        _count: {
          select: {
            students: true,
          },
        },
      },
    }),

    this.prisma.attendance.groupBy({
      by: ['status'],
      where: {
        schoolId,
        date: {
          gte: todayStart,
          lt: tomorrow,
        },
      },
      _count: {
        _all: true,
      },
    }),

    this.prisma.teacherAttendance.groupBy({
      by: ['status'],
      where: {
        schoolId,
        date: {
          gte: todayStart,
          lt: tomorrow,
        },
      },
      _count: {
        _all: true,
      },
    }),

    this.prisma.fee.aggregate({
      where: {
        schoolId,
        status: {
          in: ['PENDING', 'OVERDUE'],
        },
      },
      _sum: {
        amount: true,
        paidAmount: true,
      },
      _count: {
        _all: true,
      },
    }),

    this.prisma.fee.aggregate({
  where: {
    schoolId,
    status: 'PAID',
  },
  _sum: {
    amount: true,
  },
  _count: {
    _all: true,
  },
}),

   

    this.prisma.message.count({
      where: {
        receiverId: user.id,
        readAt: null,
      },
    }),

    this.prisma.post.count({
      where: {
        schoolId,
        createdAt: {
          gte: new Date(Date.now() - 24 * 60 * 60 * 1000),
        },
      },
    }),
  ]);

  const getStatusCount = (
    rows: { status: string; _count: { _all: number } }[],
    status: string,
  ) =>
    rows.find((row) => row.status === status)?._count._all ?? 0;

  const studentPresent = getStatusCount(
    studentAttendance,
    'PRESENT',
  );

  const studentAbsent = getStatusCount(
    studentAttendance,
    'ABSENT',
  );

  const studentLate = getStatusCount(
    studentAttendance,
    'LATE',
  );

  const teacherPresent = getStatusCount(
    teacherAttendance,
    'PRESENT',
  );

  const teacherAbsent = getStatusCount(
    teacherAttendance,
    'ABSENT',
  );

  const pendingAmount =
    Number(pendingFees._sum.amount ?? 0) -
    Number(pendingFees._sum.paidAmount ?? 0);

  return {
    scope: 'INSTITUTION',
    role: user.role,
    generatedAt: now.toISOString(),
    school,

    overview: {
      totalStudents,
      totalTeachers,
      totalStaff,
      totalAdmins,
      totalClasses,
    },

    studentAttendance: {
      present: studentPresent,
      absent: studentAbsent,
      late: studentLate,
      total:
        studentAttendance.reduce(
          (sum, item) => sum + item._count._all,
          0,
        ),
    },

    teacherAttendance: {
      present: teacherPresent,
      absent: teacherAbsent,
      total:
        teacherAttendance.reduce(
          (sum, item) => sum + item._count._all,
          0,
        ),
    },

    fees: {
  pendingAmount: Math.max(0, pendingAmount),
  pendingCount: pendingFees._count._all,
  collectedAmount: Number(
    collectedFees._sum.amount ?? 0,
  ),
  paidFeeCount: collectedFees._count._all,
},

   

    classes: classRooms.map((item) => ({
      id: item.id,
      name: item.name,
      section: item.section,
      studentCount: item._count.students,
    })),

    activity: {
      unreadMessages,
      recentPosts,
    },
  };
}

  async getStudentDashboard(user: JwtUser) {
    if (user.role !== 'STUDENT') {
      throw new ForbiddenException('Student access only');
    }

    const { schoolId, profile } = await this.getStudentProfile(user);

    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const thirtyDaysAgo = new Date();
    thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

    const [
      student,
      fees,
      attendance,
      pendingHomeworkCount,
      upcomingExams,
    ] = await Promise.all([
      this.prisma.user.findUnique({
        where: { id: user.id },
        select: {
          id: true,
          name: true,
          avatarUrl: true,
        },
      }),

      this.prisma.fee.findMany({
        where: {
          schoolId,
          studentId: user.id,
          status: { in: ['PENDING', 'OVERDUE'] },
        },
        select: {
          amount: true,
          paidAmount: true,
          status: true,
        },
      }),

      this.prisma.attendance.findMany({
        where: {
          schoolId,
          studentId: user.id,
          date: { gte: thirtyDaysAgo },
        },
        select: {
          date: true,
          status: true,
          checkIn: true,
        },
        orderBy: { date: 'desc' },
      }),

      this.prisma.homework.count({
        where: {
          schoolId,
          studentId: user.id,
          submitted: false,
        },
      }),

      profile.classRoomId
        ? this.prisma.exam.findMany({
            where: {
              schoolId,
              classRoomId: profile.classRoomId,
              published: true,
              endDate: { gte: today },
            },
            select: {
              id: true,
              name: true,
              category: true,
              startDate: true,
              endDate: true,
            },
            orderBy: { startDate: 'asc' },
            take: 5,
          })
        : Promise.resolve([]),
    ]);

    const totalDays = attendance.length;
    const presentDays = attendance.filter(
      (item) => item.status === 'PRESENT',
    ).length;

    const attendancePercentage =
      totalDays > 0
        ? Math.round((presentDays / totalDays) * 100)
        : 0;

    const pendingFeeAmount = fees.reduce(
      (total, fee) =>
        total +
        Math.max(
          0,
          Number(fee.amount) - Number(fee.paidAmount ?? 0),
        ),
      0,
    );

    

    return {
      student: {
        id: student?.id ?? user.id,
        name: student?.name ?? user.name,
        avatarUrl: student?.avatarUrl ?? null,
        admissionNo: profile.admissionNo,
        rollNo: profile.rollNo,
        classRoom: profile.classRoom
          ? {
              id: profile.classRoom.id,
              name: profile.classRoom.name,
              section: profile.classRoom.section,
            }
          : null,
      },
      attendance: {
        percentage: attendancePercentage,
        totalDays,
        presentDays,
      },
      fees: {
        pendingAmount: pendingFeeAmount,
        pendingCount: fees.length,
      },
      homework: {
        pendingCount: pendingHomeworkCount,
      },
      exams: {
        upcomingCount: upcomingExams.length,
        items: upcomingExams.map((exam) => ({
          id: exam.id,
          name: exam.name,
          category: exam.category,
          startDate: exam.startDate.toISOString(),
          endDate: exam.endDate.toISOString(),
        })),
      },
    };
  }

  async getStudentTimetable(user: JwtUser) {
    if (user.role !== 'STUDENT') {
      throw new ForbiddenException('Student access only');
    }

    const { schoolId, profile } = await this.getStudentProfile(user);

    if (!profile.classRoomId) {
      return {
        classRoom: null,
        dayOfWeek: null,
        items: [],
      };
    }

    const date = new Date();
    const jsDay = date.getDay();
    const dayOfWeek = jsDay === 0 ? 7 : jsDay;

    const periods = await this.prisma.timetable.findMany({
      where: {
        schoolId,
        classRoomId: profile.classRoomId,
        dayOfWeek,
      },
      orderBy: { period: 'asc' },
      select: {
        id: true,
        period: true,
        subject: true,
        startTime: true,
        endTime: true,
        teacherId: true,
      },
    });

    const teacherIds = [
      ...new Set(
        periods
          .map((period) => period.teacherId)
          .filter((id): id is string => Boolean(id)),
      ),
    ];

    const teachers = teacherIds.length
      ? await this.prisma.user.findMany({
          where: {
            id: { in: teacherIds },
            schoolId,
          },
          select: {
            id: true,
            name: true,
          },
        })
      : [];

    const teacherNames = new Map(
      teachers.map((teacher) => [teacher.id, teacher.name]),
    );

    return {
      classRoom: profile.classRoom,
      dayOfWeek,
      items: periods.map((period) => ({
        id: period.id,
        period: period.period,
        subject: period.subject,
        startTime: period.startTime,
        endTime: period.endTime,
        teacherName: period.teacherId
          ? teacherNames.get(period.teacherId) ?? 'Not assigned'
          : 'Not assigned',
      })),
    };
  }

    async getFees(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    

    const studentId = await this.getParentStudentId(user);

    const fees = await this.prisma.fee.findMany({
      where: { schoolId, studentId },
      orderBy: { dueDate: 'asc' },
    });

    const pending = fees.filter((f) => f.status === 'PENDING');
    const overdue = fees.filter((f) => f.status === 'OVERDUE');
    const paid = fees.filter((f) => f.status === 'PAID');

    return {
      fees: fees.map((f) => ({
        id: f.id,
        title: f.title,
        amount: f.amount,
        status: f.status,
        dueDate: f.dueDate.toISOString(),
        paidAt: f.paidAt?.toISOString() ?? null,
        daysUntilDue: Math.floor(
          (f.dueDate.getTime() - Date.now()) / 86400000,
        ),
      })),
      summary: {
        totalPending: pending.reduce((s, f) => s + f.amount, 0),
        totalOverdue: overdue.reduce((s, f) => s + f.amount, 0),
        totalPaid: paid.reduce((s, f) => s + f.amount, 0),
        pendingCount: pending.length,
        overdueCount: overdue.length,
        paidCount: paid.length,
        totalCount: fees.length,
      },
    };
  }

  async payFee(user: JwtUser, feeId: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const fee = await this.prisma.fee.findUnique({
      where: { id: feeId },
    });
    if (!fee) throw new NotFoundException('Fee not found');
    if (fee.schoolId !== schoolId) {
      throw new NotFoundException('Fee not found');
    }
    if (fee.status === 'PAID') {
      throw new ConflictException('Fee already paid');
    }

    const updated = await this.prisma.fee.update({
      where: { id: feeId },
      data: {
        status: 'PAID',
        paidAt: new Date(),
      },
    });

    // Audit
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'fee.paid',
        targetType: 'Fee',
        targetId: feeId,
        metadata: {
          amount: fee.amount,
          title: fee.title,
        },
      },
    });

    return {
      id: updated.id,
      status: updated.status,
      paidAt: updated.paidAt?.toISOString(),
      message: 'Payment recorded successfully',
    };
  }

  

  async getAttendance(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const studentId = await this.getParentStudentId(user);

    

    const records = await this.prisma.attendance.findMany({
      where: { schoolId, studentId },
      orderBy: { date: 'desc' },
      take: 60,
    });

    const total = records.length;
    const present = records.filter((r) => r.status === 'PRESENT').length;
    const percent = total > 0 ? Math.round((present / total) * 100) : 0;

    return {
      records: records.map((r) => ({
        id: r.id,
        date: r.date.toISOString(),
        status: r.status,
        gate: r.gate,
        checkIn: r.checkIn?.toISOString() ?? null,
        checkOut: r.checkOut?.toISOString() ?? null,
      })),
      total,
      present,
      percent,
    };
  }

    async summary(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const studentId = await this.getParentStudentId(user);

    

    const student = await this.prisma.user.findUnique({
      where: { id: studentId },
      select: {
        id: true,
        name: true,
        avatarUrl: true,
        role: true,
      },
    });

    // 1. Fees summary
    const fees = await this.prisma.fee.findMany({
      where: { schoolId, studentId },
    });
    const totalPending = fees
      .filter((f) => f.status === 'PENDING')
      .reduce((s, f) => s + f.amount, 0);
    const totalOverdue = fees
      .filter((f) => f.status === 'OVERDUE')
      .reduce((s, f) => s + f.amount, 0);
    const totalPaid = fees
      .filter((f) => f.status === 'PAID')
      .reduce((s, f) => s + f.amount, 0);

    // 2. Attendance summary (last 30 days)
    const thirtyDaysAgo = new Date(Date.now() - 30 * 86400000);
    const attendance = await this.prisma.attendance.findMany({
      where: {
        schoolId,
        studentId,
        date: { gte: thirtyDaysAgo },
      },
      orderBy: { date: 'desc' },
    });
    const totalDays = attendance.length;
    const presentDays = attendance.filter(
      (a) => a.status === 'PRESENT',
    ).length;
    const attendancePercent =
        totalDays > 0 ? Math.round((presentDays / totalDays) * 100) : 0;

    // 3. Today's attendance status
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const todayAttendance = attendance.find((a) => {
      const d = new Date(a.date);
      d.setHours(0, 0, 0, 0);
      return d.getTime() === today.getTime();
    });

    // 4. Pending homework
    const homework = await this.prisma.homework.findMany({
      where: {
        schoolId,
        studentId,
        submitted: false,
      },
      orderBy: { dueDate: 'asc' },
      take: 5,
    });

    // 5. Upcoming events
    const events = await this.prisma.event.findMany({
      where: {
        schoolId,
        startAt: { gte: new Date() },
      },
      orderBy: { startAt: 'asc' },
      take: 3,
      include: {
        rsvps: {
          where: { userId: user.id },
          select: { id: true },
        },
      },
    });

    // 6. Unread messages
    const unreadMessages = await this.prisma.message.count({
      where: {
        receiverId: user.id,
        readAt: null,
      },
    });

    // 7. Recent posts count (for feed badge)
    const recentPosts = await this.prisma.post.count({
      where: {
        schoolId,
        createdAt: { gte: new Date(Date.now() - 86400000) },
      },
    });

    return {
      student: {
        id: student?.id ?? '',
        name: student?.name ?? 'Student',
        avatarUrl: student?.avatarUrl,
      },
      fees: {
        totalPending,
        totalOverdue,
        totalPaid,
        pendingCount: fees.filter((f) => f.status === 'PENDING').length,
      },
      attendance: {
        percent: attendancePercent,
        totalDays,
        presentDays,
        todayStatus: todayAttendance?.status ?? 'NO_DATA',
        todayCheckIn: todayAttendance?.checkIn?.toISOString() ?? null,
      },
      homework: {
        pendingCount: homework.length,
        items: homework.map((h) => ({
          id: h.id,
          subject: h.subject,
          title: h.title,
          dueDate: h.dueDate.toISOString(),
        })),
      },
      events: {
        upcomingCount: events.length,
        items: events.map((e) => ({
          id: e.id,
          title: e.title,
          category: e.category,
          startAt: e.startAt.toISOString(),
          location: e.location,
          rsvp: e.rsvps.length > 0,
        })),
      },
      unreadMessages,
      recentPosts,
    };
  }


async getHomework(user: JwtUser) {
  // Students receive assignments created for their classroom.
  if (
    user.role === 'STUDENT' ||
    user.role === 'COLLEGE_STUDENT'
  ) {
    const { schoolId, profile } =
      await this.getStudentProfile(user);

    if (!profile.classRoomId) {
      return [];
    }

    const assignments =
      await this.prisma.homeworkAssignment.findMany({
        where: {
          schoolId,
          classRoomId: profile.classRoomId,
        },
        include: {
          classRoom: {
            select: {
              name: true,
              section: true,
            },
          },
          teacher: {
            select: {
              name: true,
            },
          },
          submissions: {
            where: {
              studentId: user.id,
            },
            take: 1,
            include: {
              attachments: true,
            },
          },
        },
        orderBy: {
          dueDate: 'asc',
        },
      });

    return assignments.map((assignment) => {
      const submission =
        assignment.submissions[0] ?? null;

      return {
        id: assignment.id,
        subject: assignment.subject,
        title: assignment.title,
        description: assignment.description,
        dueDate: assignment.dueDate.toISOString(),
        submitted: !!submission,

        // Assignment attachment
        attachmentUrl: assignment.attachmentUrl,
        attachmentName: assignment.attachmentName,

        teacherName: assignment.teacher.name,
        className: assignment.classRoom.name,
        section: assignment.classRoom.section,

        // Student submission
        submissionId: submission?.id ?? null,
        submissionStatus: submission?.status ?? 'PENDING',
        answer: submission?.answer ?? null,
        submittedAt:
          submission?.submittedAt?.toISOString() ?? null,
        marks: submission?.marks ?? null,
        feedback: submission?.feedback ?? null,

        // Multiple student attachments
        attachments: submission?.attachments ?? [],
      };
    });
  }

  // Preserve existing parent homework behavior.
  const { schoolId } = this.schoolScope.scope(user);

  const studentId =
    user.role === 'PARENT'
      ? (
          await this.prisma.user.findUnique({
            where: { id: user.id },
            select: { parentOf: true },
          })
        )?.parentOf ?? user.id
      : user.id;

  const items = await this.prisma.homework.findMany({
    where: { schoolId, studentId },
    orderBy: { dueDate: 'asc' },
  });

  return items.map((h) => ({
    id: h.id,
    subject: h.subject,
    title: h.title,
    description: h.description,
    dueDate: h.dueDate.toISOString(),
    submitted: h.submitted,
  }));
}




async submitStudentHomework(
  user: JwtUser,
  assignmentId: string,
  body: {
    answer?: string;
    attachmentUrl?: string;
    attachmentName?: string;
    attachments?: {
      fileName: string;
      fileUrl: string;
      publicId?: string;
      mimeType?: string;
      fileSize?: number;
    }[];
  },
) {
  const { schoolId, profile } = await this.getStudentProfile(user);

  if (!profile.classRoomId) {
    throw new ForbiddenException(
      'You are not assigned to a classroom',
    );
  }

  const assignment =
    await this.prisma.homeworkAssignment.findFirst({
      where: {
        id: assignmentId,
        schoolId,
        classRoomId: profile.classRoomId,
      },
    });

  if (!assignment) {
    throw new NotFoundException(
      'Homework assignment not found for your classroom',
    );
  }

  const answer = body.answer?.trim() || null;

  const attachments = body.attachments ?? [];

  // Backward compatibility with the previous single-file API.
  if (attachments.length === 0 && body.attachmentUrl?.trim()) {
    attachments.push({
      fileName: body.attachmentName?.trim() || 'Attachment',
      fileUrl: body.attachmentUrl.trim(),
    });
  }

  if (!answer && attachments.length === 0) {
    throw new ConflictException(
      'Please enter an answer or attach your completed work',
    );
  }

  const existing =
    await this.prisma.homeworkSubmission.findUnique({
      where: {
        assignmentId_studentId: {
          assignmentId,
          studentId: user.id,
        },
      },
    });

  if (existing?.status === 'REVIEWED') {
    throw new ConflictException(
      'This homework has already been reviewed and cannot be resubmitted',
    );
  }

  return this.prisma.$transaction(async (tx) => {
    const submission = await tx.homeworkSubmission.upsert({
      where: {
        assignmentId_studentId: {
          assignmentId,
          studentId: user.id,
        },
      },
      create: {
        assignmentId,
        studentId: user.id,
        answer,
        attachmentUrl: attachments[0]?.fileUrl ?? null,
        attachmentName: attachments[0]?.fileName ?? null,
        status: 'SUBMITTED',
        submittedAt: new Date(),
      },
      update: {
        answer,
        attachmentUrl: attachments[0]?.fileUrl ?? null,
        attachmentName: attachments[0]?.fileName ?? null,
        status: 'SUBMITTED',
        submittedAt: new Date(),
      },
    });

    // Replace the previous attachment list on resubmission.
    await tx.homeworkSubmissionAttachment.deleteMany({
      where: {
        submissionId: submission.id,
      },
    });

    if (attachments.length > 0) {
      await tx.homeworkSubmissionAttachment.createMany({
        data: attachments.map((file) => ({
          submissionId: submission.id,
          fileName: file.fileName,
          fileUrl: file.fileUrl,
          publicId: file.publicId ?? null,
          mimeType: file.mimeType ?? null,
          fileSize: file.fileSize ?? null,
        })),
      });
    }

    return tx.homeworkSubmission.findUnique({
      where: {
        id: submission.id,
      },
      include: {
        attachments: true,
      },
    });
  });
}
async getStudentReportCard(user: JwtUser) {
  if (user.role !== 'STUDENT') {
    throw new ForbiddenException('Student access only');
  }

  const { schoolId, profile } = await this.getStudentProfile(user);

  if (!profile.classRoomId) {
    throw new NotFoundException(
      'You are not assigned to a classroom',
    );
  }

  const [student, school, exams, attendance] = await Promise.all([
    this.prisma.user.findUnique({
      where: { id: user.id },
      select: {
        id: true,
        name: true,
        avatarUrl: true,
      },
    }),

    this.prisma.school.findUnique({
      where: { id: schoolId },
      select: {
        id: true,
        name: true,
        logoUrl: true,
        addressLine1: true,
        city: true,
        state: true,
        academicYear: true,
      },
    }),

    this.prisma.exam.findMany({
      where: {
        schoolId,
        classRoomId: profile.classRoomId,
        published: true,
        marks: {
          some: {
            studentId: profile.id,
          },
        },
      },
      include: {
        marks: {
          where: {
            studentId: profile.id,
          },
          orderBy: {
            subject: 'asc',
          },
        },
      },
      orderBy: {
        startDate: 'desc',
      },
    }),

    this.prisma.attendance.findMany({
      where: {
        schoolId,
        studentId: user.id,
      },
      select: {
        status: true,
      },
    }),
  ]);

  if (!school) {
    throw new NotFoundException('Institution not found');
  }

  const getGrade = (percentage: number): string => {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B';
    if (percentage >= 60) return 'C';
    if (percentage >= 50) return 'D';
    if (percentage >= 35) return 'E';
    return 'F';
  };

  const attendanceTotal = attendance.length;

  const attendancePresent = attendance.filter((item) =>
    ['PRESENT', 'LATE', 'HALF_DAY'].includes(item.status),
  ).length;

  const attendancePercentage =
    attendanceTotal > 0
      ? Number(
          ((attendancePresent / attendanceTotal) * 100).toFixed(2),
        )
      : 0;

  const reportCards = exams.map((exam) => {
    const subjects = exam.marks.map((mark) => {
      const marksObtained = Number(mark.marksObtained);
      const maxMarks = Number(mark.maxMarks);

      const percentage =
        maxMarks > 0
          ? Number(((marksObtained / maxMarks) * 100).toFixed(2))
          : 0;

      // Scale the exam pass threshold to the subject's maximum marks.
      const subjectPassMarks =
        exam.maxMarks > 0
          ? (exam.passMarks / exam.maxMarks) * maxMarks
          : 0;

      const passed = marksObtained >= subjectPassMarks;

      return {
        id: mark.id,
        subject: mark.subject,
        marksObtained,
        maxMarks,
        percentage,
        grade: mark.grade || getGrade(percentage),
        remarks: mark.remarks ?? null,
        passed,
      };
    });

    const totalMarks = subjects.reduce(
      (sum, item) => sum + item.marksObtained,
      0,
    );

    const totalMaxMarks = subjects.reduce(
      (sum, item) => sum + item.maxMarks,
      0,
    );

    const percentage =
      totalMaxMarks > 0
        ? Number(((totalMarks / totalMaxMarks) * 100).toFixed(2))
        : 0;

    const passed =
      subjects.length > 0 && subjects.every((item) => item.passed);

    return {
      id: exam.id,
      examName: exam.name,
      category: exam.category,
      academicYear: exam.academicYear,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      subjects,
      summary: {
        totalMarks: Number(totalMarks.toFixed(2)),
        totalMaxMarks,
        percentage,
        overallGrade: getGrade(percentage),
        result: passed ? 'PASS' : 'FAIL',
        subjectsPassed: subjects.filter((item) => item.passed).length,
        subjectsFailed: subjects.filter((item) => !item.passed).length,
        totalSubjects: subjects.length,
      },
    };
  });

  return {
    institution: {
      id: school.id,
      name: school.name,
      logoUrl: school.logoUrl,
      address: [
        school.addressLine1,
        school.city,
        school.state,
      ]
        .filter(Boolean)
        .join(', '),
      academicYear: school.academicYear,
    },

    student: {
      id: profile.id,
      userId: student?.id ?? user.id,
      name: student?.name ?? user.name,
      avatarUrl: student?.avatarUrl ?? null,
      admissionNo: profile.admissionNo || null,
      rollNo: profile.rollNo || null,
      classRoom: profile.classRoom
        ? {
            name: profile.classRoom.name,
            section: profile.classRoom.section,
          }
        : null,
    },

    attendance: {
      totalDays: attendanceTotal,
      presentDays: attendancePresent,
      absentDays: attendance.filter(
        (item) => item.status === 'ABSENT',
      ).length,
      percentage: attendancePercentage,
    },

    exams: reportCards,
    generatedAt: new Date().toISOString(),
  };
}

async getParentChildren(user: JwtUser) {
  if (user.role !== 'PARENT') {
    throw new ForbiddenException('Parent access only');
  }

  const links = await this.prisma.parentChild.findMany({
    where: {
      parentId: user.id,
      child: {
        schoolId: user.schoolId,
        role: {
          in: ['STUDENT', 'COLLEGE_STUDENT'],
        },
      },
    },
    select: {
      child: {
        select: {
          id: true,
          name: true,
          email: true,
          avatarUrl: true,
          studentProfile: {
            select: {
              id: true,
              admissionNo: true,
              rollNo: true,
              classRoom: {
                select: {
                  id: true,
                  name: true,
                  section: true,
                },
              },
            },
          },
        },
      },
    },
  });

  return links.map(({ child }) => ({
    id: child.id,
    name: child.name,
    email: child.email,
    avatarUrl: child.avatarUrl,
    admissionNo: child.studentProfile?.admissionNo ?? null,
    rollNo: child.studentProfile?.rollNo ?? null,
    classRoom: child.studentProfile?.classRoom ?? null,
  }));
}


private async getParentStudentIds(user: JwtUser): Promise<string[]> {
  if (user.role !== 'PARENT') {
    return [user.id];
  }

  const links = await this.prisma.parentChild.findMany({
    where: {
      parentId: user.id,
      child: {
        schoolId: user.schoolId,
        role: {
          in: ['STUDENT', 'COLLEGE_STUDENT'],
        },
      },
    },
    select: {
      childId: true,
    },
  });

  const studentIds = links.map((link) => link.childId);

  if (studentIds.length === 0) {
    throw new ForbiddenException(
      'No student is linked to your parent account. Please contact the school administrator.',
    );
  }

  return studentIds;
}

private async getParentStudentId(
  user: JwtUser,
  selectedStudentId?: string,
): Promise<string> {
  const studentIds = await this.getParentStudentIds(user);

  if (user.role !== 'PARENT') {
    return user.id;
  }

  if (selectedStudentId) {
    if (!studentIds.includes(selectedStudentId)) {
      throw new ForbiddenException(
        'You are not authorized to access this student.',
      );
    }

    return selectedStudentId;
  }

  if (studentIds.length > 1) {
    throw new BadRequestException(
      'Please select a student.',
    );
  }

  return studentIds[0];
}



async validateStudentHomeworkAssignment(
  user: JwtUser,
  assignmentId: string,
) {
  const { schoolId, profile } =
    await this.getStudentProfile(user);

  if (!profile.classRoomId) {
    throw new ForbiddenException(
      'You are not assigned to a classroom',
    );
  }

  const assignment =
    await this.prisma.homeworkAssignment.findFirst({
      where: {
        id: assignmentId,
        schoolId,
        classRoomId: profile.classRoomId,
      },
      select: {
        id: true,
      },
    });

  if (!assignment) {
    throw new NotFoundException(
      'Homework assignment not found for your classroom',
    );
  }

  return assignment;
}
}



