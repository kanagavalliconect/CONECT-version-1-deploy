
import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { Prisma } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';

interface AdmissionSettingBody {
  academicYear: string;
  applicationOpen?: boolean;
  startDate?: string | Date | null;
  endDate?: string | Date | null;
  requiredDocuments?: unknown;
  availableClasses?: unknown;
  formConfiguration?: unknown;
  entranceTestRequired?: boolean;
  interviewRequired?: boolean;
  applicationFee?: number;
}

interface AdmissionSeatBody {
  academicYear: string;
  className: string;
  section?: string | null;
  capacity: number;
}

@Injectable()
export class AdmissionsSettingsService {
  constructor(private readonly prisma: PrismaService) {}

  // --------------------------------------------------
  // VALIDATION HELPERS
  // --------------------------------------------------

  private validateAcademicYear(academicYear: string): string {
    if (
      typeof academicYear !== 'string' ||
      !academicYear.trim()
    ) {
      throw new BadRequestException(
        'Academic year is required.',
      );
    }

    return academicYear.trim();
  }

  private validateBoolean(
    value: unknown,
    fieldName: string,
  ): void {
    if (value !== undefined && typeof value !== 'boolean') {
      throw new BadRequestException(
        `${fieldName} must be a boolean value.`,
      );
    }
  }

  private validateApplicationFee(value: unknown): void {
    if (
      value !== undefined &&
      (
        typeof value !== 'number' ||
        !Number.isSafeInteger(value) ||
        value < 0
      )
    ) {
      throw new BadRequestException(
        'Application fee must be a non-negative safe integer.',
      );
    }
  }

  private validateDate(
    value: string | Date | null | undefined,
    fieldName: string,
  ): Date | null | undefined {
    if (value === undefined) {
      return undefined;
    }

    if (value === null || value === '') {
      return null;
    }

    const date = value instanceof Date
      ? value
      : new Date(value);

    if (Number.isNaN(date.getTime())) {
      throw new BadRequestException(
        `Invalid ${fieldName}.`,
      );
    }

    return date;
  }

  private validateJson(
    value: unknown,
    fieldName: string,
  ):
    | Prisma.InputJsonValue
    | typeof Prisma.DbNull
    | undefined {
    if (value === undefined) {
      return undefined;
    }

    if (value === null) {
      return Prisma.DbNull;
    }

    try {
      const serialized = JSON.stringify(value);

      if (serialized === undefined) {
        throw new Error('Invalid JSON');
      }

      return JSON.parse(serialized) as Prisma.InputJsonValue;
    } catch {
      throw new BadRequestException(
        `${fieldName} must contain valid JSON data.`,
      );
    }
  }

  private validateCapacity(capacity: unknown): void {
    if (
      typeof capacity !== 'number' ||
      !Number.isSafeInteger(capacity) ||
      capacity < 0
    ) {
      throw new BadRequestException(
        'Capacity must be a non-negative safe integer.',
      );
    }
  }

  // --------------------------------------------------
  // CREATE OR UPDATE ADMISSION SETTINGS
  // --------------------------------------------------

