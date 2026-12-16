
import {
  ConflictException,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
  ServiceUnavailableException,
  Injectable,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class CampusService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
    private readonly notifications: NotificationsService,
  ) {}

  // =========================================================
  // COMMON STUDENT / PARENT HELPERS
  // =========================================================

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
            academicYear: true,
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

  private async getParentStudentIds(user: JwtUser): Promise<string[]> {
    if (user.role !== 'PARENT') return [user.id];

    const { schoolId } = this.schoolScope.scope(user);
    const parent = await this.prisma.user.findUnique({
      where: { id: user.id },
      select: { email: true, parentOf: true },
    });
    if (!parent) throw new ForbiddenException('Parent account not found.');

    const [links, guardianProfiles, legacyChild] = await Promise.all([
      this.prisma.parentChild.findMany({
        where: {
          parentId: user.id,
          child: { schoolId, role: { in: ['STUDENT', 'COLLEGE_STUDENT'] } },
        },
        select: { childId: true },
      }),
      this.prisma.studentProfile.findMany({
        where: {
          schoolId,
          guardianEmail: { equals: parent.email, mode: 'insensitive' },
        },
        select: { userId: true },
      }),
      parent.parentOf
        ? this.prisma.user.findFirst({
            where: {
              id: parent.parentOf,
              schoolId,
              role: { in: ['STUDENT', 'COLLEGE_STUDENT'] },
            },
            select: { id: true },
          })
        : Promise.resolve(null),
    ]);

    const studentIds = [...new Set([
      ...links.map((link) => link.childId),
      ...guardianProfiles.map((profile) => profile.userId),
      ...(legacyChild ? [legacyChild.id] : []),
    ])];

    if (studentIds.length === 0) {
      throw new ForbiddenException(
        'No student is linked to your parent account. Please contact the school administrator.',
      );
    }
    return studentIds.sort((a, b) => a.localeCompare(b));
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

    // Older parent pages may not send a selected student yet. Use the same
    // stable default child until the parent chooses another child in the UI.
    return studentIds[0];
  }

  private getFeeStatus(fee: {
    amount: number;
    paidAmount: number;
    dueDate: Date;
  }): string {
    const amount = Number(fee.amount);
    const paidAmount = Number(fee.paidAmount ?? 0);

    const remainingAmount = Math.max(
      0,
      amount - paidAmount,
    );

    if (remainingAmount === 0) {
      return 'PAID';
    }

    if (paidAmount > 0) {
      return 'PARTIAL';
    }

    if (new Date(fee.dueDate).getTime() < Date.now()) {
      return 'OVERDUE';
    }

    return 'PENDING';
  }

  private getFeeBalance(fee: {
    amount: number;
    paidAmount: number;
  }): number {
    return Math.max(
      0,
      Number(fee.amount) - Number(fee.paidAmount ?? 0),
    );
  }

  // =========================================================
  // DASHBOARD
  // =========================================================

  async getDashboard(user: JwtUser, selectedStudentId?: string) {
    if (!user) {
      throw new ForbiddenException(
        'Authentication required',
      );
    }

    if (user.role === 'PUBLIC') {
      throw new ForbiddenException(
        'Public users cannot access this dashboard',
      );
    }

    const now = new Date();

    const todayStart = new Date(now);
    todayStart.setHours(0, 0, 0, 0);

    const tomorrow = new Date(todayStart);
    tomorrow.setDate(tomorrow.getDate() + 1);

    // ---------------------------------------------------------
    // SUPER ADMIN DASHBOARD
    // ---------------------------------------------------------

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
            role: {
              in: ['STUDENT', 'COLLEGE_STUDENT'],
            },
          },
        }),

        this.prisma.user.count({
          where: {
            role: {
              in: ['TEACHER', 'COLLEGE_FACULTY'],
            },
          },
        }),

        this.prisma.user.count({
          where: {
            role: {
              in: ['ADMIN', 'COLLEGE_ADMIN'],
            },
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

    // ---------------------------------------------------------
    // INSTITUTION SCOPE
    // ---------------------------------------------------------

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

    // ---------------------------------------------------------
    // STUDENT / COLLEGE STUDENT / PARENT
    // ---------------------------------------------------------

    if (
      [
        'STUDENT',
        'COLLEGE_STUDENT',
        'PARENT',
      ].includes(user.role)
    ) {
      return {
        scope: 'PERSONAL',
        role: user.role,
        school,
        data: await this.summary(user, selectedStudentId),
      };
    }

    // ---------------------------------------------------------
    // TEACHER / COLLEGE FACULTY
    // ---------------------------------------------------------

    if (
      [
        'TEACHER',
        'COLLEGE_FACULTY',
      ].includes(user.role)
    ) {
      const profile =
        await this.prisma.teacherProfile.findUnique({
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
          todayAttendance:
            todayAttendance?.status ?? 'NO_DATA',
          checkIn:
            todayAttendance?.checkIn?.toISOString() ?? null,
          checkOut:
            todayAttendance?.checkOut?.toISOString() ?? null,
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

    // ---------------------------------------------------------
    // ADMIN DASHBOARD
    // ---------------------------------------------------------

    const [
      totalStudents,
      totalTeachers,
      totalStaff,
      totalAdmins,
      totalClasses,
      classRooms,
      studentAttendance,
      teacherAttendance,
      allFees,
      successfulPayments,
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

      this.prisma.fee.findMany({
        where: { schoolId },
        select: {
          amount: true,
          paidAmount: true,
          dueDate: true,
        },
      }),

      this.prisma.feePayment.aggregate({
        where: {
          schoolId,
          status: 'SUCCESS',
        },
        _sum: {
          amount: true,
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
            gte: new Date(
              Date.now() - 24 * 60 * 60 * 1000,
            ),
          },
        },
      }),
    ]);

    const getStatusCount = (
      rows: {
        status: string;
        _count: { _all: number };
      }[],
      status: string,
    ) =>
      rows.find(
        (row) => row.status === status,
      )?._count._all ?? 0;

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

    let pendingAmount = 0;

    for (const fee of allFees) {
      pendingAmount += this.getFeeBalance(fee);
    }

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
        total: studentAttendance.reduce(
          (sum, item) => sum + item._count._all,
          0,
        ),
      },

      teacherAttendance: {
        present: teacherPresent,
        absent: teacherAbsent,
        total: teacherAttendance.reduce(
          (sum, item) => sum + item._count._all,
          0,
        ),
      },

      fees: {
        pendingAmount: Math.max(0, pendingAmount),
        pendingCount: allFees.filter(
          (fee) => this.getFeeBalance(fee) > 0,
        ).length,
        collectedAmount: Number(
          successfulPayments._sum.amount ?? 0,
        ),
        paidFeeCount: allFees.filter(
          (fee) => this.getFeeBalance(fee) === 0,
        ).length,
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

  // =========================================================
  // STUDENT EXAMS
  // =========================================================

  async getStudentExams(user: JwtUser) {
    if (
      !['STUDENT', 'COLLEGE_STUDENT'].includes(user.role)
    ) {
      throw new ForbiddenException('Student access only');
    }

    const { schoolId, profile } =
      await this.getStudentProfile(user);

    if (!profile.classRoomId) {
      return [];
    }

    const exams = await this.prisma.exam.findMany({
      where: {
        schoolId,
        classRoomId: profile.classRoomId,
      },
      select: {
        id: true,
        name: true,
        category: true,
        academicYear: true,
        startDate: true,
        endDate: true,
        published: true,
        examSubjects: {
          select: {
            id: true,
            subjectName: true,
            maxMarks: true,
            passMarks: true,
          },
          orderBy: {
            subjectName: 'asc',
          },
        },
      },
      orderBy: {
        startDate: 'asc',
      },
    });

    return exams.map((exam) => ({
      id: exam.id,
      name: exam.name,
      category: exam.category,
      academicYear: exam.academicYear,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      published: exam.published,
      resultAvailable: exam.published,
      subjects: exam.examSubjects.map((subject) => ({
        id: subject.id,
        subjectName: subject.subjectName,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
      })),
    }));
  }

  async getStudentExamDetail(
    user: JwtUser,
    examId: string,
  ) {
    if (
      !['STUDENT', 'COLLEGE_STUDENT'].includes(user.role)
    ) {
      throw new ForbiddenException('Student access only');
    }

    const { schoolId, profile } =
      await this.getStudentProfile(user);

    if (!profile.classRoomId) {
      throw new NotFoundException(
        'You are not assigned to a classroom',
      );
    }

    const exam = await this.prisma.exam.findFirst({
      where: {
        id: examId,
        schoolId,
        classRoomId: profile.classRoomId,
      },
      include: {
        examSubjects: {
          orderBy: {
            subjectName: 'asc',
          },
        },
        marks: {
          where: {
            studentId: profile.id,
          },
        },
      },
    });

    if (!exam) {
      throw new NotFoundException('Exam not found');
    }

    const subjects = exam.examSubjects.map((subject) => {
      const response: Record<string, any> = {
        id: subject.id,
        subjectName: subject.subjectName,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
      };

      if (exam.published) {
        const mark = exam.marks.find(
          (item) =>
            item.subject === subject.subjectName,
        );

        response['marksObtained'] = mark
          ? Number(mark.marksObtained)
          : null;

        response['grade'] = mark?.grade ?? null;
        response['remarks'] = mark?.remarks ?? null;
        response['resultAvailable'] = !!mark;
      }

      return response;
    });

    return {
      id: exam.id,
      name: exam.name,
      category: exam.category,
      academicYear: exam.academicYear,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      published: exam.published,
      resultAvailable: exam.published,
      subjects,
    };
  }

  // =========================================================
  // PARENT EXAMS
  // =========================================================

  async getParentExams(
    user: JwtUser,
    selectedStudentId?: string,
  ) {
    if (user.role !== 'PARENT') {
      throw new ForbiddenException('Parent access only');
    }

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const { schoolId } = this.schoolScope.scope(user);

    const profile = await this.prisma.studentProfile.findFirst({
      where: {
        userId: studentId,
        schoolId,
      },
    });

    if (!profile) {
      throw new NotFoundException(
        'Student profile not found',
      );
    }

    if (!profile.classRoomId) {
      return [];
    }

    const exams = await this.prisma.exam.findMany({
      where: {
        schoolId,
        classRoomId: profile.classRoomId,
      },
      select: {
        id: true,
        name: true,
        category: true,
        academicYear: true,
        startDate: true,
        endDate: true,
        published: true,
        examSubjects: {
          select: {
            id: true,
            subjectName: true,
            maxMarks: true,
            passMarks: true,
          },
          orderBy: {
            subjectName: 'asc',
          },
        },
      },
      orderBy: {
        startDate: 'asc',
      },
    });

    return exams.map((exam) => ({
      id: exam.id,
      name: exam.name,
      category: exam.category,
      academicYear: exam.academicYear,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      published: exam.published,
      resultAvailable: exam.published,
      subjects: exam.examSubjects.map((subject) => ({
        id: subject.id,
        subjectName: subject.subjectName,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
      })),
    }));
  }

  async getParentExamDetail(
    user: JwtUser,
    examId: string,
    selectedStudentId?: string,
  ) {
    if (user.role !== 'PARENT') {
      throw new ForbiddenException('Parent access only');
    }

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const { schoolId } = this.schoolScope.scope(user);

    const profile = await this.prisma.studentProfile.findFirst({
      where: {
        userId: studentId,
        schoolId,
      },
    });

    if (!profile) {
      throw new NotFoundException(
        'Student profile not found',
      );
    }

    if (!profile.classRoomId) {
      throw new NotFoundException(
        'Student is not assigned to a classroom',
      );
    }

    const exam = await this.prisma.exam.findFirst({
      where: {
        id: examId,
        schoolId,
        classRoomId: profile.classRoomId,
      },
      include: {
        examSubjects: {
          orderBy: {
            subjectName: 'asc',
          },
        },
        marks: {
          where: {
            studentId: profile.id,
          },
        },
      },
    });

    if (!exam) {
      throw new NotFoundException('Exam not found');
    }

    const subjects = exam.examSubjects.map((subject) => {
      const response: Record<string, any> = {
        id: subject.id,
        subjectName: subject.subjectName,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
      };

      if (exam.published) {
        const mark = exam.marks.find(
          (item) =>
            item.subject === subject.subjectName,
        );

        response['marksObtained'] = mark
          ? Number(mark.marksObtained)
          : null;

        response['grade'] = mark?.grade ?? null;
        response['remarks'] = mark?.remarks ?? null;
        response['resultAvailable'] = !!mark;
      }

      return response;
    });

    return {
      id: exam.id,
      name: exam.name,
      category: exam.category,
      academicYear: exam.academicYear,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      published: exam.published,
      resultAvailable: exam.published,
      subjects,
    };
  }

  // =========================================================
  // STUDENT DASHBOARD
  // =========================================================

  async getStudentDashboard(user: JwtUser) {
    if (
      !['STUDENT', 'COLLEGE_STUDENT'].includes(user.role)
    ) {
      throw new ForbiddenException('Student access only');
    }

    const { schoolId, profile } =
      await this.getStudentProfile(user);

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
        },
        select: {
          amount: true,
          paidAmount: true,
          dueDate: true,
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
        ? Math.round(
            (presentDays / totalDays) * 100,
          )
        : 0;

    const pendingFeeAmount = fees.reduce(
      (total, fee) =>
        total + this.getFeeBalance(fee),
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
        pendingCount: fees.filter(
          (fee) => this.getFeeBalance(fee) > 0,
        ).length,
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

  // =========================================================
  // STUDENT TIMETABLE
  // =========================================================

  async getStudentTimetable(user: JwtUser, requestedDayOfWeek?: number) {
    if (
      !['STUDENT', 'COLLEGE_STUDENT'].includes(user.role)
    ) {
      throw new ForbiddenException('Student access only');
    }

    const { schoolId, profile } =
      await this.getStudentProfile(user);

    if (!profile.classRoomId) {
      return {
        classRoom: null,
        dayOfWeek: requestedDayOfWeek ?? null,
        items: [],
      };
    }

    const date = new Date();
    const jsDay = date.getDay();
    const dayOfWeek = requestedDayOfWeek ?? (jsDay === 0 ? 7 : jsDay);

    const publishedPlan = await this.prisma.timetablePlan.findFirst({
        where: {
          schoolId,
          classRoomId: profile.classRoomId,
          academicYear: profile.classRoom?.academicYear,
          status: 'PUBLISHED',
        },
      orderBy: { version: 'desc' },
    });
    const periods = ((publishedPlan?.allocations as any[]) ?? [])
      .filter((period) => Number(period.dayOfWeek) === dayOfWeek)
      .map((period) => ({
        id: period.id ?? `${publishedPlan!.id}:${period.dayOfWeek}:${period.period}`,
        period: Number(period.period),
        subject: String(period.subject ?? ''),
        startTime: String(period.startTime ?? ''),
        endTime: String(period.endTime ?? ''),
        teacherId: period.teacherId ? String(period.teacherId) : null,
      }))
      .sort((a, b) => a.period - b.period);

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
      teachers.map((teacher) => [
        teacher.id,
        teacher.name,
      ]),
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
          ? teacherNames.get(period.teacherId) ??
            'Not assigned'
          : 'Not assigned',
      })),
    };
  }

  async getStudentWeeklyTimetable(user: JwtUser) {
    if (user.role !== 'STUDENT') {
      throw new ForbiddenException('Student access only');
    }
    const { schoolId, profile } = await this.getStudentProfile(user);
    if (!profile.classRoomId) {
      return { classRoom: null, workingDays: [], configuration: {}, items: [] };
    }

    const plan = await this.prisma.timetablePlan.findFirst({
        where: {
          schoolId,
          classRoomId: profile.classRoomId,
          academicYear: profile.classRoom?.academicYear,
          status: 'PUBLISHED',
        },
      orderBy: { version: 'desc' },
    });
    const allocations = ((plan?.allocations as any[]) ?? []).map((item) => ({
      id: item.id ?? `${plan!.id}:${item.dayOfWeek}:${item.period}`,
      dayOfWeek: Number(item.dayOfWeek),
      period: Number(item.period),
      subject: String(item.subject ?? ''),
      startTime: String(item.startTime ?? ''),
      endTime: String(item.endTime ?? ''),
      teacherId: item.teacherId ? String(item.teacherId) : null,
      room: item.room ? String(item.room) : null,
    })).sort((a, b) => a.dayOfWeek - b.dayOfWeek || a.period - b.period);
    const teacherIds = [...new Set(allocations.map((item) => item.teacherId).filter((id): id is string => Boolean(id)))];
    const teachers = teacherIds.length
      ? await this.prisma.user.findMany({ where: { schoolId, id: { in: teacherIds } }, select: { id: true, name: true } })
      : [];
    const teacherNames = new Map(teachers.map((teacher) => [teacher.id, teacher.name]));

    return {
      classRoom: profile.classRoom,
      workingDays: plan?.workingDays ?? [],
      configuration: plan?.configuration ?? {},
      items: allocations.map((item) => ({
        ...item,
        teacherName: item.teacherId ? teacherNames.get(item.teacherId) ?? 'Not assigned' : 'Not assigned',
      })),
    };
  }

  // =========================================================
  // STUDENT / PARENT FEE DASHBOARD
  // =========================================================

  async getFees(
    user: JwtUser,
    selectedStudentId?: string,
  ) {
    if (
      ![
        'STUDENT',
        'COLLEGE_STUDENT',
        'PARENT',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Student or parent fee access only',
      );
    }

    const { schoolId } = this.schoolScope.scope(user);

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const [student, fees, school] = await Promise.all([
      this.prisma.user.findFirst({
        where: {
          id: studentId,
          schoolId,
          role: {
            in: ['STUDENT', 'COLLEGE_STUDENT'],
          },
        },
        select: {
          id: true,
          name: true,
          studentProfile: {
            select: {
              admissionNo: true,
              rollNo: true,
              classRoom: {
                select: {
                  id: true,
                  name: true,
                  section: true,
            academicYear: true,
                },
              },
            },
          },
        },
      }),

      this.prisma.fee.findMany({
        where: {
          schoolId,
          studentId,
        },
        include: {
          installments: {
            orderBy: { dueDate: 'asc' },
          },
          payments: {
            where: {
              status: 'SUCCESS',
            },
            orderBy: {
              createdAt: 'desc',
            },
          },
        },
        orderBy: {
          dueDate: 'asc',
        },
      }),

      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: {
          name: true,
          academicYear: true,
          logoUrl: true,
        },
      }),
    ]);

    if (!student) {
      throw new NotFoundException('Student not found');
    }

    let totalFees = 0;
    let totalPaid = 0;
    let totalPending = 0;
    let totalOverdue = 0;

    let paidCount = 0;
    let partialCount = 0;
    let pendingCount = 0;
    let overdueCount = 0;

    const now = new Date();

    const feeItems = fees.map((fee) => {
      const amount = Number(fee.amount);
      const paidAmount = Number(fee.paidAmount ?? 0);

      const remainingAmount = this.getFeeBalance(fee);

      const status = this.getFeeStatus(fee);

      const isOverdue =
        remainingAmount > 0 &&
        fee.dueDate.getTime() < now.getTime();

      totalFees += amount;
      totalPaid += paidAmount;

      if (status === 'PAID') {
        paidCount++;
      } else if (status === 'PARTIAL') {
        partialCount++;
      } else if (status === 'OVERDUE') {
        overdueCount++;
      } else {
        pendingCount++;
      }

      if (isOverdue) {
        totalOverdue += remainingAmount;
      } else if (remainingAmount > 0) {
        totalPending += remainingAmount;
      }

      return {
        id: fee.id,
        title: fee.title,
        amount,
        paidAmount,
        remainingAmount,
        status,
        isOverdue,
        dueDate: fee.dueDate.toISOString(),
        paidAt: fee.paidAt?.toISOString() ?? null,

        installments: fee.installments.map((item) => ({
          id: item.id,
          amount: item.amount,
          paidAmount: item.paidAmount,
          remainingAmount: Math.max(
            0,
            item.amount - item.paidAmount,
          ),
          dueDate: item.dueDate.toISOString(),
          status: item.status,
          paidAt: item.paidAt?.toISOString() ?? null,
          remarks: item.remarks,
        })),

        payments: fee.payments.map((payment) => ({
          id: payment.id,
          amount: payment.amount,
          status: payment.status,
          paymentMode: payment.method,
          receiptNumber: payment.reference,
          paidAt: payment.paidAt?.toISOString() ?? null,
        })),
      };
    });

    return {
      student: {
        id: student.id,
        name: student.name,
        admissionNo:
          student.studentProfile?.admissionNo ?? null,
        rollNo:
          student.studentProfile?.rollNo ?? null,
        classRoom:
          student.studentProfile?.classRoom ?? null,
      },

      institution: {
        name: school?.name ?? '',
        academicYear: school?.academicYear ?? '',
        logoUrl: school?.logoUrl ?? null,
      },

      summary: {
        totalFees,
        totalPaid,
        totalPending,
        totalOverdue,
        totalOutstanding:
          totalPending + totalOverdue,
        paidCount,
        partialCount,
        pendingCount,
        overdueCount,
        totalCount: fees.length,
      },

      fees: feeItems,
    };
  }

  // =========================================================
  // FEE DETAIL
  // =========================================================

  async getFeeDetail(
    user: JwtUser,
    feeId: string,
    selectedStudentId?: string,
  ) {
    if (
      ![
        'STUDENT',
        'COLLEGE_STUDENT',
        'PARENT',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Student or parent access only',
      );
    }

    const { schoolId } = this.schoolScope.scope(user);

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const fee = await this.prisma.fee.findFirst({
      where: {
        id: feeId,
        schoolId,
        studentId,
      },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            email: true,
          },
        },
        installments: {
          orderBy: { dueDate: 'asc' },
        },
        payments: {
          where: {
            status: 'SUCCESS',
          },
          orderBy: {
            createdAt: 'desc',
          },
        },
      },
    });

    if (!fee) {
      throw new NotFoundException('Fee not found');
    }

    return {
      id: fee.id,
      title: fee.title,
      amount: fee.amount,
      paidAmount: fee.paidAmount,
      remainingAmount: this.getFeeBalance(fee),
      status: this.getFeeStatus(fee),
      dueDate: fee.dueDate.toISOString(),
      paidAt: fee.paidAt?.toISOString() ?? null,

      student: fee.student,

      installments: fee.installments.map((item) => ({
        id: item.id,
        amount: item.amount,
        paidAmount: item.paidAmount,
        remainingAmount: Math.max(
          0,
          item.amount - item.paidAmount,
        ),
        dueDate: item.dueDate.toISOString(),
        status: item.status,
        paidAt: item.paidAt?.toISOString() ?? null,
        remarks: item.remarks,
      })),

      payments: fee.payments.map((payment) => ({
        id: payment.id,
        amount: payment.amount,
        status: payment.status,
        paymentMode: payment.method,
        receiptNumber: payment.reference,
        remarks: payment.remarks,
        paidAt: payment.paidAt?.toISOString() ?? null,
        createdAt: payment.createdAt.toISOString(),
      })),
    };
  }

  // =========================================================
  // FEE RECEIPT
  // =========================================================

  async getFeeReceipt(
    user: JwtUser,
    feeId: string,
    paymentId: string,
    selectedStudentId?: string,
  ) {
    if (
      ![
        'STUDENT',
        'COLLEGE_STUDENT',
        'PARENT',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Student or parent access only',
      );
    }

    const { schoolId } = this.schoolScope.scope(user);

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const payment =
      await this.prisma.feePayment.findFirst({
        where: {
          id: paymentId,
          feeId,
          schoolId,
          studentId,
          status: 'SUCCESS',
        },
        include: {
          fee: {
            select: {
              id: true,
              title: true,
              amount: true,
              paidAmount: true,
              dueDate: true,
            },
          },
        },
      });

    if (!payment) {
      throw new NotFoundException(
        'Successful payment receipt not found',
      );
    }

    const [student, school] = await Promise.all([
      this.prisma.user.findFirst({
        where: {
          id: studentId,
          schoolId,
        },
        select: {
          id: true,
          name: true,
          email: true,
          studentProfile: {
            select: {
              admissionNo: true,
              rollNo: true,
            },
          },
        },
      }),

      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: {
          name: true,
          addressLine1: true,
          city: true,
          state: true,
          phone: true,
          email: true,
          logoUrl: true,
        },
      }),
    ]);

    return {
      receiptNumber: payment.reference,
      paymentId: payment.id,
      paymentStatus: payment.status,
      paymentMode: payment.method,
      amountPaid: payment.amount,
      paidAt: payment.paidAt?.toISOString() ?? null,

      fee: {
        id: payment.fee.id,
        title: payment.fee.title,
        totalAmount: payment.fee.amount,
        totalPaid: payment.fee.paidAmount,
        remainingAmount: this.getFeeBalance(
          payment.fee,
        ),
        dueDate: payment.fee.dueDate.toISOString(),
      },

      student: {
        id: student?.id ?? studentId,
        name: student?.name ?? '',
        email: student?.email ?? '',
        admissionNo:
          student?.studentProfile?.admissionNo ?? null,
        rollNo:
          student?.studentProfile?.rollNo ?? null,
      },

      institution: {
        name: school?.name ?? '',
        address: [
          school?.addressLine1,
          school?.city,
          school?.state,
        ].filter(Boolean).join(', '),
        phone: school?.phone ?? '',
        email: school?.email ?? '',
        logoUrl: school?.logoUrl ?? null,
      },
    };
  }

  // =========================================================
  // TEACHER FEE MONITORING - READ ONLY
  // =========================================================

  async getTeacherFees(
    user: JwtUser,
    classRoomId?: string,
  ) {
    if (
      ![
        'TEACHER',
        'COLLEGE_FACULTY',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Teacher access only',
      );
    }

    const { schoolId } = this.schoolScope.scope(user);

    const profile =
      await this.prisma.teacherProfile.findUnique({
        where: { userId: user.id },
        select: {
          classRoomIds: true,
        },
      });

    const assignedIds = profile?.classRoomIds ?? [];

    const classes = await this.prisma.classRoom.findMany({
      where: {
        schoolId,
        OR: [
          { id: { in: assignedIds } },
          { classTeacherId: user.id },
        ],
      },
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

    if (
      classRoomId &&
      !classes.some((c) => c.id === classRoomId)
    ) {
      throw new ForbiddenException(
        'You are not assigned to this class.',
      );
    }

    const selectedClasses = classRoomId
      ? classes.filter((c) => c.id === classRoomId)
      : classes;

    const selectedClassIds = selectedClasses.map(
      (c) => c.id,
    );

    const students = selectedClassIds.length
      ? await this.prisma.studentProfile.findMany({
          where: {
            schoolId,
            classRoomId: {
              in: selectedClassIds,
            },
            status: 'ACTIVE',
          },
          select: {
            userId: true,
            admissionNo: true,
            rollNo: true,
            classRoomId: true,
            user: {
              select: {
                name: true,
                email: true,
              },
            },
          },
        })
      : [];

    const studentIds = students.map(
      (student) => student.userId,
    );

    const fees = studentIds.length
      ? await this.prisma.fee.findMany({
          where: {
            schoolId,
            studentId: {
              in: studentIds,
            },
          },
          orderBy: {
            dueDate: 'asc',
          },
        })
      : [];

    const rows = students.map((student) => {
      const studentFees = fees.filter(
        (fee) => fee.studentId === student.userId,
      );

      const expected = studentFees.reduce(
        (sum, fee) => sum + Number(fee.amount),
        0,
      );

      const paid = studentFees.reduce(
        (sum, fee) =>
          sum + Number(fee.paidAmount ?? 0),
        0,
      );

      const outstanding = Math.max(
        0,
        expected - paid,
      );

      const overdue = studentFees.reduce(
        (sum, fee) => {
          return fee.dueDate < new Date()
            ? sum + this.getFeeBalance(fee)
            : sum;
        },
        0,
      );

      return {
        studentUserId: student.userId,
        name: student.user.name,
        email: student.user.email,
        admissionNo: student.admissionNo,
        rollNo: student.rollNo,
        classRoomId: student.classRoomId,
        feesCount: studentFees.length,
        expected,
        paid,
        outstanding,
        overdue,
        status:
          outstanding === 0
            ? 'PAID'
            : overdue > 0
              ? 'OVERDUE'
              : paid > 0
                ? 'PARTIAL'
                : 'PENDING',
      };
    });

    return {
      classes: selectedClasses,

      summary: {
        totalStudents: rows.length,

        studentsWithFees: rows.filter(
          (row) => row.feesCount > 0,
        ).length,

        totalExpected: rows.reduce(
          (sum, row) => sum + row.expected,
          0,
        ),

        totalPaid: rows.reduce(
          (sum, row) => sum + row.paid,
          0,
        ),

        totalOutstanding: rows.reduce(
          (sum, row) => sum + row.outstanding,
          0,
        ),

        totalOverdue: rows.reduce(
          (sum, row) => sum + row.overdue,
          0,
        ),
      },

      students: rows,
    };
  }

  // =========================================================
  // ONLINE PAYMENT
  // Disabled until bank gateway integration is completed.
  // =========================================================

  async payFee(
    user: JwtUser,
    feeId: string,
  ) {
    throw new ServiceUnavailableException(
      'Online payment gateway is not configured for this institution. No payment was initiated or recorded. Please contact the institution or configure its approved payment gateway.',
    );
  }

  // =========================================================
  // ATTENDANCE
  // =========================================================

  async getAttendance(user: JwtUser, selectedStudentId?: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const studentId = await this.getParentStudentId(user, selectedStudentId);

    const records =
      await this.prisma.attendance.findMany({
        where: {
          schoolId,
          studentId,
        },
        orderBy: {
          date: 'desc',
        },
        take: 120,
      });

    const total = records.length;

    const present = records.filter(
      (record) => record.status === 'PRESENT',
    ).length;

    const percent =
      total > 0
        ? Math.round((present / total) * 100)
        : 0;

    return {
      records: records.map((record) => ({
        id: record.id,
        date: record.date.toISOString(),
        session: record.session,
        status: record.status,
        gate: record.gate,
        checkIn:
          record.checkIn?.toISOString() ?? null,
        checkOut:
          record.checkOut?.toISOString() ?? null,
      })),
      total,
      present,
      percent,
    };
  }

  // =========================================================
  // PERSONAL SUMMARY
  // =========================================================

  async summary(user: JwtUser, selectedStudentId?: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const studentId = await this.getParentStudentId(user, selectedStudentId);

    const student = await this.prisma.user.findFirst({
      where: {
        id: studentId,
        schoolId,
      },
      select: {
        id: true,
        name: true,
        avatarUrl: true,
        role: true,
      },
    });

    // ---------------------------------------------------------
    // FEE SUMMARY - USE ACTUAL BALANCES
    // ---------------------------------------------------------

    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        studentId,
      },
      select: {
        amount: true,
        paidAmount: true,
        dueDate: true,
      },
    });

    let totalPending = 0;
    let totalOverdue = 0;
    let totalPaid = 0;

    for (const fee of fees) {
      const paidAmount = Number(
        fee.paidAmount ?? 0,
      );

      const remaining = this.getFeeBalance(fee);

      totalPaid += paidAmount;

      if (remaining > 0) {
        if (fee.dueDate < new Date()) {
          totalOverdue += remaining;
        } else {
          totalPending += remaining;
        }
      }
    }

    // ---------------------------------------------------------
    // ATTENDANCE SUMMARY
    // ---------------------------------------------------------

    const thirtyDaysAgo = new Date(
      Date.now() - 30 * 86400000,
    );

    const attendance =
      await this.prisma.attendance.findMany({
        where: {
          schoolId,
          studentId,
          date: {
            gte: thirtyDaysAgo,
          },
        },
        orderBy: {
          date: 'desc',
        },
      });

    const totalDays = attendance.length;

    const presentDays = attendance.filter(
      (item) => item.status === 'PRESENT',
    ).length;

    const attendancePercent =
      totalDays > 0
        ? Math.round(
            (presentDays / totalDays) * 100,
          )
        : 0;

    // ---------------------------------------------------------
    // TODAY'S ATTENDANCE
    // ---------------------------------------------------------

    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const todayAttendance = attendance.find(
      (item) => {
        const date = new Date(item.date);
        date.setHours(0, 0, 0, 0);

        return (
          date.getTime() === today.getTime()
        );
      },
    );

    // ---------------------------------------------------------
    // HOMEWORK
    // ---------------------------------------------------------

    const homework =
      await this.prisma.homework.findMany({
        where: {
          schoolId,
          studentId,
          submitted: false,
        },
        orderBy: {
          dueDate: 'asc',
        },
        take: 5,
      });

    // ---------------------------------------------------------
    // EVENTS
    // ---------------------------------------------------------

    const events =
      await this.prisma.event.findMany({
        where: {
          schoolId,
          startAt: {
            gte: new Date(),
          },
        },
        orderBy: {
          startAt: 'asc',
        },
        take: 3,
        include: {
          rsvps: {
            where: {
              userId: user.id,
            },
            select: {
              id: true,
            },
          },
        },
      });

    // ---------------------------------------------------------
    // MESSAGES AND POSTS
    // ---------------------------------------------------------

    const [
      unreadMessages,
      recentPosts,
    ] = await Promise.all([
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
            gte: new Date(
              Date.now() - 86400000,
            ),
          },
        },
      }),
    ]);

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
        totalOutstanding:
          totalPending + totalOverdue,
        pendingCount: fees.filter(
          (fee) => this.getFeeBalance(fee) > 0,
        ).length,
      },

      attendance: {
        percent: attendancePercent,
        totalDays,
        presentDays,
        todayStatus:
          todayAttendance?.status ?? 'NO_DATA',
        todayCheckIn:
          todayAttendance?.checkIn?.toISOString() ??
          null,
      },

      homework: {
        pendingCount: homework.length,
        items: homework.map((item) => ({
          id: item.id,
          subject: item.subject,
          title: item.title,
          dueDate: item.dueDate.toISOString(),
        })),
      },

      events: {
        upcomingCount: events.length,
        items: events.map((event) => ({
          id: event.id,
          title: event.title,
          category: event.category,
          startAt: event.startAt.toISOString(),
          location: event.location,
          rsvp: event.rsvps.length > 0,
        })),
      },

      unreadMessages,
      recentPosts,
    };
  }

  // =========================================================
  // STUDENT HOMEWORK
  // =========================================================

  async getHomework(user: JwtUser) {
    if (
      ![
        'STUDENT',
        'COLLEGE_STUDENT',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Student access only',
      );
    }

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

        attachmentUrl: assignment.attachmentUrl,
        attachmentName: assignment.attachmentName,

        teacherName: assignment.teacher.name,
        className: assignment.classRoom.name,
        section: assignment.classRoom.section,

        submitted: !!submission,
        submissionId: submission?.id ?? null,
        submissionStatus:
          submission?.status ?? 'PENDING',
        answer: submission?.answer ?? null,
        submittedAt:
          submission?.submittedAt?.toISOString() ??
          null,
        marks: submission?.marks ?? null,
        feedback: submission?.feedback ?? null,
        attachments: submission?.attachments ?? [],
      };
    });
  }

  // =========================================================
  // PARENT CHILDREN
  // =========================================================

  async getParentChildren(user: JwtUser) {
    if (user.role !== 'PARENT') {
      throw new ForbiddenException('Parent access only');
    }

    const { schoolId } = this.schoolScope.scope(user);
    const studentIds = await this.getParentStudentIds(user);
    const children = await this.prisma.user.findMany({
      where: {
        id: { in: studentIds },
        schoolId,
        role: { in: ['STUDENT', 'COLLEGE_STUDENT'] },
      },
      select: {
        id: true,
        name: true,
        email: true,
        avatarUrl: true,
        studentProfile: {
          select: {
            admissionNo: true,
            rollNo: true,
            classRoom: { select: { id: true, name: true, section: true } },
          },
        },
      },
      orderBy: { id: 'asc' },
    });

    return children.map((child) => ({
      id: child.id,
      name: child.name,
      email: child.email,
      avatarUrl: child.avatarUrl,
      admissionNo: child.studentProfile?.admissionNo ?? null,
      rollNo: child.studentProfile?.rollNo ?? null,
      classRoom: child.studentProfile?.classRoom ?? null,
    }));
  }

  // =========================================================
  // PARENT HOMEWORK
  // =========================================================

  async getParentHomework(
    user: JwtUser,
    selectedStudentId?: string,
  ) {
    if (user.role !== 'PARENT') {
      throw new ForbiddenException(
        'Parent access only',
      );
    }

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const { schoolId } = this.schoolScope.scope(user);

    const profile =
      await this.prisma.studentProfile.findFirst({
        where: {
          userId: studentId,
          schoolId,
        },
        select: {
          classRoomId: true,
        },
      });

    if (!profile?.classRoomId) {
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
              studentId,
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
        attachmentUrl: assignment.attachmentUrl,
        attachmentName: assignment.attachmentName,
        teacherName: assignment.teacher.name,
        className: assignment.classRoom.name,
        section: assignment.classRoom.section,
        submitted: !!submission,
        submissionId: submission?.id ?? null,
        submissionStatus:
          submission?.status ?? 'PENDING',
        answer: submission?.answer ?? null,
        submittedAt:
          submission?.submittedAt?.toISOString() ??
          null,
        marks: submission?.marks ?? null,
        feedback: submission?.feedback ?? null,
        attachments: submission?.attachments ?? [],
      };
    });
  }

  // =========================================================
  // PARENT REPORT CARD
  // =========================================================

  async getParentReportCard(
    user: JwtUser,
    selectedStudentId?: string,
  ) {
    if (user.role !== 'PARENT') {
      throw new ForbiddenException(
        'Parent access only',
      );
    }

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const { schoolId } = this.schoolScope.scope(user);

    const [
      profile,
      student,
      school,
    ] = await Promise.all([
      this.prisma.studentProfile.findFirst({
        where: {
          userId: studentId,
          schoolId,
        },
        include: {
          classRoom: {
            select: {
              name: true,
              section: true,
            },
          },
        },
      }),

      this.prisma.user.findFirst({
        where: {
          id: studentId,
          schoolId,
        },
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
    ]);

    if (!profile) {
      throw new NotFoundException(
        'Student profile not found',
      );
    }

    if (!profile.classRoomId) {
      throw new NotFoundException(
        'Student is not assigned to a classroom',
      );
    }

    if (!school) {
      throw new NotFoundException(
        'Institution not found',
      );
    }

    const [exams, attendance] = await Promise.all([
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
          studentId,
        },
        select: {
          status: true,
        },
      }),
    ]);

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

    const attendancePresent = attendance.filter(
      (item) =>
        [
          'PRESENT',
          'LATE',
          'HALF_DAY',
        ].includes(item.status),
    ).length;

    const attendancePercentage =
      attendanceTotal > 0
        ? Number(
            (
              (attendancePresent / attendanceTotal) *
              100
            ).toFixed(2),
          )
        : 0;

    const reportCards = exams.map((exam) => {
      const subjects = exam.marks.map((mark) => {
        const marksObtained = Number(
          mark.marksObtained,
        );

        const maxMarks = Number(mark.maxMarks);

        const percentage =
          maxMarks > 0
            ? Number(
                (
                  (marksObtained / maxMarks) *
                  100
                ).toFixed(2),
              )
            : 0;

        const subjectPassMarks =
          exam.maxMarks > 0
            ? (exam.passMarks / exam.maxMarks) *
              maxMarks
            : 0;

        const passed =
          marksObtained >= subjectPassMarks;

        return {
          id: mark.id,
          subject: mark.subject,
          marksObtained,
          maxMarks,
          percentage,
          grade:
            mark.grade || getGrade(percentage),
          remarks: mark.remarks ?? null,
          passed,
        };
      });

      const totalMarks = subjects.reduce(
        (sum, item) =>
          sum + item.marksObtained,
        0,
      );

      const totalMaxMarks = subjects.reduce(
        (sum, item) =>
          sum + item.maxMarks,
        0,
      );

      const percentage =
        totalMaxMarks > 0
          ? Number(
              (
                (totalMarks / totalMaxMarks) *
                100
              ).toFixed(2),
            )
          : 0;

      const passed =
        subjects.length > 0 &&
        subjects.every((item) => item.passed);

      return {
        id: exam.id,
        examName: exam.name,
        category: exam.category,
        academicYear: exam.academicYear,
        startDate: exam.startDate.toISOString(),
        endDate: exam.endDate.toISOString(),
        subjects,
        summary: {
          totalMarks: Number(
            totalMarks.toFixed(2),
          ),
          totalMaxMarks,
          percentage,
          overallGrade: getGrade(percentage),
          result: passed ? 'PASS' : 'FAIL',
          subjectsPassed: subjects.filter(
            (item) => item.passed,
          ).length,
          subjectsFailed: subjects.filter(
            (item) => !item.passed,
          ).length,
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
        ].filter(Boolean).join(', '),
        academicYear: school.academicYear,
      },

      student: {
        id: profile.id,
        userId: student?.id ?? studentId,
        name: student?.name ?? '',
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

  // =========================================================
  // PARENT TIMETABLE
  // =========================================================

  async getParentTimetable(
    user: JwtUser,
    selectedStudentId?: string,
    requestedDay?: number,
  ) {
    if (user.role !== 'PARENT') {
      throw new ForbiddenException(
        'Parent access only',
      );
    }

    const studentId = await this.getParentStudentId(
      user,
      selectedStudentId,
    );

    const { schoolId } = this.schoolScope.scope(user);

    const profile =
      await this.prisma.studentProfile.findFirst({
        where: {
          userId: studentId,
          schoolId,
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
        },
      });

    if (!profile) {
      throw new NotFoundException(
        'Student profile not found',
      );
    }

    if (!profile.classRoomId) {
      return {
        classRoom: null,
        dayOfWeek: requestedDay ?? null,
        items: [],
      };
    }

    const date = new Date();
    const jsDay = date.getDay();
    const today = jsDay === 0 ? 7 : jsDay;

    const dayOfWeek = requestedDay ?? today;

    if (
      !Number.isInteger(dayOfWeek) ||
      dayOfWeek < 1 ||
      dayOfWeek > 7
    ) {
      throw new BadRequestException(
        'dayOfWeek must be between 1 and 7',
      );
    }

    const publishedPlan = await this.prisma.timetablePlan.findFirst({
      where: {
        schoolId,
        classRoomId: profile.classRoomId,
        academicYear: profile.classRoom?.academicYear,
        status: 'PUBLISHED',
      },
      orderBy: { version: 'desc' },
    });
    const periods = ((publishedPlan?.allocations as any[]) ?? [])
      .filter((period) => Number(period.dayOfWeek) === dayOfWeek)
      .map((period) => ({
        id: period.id ?? `${publishedPlan!.id}:${period.dayOfWeek}:${period.period}`,
        period: Number(period.period),
        subject: String(period.subject ?? ''),
        startTime: String(period.startTime ?? ''),
        endTime: String(period.endTime ?? ''),
        teacherId: period.teacherId ? String(period.teacherId) : null,
      }))
      .sort((a, b) => a.period - b.period);

    const teacherIds = [
      ...new Set(
        periods
          .map((period) => period.teacherId)
          .filter(
            (id): id is string => Boolean(id),
          ),
      ),
    ];

    const teachers = teacherIds.length
      ? await this.prisma.user.findMany({
          where: {
            id: {
              in: teacherIds,
            },
            schoolId,
          },
          select: {
            id: true,
            name: true,
          },
        })
      : [];

    const teacherNames = new Map(
      teachers.map((teacher) => [
        teacher.id,
        teacher.name,
      ]),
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
          ? teacherNames.get(period.teacherId) ??
            'Not assigned'
          : 'Not assigned',
      })),
    };
  }

  async getParentWeeklyTimetable(user: JwtUser, selectedStudentId?: string) {
    const days = await Promise.all(
      Array.from({ length: 7 }, (_, index) =>
        this.getParentTimetable(user, selectedStudentId, index + 1),
      ),
    );
    return {
      classRoom: days.find((day) => day.classRoom)?.classRoom ?? null,
      items: days.flatMap((day) =>
        day.items.map((item) => ({ ...item, dayOfWeek: day.dayOfWeek })),
      ),
    };
  }

  // =========================================================
  // STUDENT HOMEWORK SUBMISSION
  // =========================================================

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
    if (
      ![
        'STUDENT',
        'COLLEGE_STUDENT',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Student access only',
      );
    }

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
      });

    if (!assignment) {
      throw new NotFoundException(
        'Homework assignment not found for your classroom',
      );
    }

    const answer = body.answer?.trim() || null;

    const attachments = [
      ...(body.attachments ?? []),
    ];

    if (
      attachments.length === 0 &&
      body.attachmentUrl?.trim()
    ) {
      attachments.push({
        fileName:
          body.attachmentName?.trim() ||
          'Attachment',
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

    const submitted = await this.prisma.$transaction(async (tx) => {
      const submission =
        await tx.homeworkSubmission.upsert({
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
            attachmentUrl:
              attachments[0]?.fileUrl ?? null,
            attachmentName:
              attachments[0]?.fileName ?? null,
            status: 'SUBMITTED',
            submittedAt: new Date(),
          },

          update: {
            answer,
            attachmentUrl:
              attachments[0]?.fileUrl ?? null,
            attachmentName:
              attachments[0]?.fileName ?? null,
            status: 'SUBMITTED',
            submittedAt: new Date(),
          },
        });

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

    const recipientId = assignment.assignedTeacherId ?? assignment.teacherId;
    if (recipientId) {
      await this.notifications.createNotification({
        recipientId,
        actorId: user.id,
        type: 'HOMEWORK_SUBMISSION',
        title: 'Homework submitted',
        message: `${user.name} submitted "${assignment.title}".`,
        entityId: assignment.id,
        entityType: 'HOMEWORK',
      });
    }

    return submitted;
  }

  // =========================================================
  // STUDENT REPORT CARD
  // =========================================================

  async getStudentReportCard(user: JwtUser) {
    if (
      ![
        'STUDENT',
        'COLLEGE_STUDENT',
      ].includes(user.role)
    ) {
      throw new ForbiddenException(
        'Student access only',
      );
    }

    const { schoolId, profile } =
      await this.getStudentProfile(user);

    if (!profile.classRoomId) {
      throw new NotFoundException(
        'You are not assigned to a classroom',
      );
    }

    const [
      student,
      school,
      exams,
      attendance,
    ] = await Promise.all([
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
      throw new NotFoundException(
        'Institution not found',
      );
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

    const attendancePresent = attendance.filter(
      (item) =>
        [
          'PRESENT',
          'LATE',
          'HALF_DAY',
        ].includes(item.status),
    ).length;

    const attendancePercentage =
      attendanceTotal > 0
        ? Number(
            (
              (attendancePresent / attendanceTotal) *
              100
            ).toFixed(2),
          )
        : 0;

    const reportCards = exams.map((exam) => {
      const subjects = exam.marks.map((mark) => {
        const marksObtained = Number(
          mark.marksObtained,
        );

        const maxMarks = Number(mark.maxMarks);

        const percentage =
          maxMarks > 0
            ? Number(
                (
                  (marksObtained / maxMarks) *
                  100
                ).toFixed(2),
              )
            : 0;

        const subjectPassMarks =
          exam.maxMarks > 0
            ? (exam.passMarks / exam.maxMarks) *
              maxMarks
            : 0;

        const passed =
          marksObtained >= subjectPassMarks;

        return {
          id: mark.id,
          subject: mark.subject,
          marksObtained,
          maxMarks,
          percentage,
          grade:
            mark.grade || getGrade(percentage),
          remarks: mark.remarks ?? null,
          passed,
        };
      });

      const totalMarks = subjects.reduce(
        (sum, item) =>
          sum + item.marksObtained,
        0,
      );

      const totalMaxMarks = subjects.reduce(
        (sum, item) =>
          sum + item.maxMarks,
        0,
      );

      const percentage =
        totalMaxMarks > 0
          ? Number(
              (
                (totalMarks / totalMaxMarks) *
                100
              ).toFixed(2),
            )
          : 0;

      const passed =
        subjects.length > 0 &&
        subjects.every((item) => item.passed);

      return {
        id: exam.id,
        examName: exam.name,
        category: exam.category,
        academicYear: exam.academicYear,
        startDate: exam.startDate.toISOString(),
        endDate: exam.endDate.toISOString(),
        subjects,

        summary: {
          totalMarks: Number(
            totalMarks.toFixed(2),
          ),
          totalMaxMarks,
          percentage,
          overallGrade: getGrade(percentage),
          result: passed ? 'PASS' : 'FAIL',
          subjectsPassed: subjects.filter(
            (item) => item.passed,
          ).length,
          subjectsFailed: subjects.filter(
            (item) => !item.passed,
          ).length,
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
        ].filter(Boolean).join(', '),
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

  // =========================================================
  // VALIDATE HOMEWORK ASSIGNMENT
  // =========================================================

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
