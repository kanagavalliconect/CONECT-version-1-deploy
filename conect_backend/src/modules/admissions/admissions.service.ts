import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { AdmissionApplicationStatus, Prisma } from '@prisma/client';

@Injectable()
export class AdmissionsService {
  constructor(private readonly prisma: PrismaService) {}

  private async generateApplicationNo(schoolId: string): Promise<string> {
    const year = new Date().getFullYear();
    const prefix = `ADM-${year}-`;

    const count = await this.prisma.admissionApplication.count({
      where: { schoolId },
    });

    let applicationNo = `${prefix}${String(count + 1).padStart(5, '0')}`;

    while (
      await this.prisma.admissionApplication.findUnique({
        where: {
          schoolId_applicationNo: {
            schoolId,
            applicationNo,
          },
        },
        select: { id: true },
      })
    ) {
      applicationNo = `${prefix}${Date.now()}`;
    }

    return applicationNo;
  }

  async create(user: any, body: any) {
    if (!body.firstName?.trim()) {
      throw new BadRequestException('Student first name is required.');
    }

    if (!body.phone?.trim()) {
      throw new BadRequestException('Student phone number is required.');
    }

    if (!body.applyingClass?.trim()) {
      throw new BadRequestException('Applying class is required.');
    }

    const school = await this.prisma.school.findUnique({
      where: { id: user.schoolId },
      select: { id: true, academicYear: true },
    });

    if (!school) {
      throw new NotFoundException('Institution not found.');
    }

    const applicationNo = await this.generateApplicationNo(user.schoolId);

    return this.prisma.admissionApplication.create({
      data: {
        schoolId: user.schoolId,
        applicationNo,
        academicYear: body.academicYear || school.academicYear,

        firstName: body.firstName.trim(),
        lastName: body.lastName?.trim() || null,
        dateOfBirth: body.dateOfBirth
          ? new Date(body.dateOfBirth)
          : null,
        gender: body.gender || null,
        bloodGroup: body.bloodGroup || null,
        nationality: body.nationality || 'Indian',

        email: body.email || null,
        phone: body.phone.trim(),
        alternatePhone: body.alternatePhone || null,

        fatherName: body.fatherName || null,
        fatherOccupation: body.fatherOccupation || null,
        fatherPhone: body.fatherPhone || null,
        motherName: body.motherName || null,
        motherOccupation: body.motherOccupation || null,
        motherPhone: body.motherPhone || null,
        guardianName: body.guardianName || null,
        guardianRelation: body.guardianRelation || null,
        guardianPhone: body.guardianPhone || null,
        guardianEmail: body.guardianEmail || null,

        addressLine1: body.addressLine1 || null,
        addressLine2: body.addressLine2 || null,
        city: body.city || null,
        district: body.district || null,
        state: body.state || null,
        country: body.country || 'India',
        pincode: body.pincode || null,

        previousSchool: body.previousSchool || null,
        previousClass: body.previousClass || null,
        previousBoard: body.previousBoard || null,
        previousPercentage:
          body.previousPercentage !== undefined &&
          body.previousPercentage !== null &&
          body.previousPercentage !== ''
            ? Number(body.previousPercentage)
            : null,
        transferCertificateNo: body.transferCertificateNo || null,

        applyingClass: body.applyingClass.trim(),
        applyingSection: body.applyingSection || null,
        admissionType: body.admissionType || 'NEW_ADMISSION',
        academicGroup: body.academicGroup || null,

        medicalInformation: body.medicalInformation || null,
        remarks: body.remarks || null,
        documents: body.documents ?? Prisma.JsonNull,
      },
    });
  }

  async dashboard(user: any) {
    const schoolId = user.schoolId;

    const [
      totalApplications,
      pendingApplications,
      underReviewApplications,
      approvedApplications,
      admittedStudents,
      rejectedApplications,
      recentApplications,
    ] = await Promise.all([
      this.prisma.admissionApplication.count({ where: { schoolId } }),

      this.prisma.admissionApplication.count({
        where: { schoolId, status: 'PENDING' },
      }),

      this.prisma.admissionApplication.count({
        where: { schoolId, status: 'UNDER_REVIEW' },
      }),

      this.prisma.admissionApplication.count({
        where: { schoolId, status: 'APPROVED' },
      }),

      this.prisma.admissionApplication.count({
        where: { schoolId, status: 'ADMITTED' },
      }),

      this.prisma.admissionApplication.count({
        where: { schoolId, status: 'REJECTED' },
      }),

      this.prisma.admissionApplication.findMany({
        where: { schoolId },
        orderBy: { createdAt: 'desc' },
        take: 10,
      }),
    ]);

    return {
      totalApplications,
      pendingApplications,
      underReviewApplications,
      approvedApplications,
      admittedStudents,
      rejectedApplications,
      recentApplications,
    };
  }

  async findAll(user: any, status?: string) {
    const where: Prisma.AdmissionApplicationWhereInput = {
      schoolId: user.schoolId,
    };

    if (status) {
      if (
        !Object.values(AdmissionApplicationStatus).includes(
          status as AdmissionApplicationStatus,
        )
      ) {
        throw new BadRequestException('Invalid admission status.');
      }

      where.status = status as AdmissionApplicationStatus;
    }

    return this.prisma.admissionApplication.findMany({
      where,
      orderBy: { createdAt: 'desc' },
    });
  }

  async findOne(user: any, id: string) {
    const application = await this.prisma.admissionApplication.findFirst({
      where: { id, schoolId: user.schoolId },
    });

    if (!application) {
      throw new NotFoundException('Admission application not found.');
    }

    return application;
  }

  async updateStatus(user: any, id: string, body: any) {
    const allowedStatuses = Object.values(AdmissionApplicationStatus);

    if (!allowedStatuses.includes(body.status)) {
      throw new BadRequestException('Invalid admission status.');
    }

    const application = await this.prisma.admissionApplication.findFirst({
      where: { id, schoolId: user.schoolId },
    });

    if (!application) {
      throw new NotFoundException('Admission application not found.');
    }

    return this.prisma.admissionApplication.update({
      where: { id },
      data: {
        status: body.status,
        reviewedById: user.id,
        reviewedAt: new Date(),
        admittedAt:
          body.status === 'ADMITTED' ? new Date() : application.admittedAt,
        rejectionReason:
          body.status === 'REJECTED'
            ? body.rejectionReason || null
            : null,
      },
    });
  }
}