  async createOrUpdateSetting(
    schoolId: string,
    body: AdmissionSettingBody,
  ) {
    if (!schoolId) {
      throw new BadRequestException(
        'Institution information is required.',
      );
    }

    if (!body || typeof body !== 'object') {
      throw new BadRequestException(
        'Invalid admission settings data.',
      );
    }

    const academicYear = this.validateAcademicYear(
      body.academicYear,
    );

    this.validateBoolean(
      body.applicationOpen,
      'Application open',
    );

    this.validateBoolean(
      body.entranceTestRequired,
      'Entrance test required',
    );

    this.validateBoolean(
      body.interviewRequired,
      'Interview required',
    );

    this.validateApplicationFee(body.applicationFee);

    const startDate = this.validateDate(
      body.startDate,
      'application start date',
    );

    const endDate = this.validateDate(
      body.endDate,
      'application end date',
    );

    const requiredDocuments = this.validateJson(
      body.requiredDocuments,
      'Required documents',
    );

    const availableClasses = this.validateJson(
      body.availableClasses,
      'Available classes or courses',
    );

    const formConfiguration = this.validateJson(
      body.formConfiguration,
      'Form configuration',
    );

    // Only update fields explicitly supplied by the caller.
    const updateData: Prisma.AdmissionSettingUpdateInput = {
      ...(body.applicationOpen !== undefined && {
        applicationOpen: body.applicationOpen,
      }),

      ...(startDate !== undefined && {
        startDate,
      }),

      ...(endDate !== undefined && {
        endDate,
      }),

      ...(requiredDocuments !== undefined && {
        requiredDocuments,
      }),

      ...(availableClasses !== undefined && {
        availableClasses,
      }),

      ...(formConfiguration !== undefined && {
        formConfiguration,
      }),

      ...(body.entranceTestRequired !== undefined && {
        entranceTestRequired: body.entranceTestRequired,
      }),

      ...(body.interviewRequired !== undefined && {
        interviewRequired: body.interviewRequired,
      }),

      ...(body.applicationFee !== undefined && {
        applicationFee: body.applicationFee,
      }),
    };

    const createData: Prisma.AdmissionSettingCreateInput = {
      school: {
        connect: { id: schoolId },
      },
      academicYear,
      applicationOpen: body.applicationOpen ?? true,
      startDate: startDate ?? null,
      endDate: endDate ?? null,
      entranceTestRequired:
        body.entranceTestRequired ?? false,
      interviewRequired:
        body.interviewRequired ?? false,
      applicationFee: body.applicationFee ?? 0,

      ...(requiredDocuments !== undefined && {
        requiredDocuments,
      }),

      ...(availableClasses !== undefined && {
        availableClasses,
      }),

      ...(formConfiguration !== undefined && {
        formConfiguration,
      }),
    };

    const existingSetting = await this.prisma.admissionSetting.findUnique({
      where: { schoolId_academicYear: { schoolId, academicYear } },
      select: { startDate: true, endDate: true },
    });
    const effectiveStartDate =
      startDate !== undefined ? startDate : existingSetting?.startDate ?? null;
    const effectiveEndDate =
      endDate !== undefined ? endDate : existingSetting?.endDate ?? null;
    if (
      effectiveStartDate &&
      effectiveEndDate &&
      effectiveEndDate < effectiveStartDate
    ) {
      throw new BadRequestException(
        'End date must be after start date.',
      );
    }

    return this.prisma.admissionSetting.upsert({
      where: {
        schoolId_academicYear: {
          schoolId,
          academicYear,
        },
      },
      create: createData,
      update: updateData,
    });
  }

  // --------------------------------------------------
  // GET ALL ADMISSION SETTINGS
  // --------------------------------------------------

  async getSettings(schoolId: string) {
    if (!schoolId) {
      throw new BadRequestException(
        'Institution information is required.',
      );
    }

    return this.prisma.admissionSetting.findMany({
      where: {
        schoolId,
      },
      orderBy: {
        academicYear: 'desc',
      },
    });
  }

  // --------------------------------------------------
  // GET SETTINGS FOR ONE ACADEMIC YEAR
  // --------------------------------------------------

  async getSetting(
    schoolId: string,
    academicYear: string,
  ) {
    if (!schoolId) {
      throw new BadRequestException(
        'Institution information is required.',
      );
    }

    const year = this.validateAcademicYear(academicYear);

    const setting = await this.prisma.admissionSetting.findUnique({
      where: {
        schoolId_academicYear: {
          schoolId,
          academicYear: year,
        },
      },
    });

    if (!setting) {
      throw new NotFoundException(
        'Admission settings not found.',
      );
    }

    return setting;
  }

  // --------------------------------------------------
  // CREATE OR UPDATE ADMISSION SEAT CAPACITY
  // --------------------------------------------------

