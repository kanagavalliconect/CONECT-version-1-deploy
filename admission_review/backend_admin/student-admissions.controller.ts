
import {
  Controller,
  Get,
  NotFoundException,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('student/admissions')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('STUDENT')
export class StudentAdmissionsController {
  constructor(
    private readonly prisma: PrismaService,
  ) {}

  /**
   * GET /student/admissions/me
   *
   * Returns the authenticated student's own admission information.
   */
  @Get('me')
  async getMyAdmission(
    @CurrentUser() user: JwtUser,
  ) {
    const userId = user.id || user.sub;
    const schoolId = user.schoolId;

    if (!userId || !schoolId) {
      throw new UnauthorizedException(
        'Student authentication or institution information is missing.',
      );
    }

    // Find only the authenticated student's profile
    // within their institution.
    const student = await this.prisma.studentProfile.findFirst({
      where: {
        userId,
        schoolId,
      },
      include: {
        admissionApplication: {
          include: {
            documents: {
              orderBy: {
                uploadedAt: 'desc',
              },
              select: {
                id: true,
                documentType: true,
                fileName: true,
                mimeType: true,
                fileSize: true,
                status: true,
                remarks: true,
                uploadedAt: true,
                verifiedAt: true,
              },
            },

            interviews: {
              orderBy: {
                scheduledAt: 'desc',
              },
            },

            evaluations: {
              orderBy: {
                evaluatedAt: 'desc',
              },
            },

            history: {
              orderBy: {
                createdAt: 'desc',
              },
            },
          },
        },
      },
    });

    if (!student) {
      throw new NotFoundException(
        'Student profile not found.',
      );
    }

    if (!student.admissionApplication) {
      throw new NotFoundException(
        'No admission application is linked to your student account.',
      );
    }

    const application = student.admissionApplication;

    // Retrieve the existing admission fee.
    const fee = await this.prisma.fee.findFirst({
      where: {
        schoolId: application.schoolId,
        studentId: student.id,
        title: `Admission Fee - ${application.applicationNo}`,
      },
      include: {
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

    return {
      success: true,

      application: {
        id: application.id,
        applicationNo: application.applicationNo,

        academicYear: application.academicYear,
        status: application.status,

        applicantName: [
          application.firstName,
          application.lastName,
        ]
          .filter(Boolean)
          .join(' '),

        firstName: application.firstName,
        lastName: application.lastName,

        email: application.email,
        phone: application.phone,

        applyingClass: application.applyingClass,
        applyingSection: application.applyingSection,

        courseName: application.courseName,
        department: application.department,

        submittedAt: application.submittedAt,
        reviewedAt: application.reviewedAt,
        admittedAt: application.admittedAt,
      },

      documents: application.documents,

      interviews: application.interviews,

      evaluations: application.evaluations,

      admissionFee: fee
        ? {
            id: fee.id,
            title: fee.title,

            amount: fee.amount,
            paidAmount: fee.paidAmount,

            remainingAmount: Math.max(
              0,
              fee.amount - fee.paidAmount,
            ),

            status: fee.status,
            dueDate: fee.dueDate,

            payments: fee.payments,
          }
        : null,

      history: application.history,
    };
  }
}
