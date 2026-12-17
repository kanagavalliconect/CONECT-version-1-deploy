import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AdmissionStatus, AdmissionType } from '@prisma/client';

const VALID_TYPES = new Set(Object.values(AdmissionType));
const VALID_STATUSES = new Set(Object.values(AdmissionStatus));

type UploadedFiles = Record<string, Express.Multer.File[]>;

@Injectable()
export class AdmissionsService {
  constructor(private prisma: PrismaService) {}

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN') {
      if (!override) {
        throw new BadRequestException(
          'overrideCollegeId is required for super admin',
        );
      }
      return override;
    }
    if (override && user.collegeId && override !== user.collegeId) {
      throw new ForbiddenException('Admission not in your college');
    }
    if (!user.collegeId) throw new ForbiddenException('No college assigned');
    return user.collegeId;
  }

  private fileUrl(files: UploadedFiles, key: string): string | null {
    const f = files?.[key]?.[0];
    return f ? `/uploads/admissions/${f.filename}` : null;
  }

  private str(v: any): string | null {
    if (v === undefined || v === null) return null;
    const s = String(v).trim();
    return s === '' ? null : s;
  }

  private num(v: any): number | null {
    if (v === undefined || v === null || v === '') return null;
    const n = Number(v);
    return Number.isFinite(n) ? n : null;
  }

  private date(v: any): Date | null {
    const s = this.str(v);
    if (!s) return null;
    const d = new Date(s);
    return Number.isNaN(d.getTime()) ? null : d;
  }

  private async nextApplicationNo(collegeId: string): Promise<string> {
    const year = new Date().getFullYear();
    const prefix = `ADM-${year}-`;
    const count = await this.prisma.admission.count({
      where: { collegeId, applicationNo: { startsWith: prefix } },
    });
    return `${prefix}${String(count + 1).padStart(4, '0')}`;
  }

  private buildData(body: any, files: UploadedFiles) {
    const admissionType = this.str(body.admissionType) ?? 'NEW';
    if (!VALID_TYPES.has(admissionType as AdmissionType)) {
      throw new BadRequestException(`Invalid admissionType "${admissionType}"`);
    }
    const data: any = {
      admissionDate: this.date(body.admissionDate) ?? new Date(),
      academicYearId: this.str(body.academicYearId),
      admissionType: admissionType as AdmissionType,
      admissionCategory: this.str(body.admissionCategory),
      studentName: this.str(body.studentName),
      dateOfBirth: this.date(body.dateOfBirth),
      gender: this.str(body.gender),
      bloodGroup: this.str(body.bloodGroup),
      studentPhotoUrl: this.fileUrl(files, 'studentPhoto'),
      fatherName: this.str(body.fatherName),
      fatherMobile: this.str(body.fatherMobile),
      motherName: this.str(body.motherName),
      motherMobile: this.str(body.motherMobile),
      guardianName: this.str(body.guardianName),
      studentMobile: this.str(body.studentMobile),
      studentEmail: this.str(body.studentEmail),
      permanentAddress: this.str(body.permanentAddress),
      state: this.str(body.state),
      district: this.str(body.district),
      pincode: this.str(body.pincode),
      departmentId: this.str(body.departmentId),
      courseId: this.str(body.courseId),
      admissionBatch: this.str(body.admissionBatch),
      yearOfStudy: this.num(body.yearOfStudy) ?? 1,
      semesterId: this.str(body.semesterId),
      previousQualification: this.str(body.previousQualification),
      previousInstitution: this.str(body.previousInstitution),
      previousMarks: this.str(body.previousMarks),
      tenthMarksheetUrl: this.fileUrl(files, 'tenthMarksheet'),
      twelfthMarksheetUrl: this.fileUrl(files, 'twelfthMarksheet'),
      transferCertificateUrl: this.fileUrl(files, 'transferCertificate'),
      notes: this.str(body.notes),
    };
    return data;
  }

  async create(
    user: JwtUser,
    body: any,
    files: UploadedFiles,
    override?: string,
  ) {
    const collegeId = this.resolveCollege(user, override);
    const data = this.buildData(body, files);

    if (!data.studentName)
      throw new BadRequestException('studentName is required');
    if (!data.courseId) throw new BadRequestException('courseId is required');
    if (!data.academicYearId) {
      throw new BadRequestException('academicYearId is required');
    }

    const applicationNo = await this.nextApplicationNo(collegeId);
    const created = await this.prisma.admission.create({
      data: { ...data, collegeId, applicationNo },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'admission.created',
        targetType: 'Admission',
        targetId: created.id,
        metadata: { applicationNo, collegeId },
      },
    });

    return created;
  }

  async list(user: JwtUser, query: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const page = Math.max(parseInt(query.page) || 1, 1);
    const take = Math.min(Math.max(parseInt(query.take) || 20, 1), 100);
    const where: any = { collegeId };
    if (query.status) where.status = query.status;
    if (query.courseId) where.courseId = query.courseId;
    if (query.search) {
      where.OR = [
        { studentName: { contains: query.search, mode: 'insensitive' } },
        { applicationNo: { contains: query.search, mode: 'insensitive' } },
        { studentEmail: { contains: query.search, mode: 'insensitive' } },
      ];
    }
    const [data, total] = await Promise.all([
      this.prisma.admission.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * take,
        take,
      }),
      this.prisma.admission.count({ where }),
    ]);
    return {
      data,
      meta: {
        total,
        page,
        take,
        totalPages: Math.ceil(total / take),
        hasNext: page * take < total,
        hasPrev: page > 1,
      },
    };
  }

  async stats(user: JwtUser, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const grouped = await this.prisma.admission.groupBy({
      by: ['status'],
      where: { collegeId },
      _count: { status: true },
    });
    const counts: Record<string, number> = {};
    for (const s of Object.values(AdmissionStatus)) counts[s] = 0;
    let total = 0;
    for (const g of grouped) {
      counts[g.status] = g._count.status;
      total += g._count.status;
    }
    return { total, ...counts };
  }

  async admissionAnalytics(user: JwtUser, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const currentYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, isCurrent: true },
    });
    const where: any = { collegeId };
    if (currentYear) where.academicYearId = currentYear.id;

    const grouped = await this.prisma.admission.groupBy({
      by: ['gender'],
      where,
      _count: { gender: true },
    });

    const male =
      grouped.find((g) => (g.gender ?? '').toUpperCase() === 'MALE')?._count
        .gender ?? 0;
    const female =
      grouped.find((g) => (g.gender ?? '').toUpperCase() === 'FEMALE')?._count
        .gender ?? 0;
    const other =
      grouped.find(
        (g) =>
          (g.gender ?? '').toUpperCase() !== 'MALE' &&
          (g.gender ?? '').toUpperCase() !== 'FEMALE',
      )?._count.gender ?? 0;

    return {
      academicYear: currentYear?.name ?? 'All Years',
      academicYearId: currentYear?.id ?? null,
      total: male + female + other,
      male,
      female,
      other,
    };
  }

  async admissionReport(user: JwtUser, query: { academicYearId?: string }, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const where: any = { collegeId };
    if (query.academicYearId) where.academicYearId = query.academicYearId;

    const [admissions, courses] = await Promise.all([
      this.prisma.admission.findMany({
        where,
        orderBy: { createdAt: 'desc' },
      }),
      this.prisma.course.findMany({
        where: { collegeId },
        select: { id: true, name: true },
      }),
    ]);

    const courseMap = new Map(courses.map((c) => [c.id, c.name]));

    return {
      collegeId,
      rows: admissions.map((a) => ({
        applicationNo: a.applicationNo,
        studentName: a.studentName,
        gender: a.gender ?? '-',
        admissionDate: a.admissionDate.toISOString().split('T')[0],
        courseName: courseMap.get(a.courseId) ?? a.courseId,
        status: a.status,
      })),
    };
  }

  async getOne(user: JwtUser, id: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const admission = await this.prisma.admission.findUnique({ where: { id } });
    if (!admission) throw new NotFoundException('Admission not found');
    if (admission.collegeId !== collegeId) {
      throw new ForbiddenException('Admission not in your college');
    }
    return admission;
  }

  async update(
    user: JwtUser,
    id: string,
    body: any,
    files: UploadedFiles,
    override?: string,
  ) {
    const collegeId = this.resolveCollege(user, override);
    const existing = await this.prisma.admission.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Admission not found');
    if (existing.collegeId !== collegeId) {
      throw new ForbiddenException('Admission not in your college');
    }

    const data = this.buildData(body, files);
    // keep existing document urls when no new file uploaded
    if (!data.studentPhotoUrl) data.studentPhotoUrl = existing.studentPhotoUrl;
    if (!data.tenthMarksheetUrl)
      data.tenthMarksheetUrl = existing.tenthMarksheetUrl;
    if (!data.twelfthMarksheetUrl)
      data.twelfthMarksheetUrl = existing.twelfthMarksheetUrl;
    if (!data.transferCertificateUrl) {
      data.transferCertificateUrl = existing.transferCertificateUrl;
    }
    delete data.applicationNo;

    return this.prisma.admission.update({ where: { id }, data });
  }

  async setStatus(
    user: JwtUser,
    id: string,
    status: string,
    override?: string,
  ) {
    const collegeId = this.resolveCollege(user, override);
    const existing = await this.prisma.admission.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Admission not found');
    if (existing.collegeId !== collegeId) {
      throw new ForbiddenException('Admission not in your college');
    }
    const s = (status || '').toUpperCase();
    if (!VALID_STATUSES.has(s as AdmissionStatus)) {
      throw new BadRequestException(`Invalid status "${status}"`);
    }
    return this.prisma.admission.update({
      where: { id },
      data: { status: s as AdmissionStatus },
    });
  }

  async remove(user: JwtUser, id: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const existing = await this.prisma.admission.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Admission not found');
    if (existing.collegeId !== collegeId) {
      throw new ForbiddenException('Admission not in your college');
    }
    await this.prisma.admission.delete({ where: { id } });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'admission.deleted',
        targetType: 'Admission',
        targetId: id,
        metadata: { applicationNo: existing.applicationNo, collegeId },
      },
    });
    return { success: true, message: 'Admission deleted' };
  }
}