  async saveSeat(
    schoolId: string,
    body: AdmissionSeatBody,
  ) {
    if (!schoolId) {
      throw new BadRequestException(
        'Institution information is required.',
      );
    }

    if (!body || typeof body !== 'object') {
      throw new BadRequestException(
        'Invalid admission seat data.',
      );
    }

    const academicYear = this.validateAcademicYear(
      body.academicYear,
    );

    if (
      typeof body.className !== 'string' ||
      !body.className.trim()
    ) {
      throw new BadRequestException(
        'Class name or course name is required.',
      );
    }

    this.validateCapacity(body.capacity);

    const className = body.className.trim();

    const section =
      body.section === undefined || body.section === null
        ? null
        : body.section.trim();

    if (section !== null && !section) {
      throw new BadRequestException(
        'Section cannot be an empty string.',
      );
    }

    return this.prisma.$transaction(
      async (tx) => {
        const existing = await tx.admissionSeat.findFirst({
          where: {
            schoolId,
            academicYear,
            className,
            section,
          },
        });

        if (existing) {
          if (body.capacity < existing.reservedCount) {
            throw new BadRequestException(
              `Capacity cannot be lower than ${existing.reservedCount} reserved seats.`,
            );
          }

          return tx.admissionSeat.update({
            where: {
              id: existing.id,
            },
            data: {
              capacity: body.capacity,
            },
          });
        }

        return tx.admissionSeat.create({
          data: {
            schoolId,
            academicYear,
            className,
            section,
            capacity: body.capacity,
            reservedCount: 0,
          },
        });
      },
      {
        isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
      },
    );
  }

  async updateSeat(
    schoolId: string,
    seatId: string,
    body: AdmissionSeatBody,
  ) {
    if (!schoolId || !seatId || !body || typeof body !== 'object') {
      throw new BadRequestException(
        'Institution, seat, and capacity information are required.',
      );
    }

    const academicYear = this.validateAcademicYear(body.academicYear);
    if (typeof body.className !== 'string' || !body.className.trim()) {
      throw new BadRequestException(
        'Class name or course name is required.',
      );
    }
    this.validateCapacity(body.capacity);

    const className = body.className.trim();
    const section =
      body.section === undefined || body.section === null
        ? null
        : body.section.trim();
    if (section !== null && !section) {
      throw new BadRequestException('Section cannot be an empty string.');
    }

    return this.prisma.$transaction(
      async (tx) => {
        const existing = await tx.admissionSeat.findFirst({
          where: { id: seatId, schoolId },
        });
        if (!existing) {
          throw new NotFoundException('Admission seat record not found.');
        }
        if (body.capacity < existing.reservedCount) {
          throw new BadRequestException(
            `Capacity cannot be lower than ${existing.reservedCount} reserved seats.`,
          );
        }

        const duplicate = await tx.admissionSeat.findFirst({
          where: {
            schoolId,
            academicYear,
            className,
            section,
            id: { not: seatId },
          },
          select: { id: true },
        });
        if (duplicate) {
          throw new BadRequestException(
            'A seat capacity row already exists for this year, class, and section.',
          );
        }

        return tx.admissionSeat.update({
          where: { id: seatId },
          data: { academicYear, className, section, capacity: body.capacity },
        });
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );
  }

  // --------------------------------------------------
  // GET ADMISSION SEATS
  // --------------------------------------------------

  async getSeats(
    schoolId: string,
    academicYear?: string,
  ) {
    if (!schoolId) {
      throw new BadRequestException(
        'Institution information is required.',
      );
    }

    const year = academicYear
      ? this.validateAcademicYear(academicYear)
      : undefined;

    return this.prisma.admissionSeat.findMany({
      where: {
        schoolId,
        ...(year ? { academicYear: year } : {}),
      },
      orderBy: [
        {
          academicYear: 'desc',
        },
        {
          className: 'asc',
        },
        {
          section: 'asc',
        },
      ],
    });
  }

  // --------------------------------------------------
  // DELETE ADMISSION SEAT
  // --------------------------------------------------

  async deleteSeat(
    schoolId: string,
    seatId: string,
  ) {
    if (!schoolId || !seatId) {
      throw new BadRequestException(
        'Institution and seat information are required.',
      );
    }

    return this.prisma.$transaction(
      async (tx) => {
        const seat = await tx.admissionSeat.findFirst({
          where: {
            id: seatId,
            schoolId,
          },
        });

        if (!seat) {
          throw new NotFoundException(
            'Admission seat record not found.',
          );
        }

        if (seat.reservedCount > 0) {
          throw new BadRequestException(
            'Cannot delete a seat record with reserved seats.',
          );
        }

        return tx.admissionSeat.delete({
          where: {
            id: seat.id,
          },
        });
      },
      {
        isolationLevel: Prisma.TransactionIsolationLevel.Serializable,
      },
    );
  }
}
