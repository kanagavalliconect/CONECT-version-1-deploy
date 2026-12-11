
import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';

@Injectable()
export class AdmissionsEnquiriesService {
  constructor(private prisma: PrismaService) {}

  async create(schoolId: string, body: any) {
    if (!body.studentName || !body.phone || !body.academicYear) {
      throw new BadRequestException(
        'Student name, phone and academic year are required',
      );
    }

    return this.prisma.admissionEnquiry.create({
      data: {
        schoolId,
        studentName: body.studentName,
        parentName: body.parentName || null,
        email: body.email || null,
        phone: body.phone,
        interestedClass: body.interestedClass || null,
        academicYear: body.academicYear,
        source: body.source || null,
        remarks: body.remarks || null,
      },
    });
  }

  async findAll(schoolId: string, query: any) {
    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(query.limit) || 20));
    const search = query.search?.trim();

    const where: any = {
      schoolId,
      ...(query.status ? { status: query.status } : {}),
      ...(query.academicYear
        ? { academicYear: query.academicYear }
        : {}),
      ...(search
        ? {
            OR: [
              { studentName: { contains: search, mode: 'insensitive' } },
              { parentName: { contains: search, mode: 'insensitive' } },
              { phone: { contains: search } },
              { email: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const [items, total] = await this.prisma.$transaction([
      this.prisma.admissionEnquiry.findMany({
        where,
        include: {
          assignedTo: {
            select: { id: true, name: true, email: true },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.admissionEnquiry.count({ where }),
    ]);

    return {
      items,
      pagination: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
      },
    };
  }

  async update(
    schoolId: string,
    enquiryId: string,
    body: any,
  ) {
    const enquiry = await this.prisma.admissionEnquiry.findFirst({
      where: { id: enquiryId, schoolId },
    });

    if (!enquiry) {
      throw new NotFoundException('Admission enquiry not found');
    }

    const allowedStatuses = [
      'NEW',
      'CONTACTED',
      'FOLLOW_UP',
      'CONVERTED',
      'CLOSED',
    ];

    if (
      body.status &&
      !allowedStatuses.includes(body.status)
    ) {
      throw new BadRequestException('Invalid enquiry status');
    }

    return this.prisma.admissionEnquiry.update({
      where: { id: enquiryId },
      data: {
        status: body.status,
        remarks: body.remarks,
        followUpAt: body.followUpAt
          ? new Date(body.followUpAt)
          : body.followUpAt === null
            ? null
            : undefined,
      },
    });
  }

  async assign(
    schoolId: string,
    enquiryId: string,
    body: { assignedToId: string },
  ) {
    const enquiry = await this.prisma.admissionEnquiry.findFirst({
      where: { id: enquiryId, schoolId },
    });

    if (!enquiry) {
      throw new NotFoundException('Admission enquiry not found');
    }

    const staff = await this.prisma.user.findFirst({
      where: {
        id: body.assignedToId,
        schoolId,
        role: { in: ['ADMIN', 'TEACHER', 'COLLEGE_FACULTY'] },
        status: 'ACTIVE',
      },
    });

    if (!staff) {
      throw new BadRequestException(
        'Active staff member not found in this institution',
      );
    }

    return this.prisma.admissionEnquiry.update({
      where: { id: enquiryId },
      data: { assignedToId: staff.id },
      include: {
        assignedTo: {
          select: { id: true, name: true, email: true },
        },
      },
    });
  }

  async convertToApplication(
    schoolId: string,
    userId: string,
    enquiryId: string,
  ) {
    return this.prisma.$transaction(async (tx) => {
      const enquiry = await tx.admissionEnquiry.findFirst({
        where: { id: enquiryId, schoolId },
      });

      if (!enquiry) {
        throw new NotFoundException('Admission enquiry not found');
      }

      if (enquiry.convertedApplicationId) {
        throw new BadRequestException(
          'This enquiry has already been converted',
        );
      }

      const applicationNo = `ADM-${Date.now()}-${Math.floor(
        100 + Math.random() * 900,
      )}`;

      const application = await tx.admissionApplication.create({
        data: {
          schoolId,
          applicationNo,
          academicYear: enquiry.academicYear,
          status: 'SUBMITTED',
          firstName: enquiry.studentName,
          email: enquiry.email || `${enquiry.phone}@pending.invalid`,
          phone: enquiry.phone,
          applyingClass: enquiry.interestedClass || 'Not specified',
          guardianName: enquiry.parentName || null,
          submittedAt: new Date(),
        },
      });

      await tx.admissionHistory.create({
        data: {
          applicationId: application.id,
          actorId: userId,
          action: 'ENQUIRY_CONVERTED',
          remarks: `Converted from enquiry ${enquiry.id}`,
          metadata: { enquiryId: enquiry.id },
        },
      });

      await tx.admissionEnquiry.update({
        where: { id: enquiry.id },
        data: {
          status: 'CONVERTED',
          convertedApplicationId: application.id,
        },
      });

      return application;
    });
  }
}
