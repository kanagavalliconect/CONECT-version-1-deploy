
import {
  Injectable,
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';

type DisciplineDecision = 'APPROVED' | 'REJECTED';

@Injectable()
export class DisciplineService {
  constructor(
    private readonly prisma: PrismaService,
  ) {}

  // ==========================================
  // TEACHER: CREATE DISCIPLINE REPORT
  // ==========================================

  async createReport(data: {
    teacherId: string;
    schoolId: string;
    studentId: string;
    photoUrl: string;
    photoPublicId?: string;
    reason: string;
    description?: string;
  }) {
    const teacher = await this.prisma.user.findFirst({
      where: {
        id: data.teacherId,
        schoolId: data.schoolId,
        role: {
          in: ['TEACHER', 'COLLEGE_FACULTY'],
        },
      },
      select: {
        id: true,
      },
    });

    if (!teacher) {
      throw new ForbiddenException(
        'Teacher does not belong to this institution',
      );
    }

    const student = await this.prisma.user.findFirst({
      where: {
        id: data.studentId,
        schoolId: data.schoolId,
        role: {
          in: ['STUDENT', 'COLLEGE_STUDENT'],
        },
        studentProfile: {
          isNot: null,
        },
      },
      select: {
        id: true,
      },
    });

    if (!student) {
      throw new BadRequestException(
        'Selected student does not belong to this institution',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const report = await tx.disciplineReport.create({
        data: {
          schoolId: data.schoolId,
          studentId: data.studentId,
          teacherId: data.teacherId,
          photoUrl: data.photoUrl,
          photoPublicId: data.photoPublicId,
          reason: data.reason,
          description: data.description,
          status: 'APPROVED',
          reviewedAt: new Date(),
        },
        include: {
          student: {
            select: {
              id: true,
              name: true,
              avatarUrl: true,
            },
          },
          teacher: {
            select: {
              id: true,
              name: true,
            },
          },
        },
      });

      const parentLinks = await tx.parentChild.findMany({
        where: { childId: data.studentId },
        select: { parentId: true },
      });
      const recipientIds = [
        data.studentId,
        ...parentLinks.map((link) => link.parentId),
      ];

      await tx.notification.createMany({
        data: [...new Set(recipientIds)].map((recipientId) => ({
          recipientId,
          actorId: data.teacherId,
          type: 'DISCIPLINE_REPORT',
          title: 'Discipline Report',
          message: `${report.teacher.name} submitted a discipline report for ${report.student.name}. Reason: ${data.reason}${data.description ? `. ${data.description}` : ''}`,
          entityId: report.id,
          entityType: 'DISCIPLINE',
        })),
      });

      return {
        message: 'Discipline report sent to the student and linked parent(s).',
        report,
      };
    });
  }

  // ==========================================
  // TEACHER: VIEW OWN REPORTS
  // ==========================================

  async getTeacherReports(
    teacherId: string,
    schoolId: string,
  ) {
    return this.prisma.disciplineReport.findMany({
      where: {
        teacherId,
        schoolId,
      },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
          },
        },
        reviewedBy: {
          select: {
            id: true,
            name: true,
          },
        },
        parentRespondedBy: {
          select: { id: true, name: true },
        },
      },
      orderBy: {
        createdAt: 'desc',
      },
    });
  }

  // ==========================================
  // ADMIN: VIEW ALL REPORTS
  // ==========================================

  async getAdminReports(schoolId: string) {
    return this.prisma.disciplineReport.findMany({
      where: {
        schoolId,
      },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
          },
        },
        teacher: {
          select: {
            id: true,
            name: true,
          },
        },
        reviewedBy: {
          select: {
            id: true,
            name: true,
          },
        },
        parentRespondedBy: {
          select: { id: true, name: true },
        },
      },
      orderBy: {
        createdAt: 'desc',
      },
    });
  }

  // ==========================================
  // ADMIN: VIEW PENDING REPORTS
  // ==========================================

  async getPendingReports(schoolId: string) {
    return this.prisma.disciplineReport.findMany({
      where: {
        schoolId,
        status: 'PENDING',
      },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            studentProfile: {
              select: {
                admissionNo: true,
                rollNo: true,
                classRoom: {
                  select: {
                    name: true,
                    section: true,
                  },
                },
              },
            },
          },
        },
        teacher: {
          select: {
            id: true,
            name: true,
          },
        },
      },
      orderBy: {
        createdAt: 'asc',
      },
    });
  }

  // ==========================================
  // ADMIN: APPROVE / REJECT REPORT
  // ==========================================

  async reviewReport(data: {
    reportId: string;
    adminId: string;
    schoolId: string;
    decision: DisciplineDecision;
    adminRemarks?: string;
  }) {
    return this.prisma.$transaction(async (tx) => {
      const report = await tx.disciplineReport.findFirst({
        where: {
          id: data.reportId,
          schoolId: data.schoolId,
        },
        include: {
          student: {
            select: {
              id: true,
              name: true,
            },
          },
        },
      });

      if (!report) {
        throw new NotFoundException(
          'Discipline report not found',
        );
      }

      if (report.status !== 'PENDING') {
        throw new BadRequestException(
          'This report has already been reviewed',
        );
      }

      const updated = await tx.disciplineReport.update({
        where: {
          id: report.id,
        },
        data: {
          status: data.decision,
          reviewedById: data.adminId,
          adminRemarks: data.adminRemarks,
          reviewedAt: new Date(),
        },
      });

      // Notify student and linked parents only after approval.
      if (data.decision === 'APPROVED') {
        const parentLinks = await tx.parentChild.findMany({
          where: {
            childId: report.studentId,
          },
          select: {
            parentId: true,
          },
        });

        const recipientIds = [
          report.studentId,
          ...parentLinks.map((link) => link.parentId),
        ];

        const uniqueRecipientIds = [
          ...new Set(recipientIds),
        ];

        await tx.notification.createMany({
          data: uniqueRecipientIds.map((recipientId) => ({
            recipientId,
            actorId: data.adminId,
            type: 'DISCIPLINE_APPROVED',
            title: 'Discipline Report',
            message:
              'A discipline report has been approved by your institution admin.',
            entityId: report.id,
            entityType: 'DISCIPLINE',
          })),
        });
      }

      return {
        message:
          data.decision === 'APPROVED'
            ? 'Report approved successfully. Student and parent have been notified.'
            : 'Discipline report rejected successfully.',
        report: updated,
      };
    });
  }

  // ==========================================
  // TEACHER: GET STUDENTS IN ASSIGNED CLASSES
  // ==========================================

  async getTeacherStudents(
    teacherId: string,
    schoolId: string,
  ) {
    const teacherProfile =
      await this.prisma.teacherProfile.findFirst({
        where: {
          userId: teacherId,
          schoolId,
          status: 'ACTIVE',
        },
        select: {
          classRoomIds: true,
        },
      });

    const timetableClasses = await this.prisma.timetable.findMany({
      where: {
        schoolId,
        teacherId,
      },
      select: {
        classRoomId: true,
      },
      distinct: ['classRoomId'],
    });

    const assignedClassIds = [
      ...new Set([
        ...(teacherProfile?.classRoomIds ?? []),
        ...timetableClasses.map((item) => item.classRoomId),
      ]),
    ];

    const assignedClasses = await this.prisma.classRoom.findMany({
      where: {
        schoolId,
        OR: [
          ...(assignedClassIds.length > 0
            ? [{ id: { in: assignedClassIds } }]
            : []),
          { classTeacherId: teacherId },
        ],
      },
      select: {
        id: true,
      },
    });
    const classRoomIds = assignedClasses.map((classRoom) => classRoom.id);

    if (classRoomIds.length === 0) {
      return [];
    }

    return this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        status: 'ACTIVE',
        classRoomId: {
          in: classRoomIds,
        },
        user: {
          role: {
            in: ['STUDENT', 'COLLEGE_STUDENT'],
          },
        },
      },
      select: {
        userId: true,
        admissionNo: true,
        rollNo: true,
        user: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
          },
        },
        classRoom: {
          select: {
            id: true,
            name: true,
            section: true,
          },
        },
      },
      orderBy: {
        user: {
          name: 'asc',
        },
      },
    });
  }

  // ==========================================
  // STUDENT / PARENT: VIEW SENT REPORTS
  // ==========================================

  async getMyReports(data: {
    userId: string;
    role: string;
    schoolId?: string;
  }) {
    if (!data.schoolId) {
      throw new ForbiddenException(
        'Institution information is missing',
      );
    }

    let studentIds: string[] = [];

    // STUDENT: Only their own reports.
    if (
      ['STUDENT', 'COLLEGE_STUDENT'].includes(data.role)
    ) {
      studentIds = [data.userId];
    }

    // PARENT: Only reports belonging to linked children.
    else if (data.role === 'PARENT') {
      const links = await this.prisma.parentChild.findMany({
        where: {
          parentId: data.userId,
          child: {
            schoolId: data.schoolId,
            role: {
              in: ['STUDENT', 'COLLEGE_STUDENT'],
            },
          },
        },
        select: {
          childId: true,
        },
      });

      studentIds = links.map((link) => link.childId);
    } else {
      throw new ForbiddenException(
        'You are not allowed to view these reports',
      );
    }

    if (studentIds.length === 0) {
      return [];
    }

    return this.prisma.disciplineReport.findMany({
      where: {
        schoolId: data.schoolId,
        studentId: {
          in: studentIds,
        },
        status: { in: ['APPROVED', 'PENDING'] },
      },
      include: {
        student: {
          select: {
            id: true,
            name: true,
          },
        },
        teacher: {
          select: {
            id: true,
            name: true,
          },
        },
        reviewedBy: {
          select: {
            id: true,
            name: true,
          },
        },
        parentRespondedBy: {
          select: { id: true, name: true },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  // PARENT: Reply to a report for one of their linked children.
  async respondToReport(data: {
    reportId: string;
    parentId: string;
    schoolId: string;
    status: 'SOLVED' | 'NOT_SOLVED';
    message: string;
  }) {
    return this.prisma.$transaction(async (tx) => {
      const report = await tx.disciplineReport.findFirst({
        where: {
          id: data.reportId,
          schoolId: data.schoolId,
        },
        select: {
          id: true,
          studentId: true,
          teacherId: true,
          reason: true,
        },
      });

      if (!report) {
        throw new NotFoundException('Discipline report not found');
      }

      const parentLink = await tx.parentChild.findFirst({
        where: {
          parentId: data.parentId,
          childId: report.studentId,
        },
        select: { parentId: true },
      });

      if (!parentLink) {
        throw new ForbiddenException(
          'You can only respond to a report for your linked child',
        );
      }

      const updated = await tx.disciplineReport.update({
        where: { id: report.id },
        data: {
          parentResponseStatus: data.status,
          parentResponseMessage: data.message,
          parentRespondedAt: new Date(),
          parentRespondedById: data.parentId,
        },
        include: {
          parentRespondedBy: {
            select: { id: true, name: true },
          },
        },
      });

      const schoolAdmins = await tx.user.findMany({
        where: {
          schoolId: data.schoolId,
          role: { in: ['ADMIN', 'COLLEGE_ADMIN'] },
        },
        select: { id: true },
      });
      const recipientIds = [
        ...new Set([
          report.teacherId,
          ...schoolAdmins.map((admin) => admin.id),
        ]),
      ];

      await tx.notification.createMany({
        data: recipientIds.map((recipientId) => ({
          recipientId,
          actorId: data.parentId,
          type: 'DISCIPLINE_PARENT_RESPONSE',
          title: 'Parent response to discipline report',
          message: `${updated.parentRespondedBy?.name ?? 'A parent'} marked the report for ${report.reason} as ${data.status === 'SOLVED' ? 'solved' : 'not solved'}: ${data.message}`,
          entityId: report.id,
          entityType: 'DISCIPLINE',
        })),
      });

      return {
        message: 'Your response was sent to the teacher and administrator.',
        report: updated,
      };
    });
  }
}
