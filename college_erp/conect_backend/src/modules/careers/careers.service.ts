import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { ApplyJobDto, CreateJobDto } from './dto/careers.dto';

@Injectable()
export class CareersService {
  constructor(private readonly prisma: PrismaService) {}

  // ── Helpers ──────────────────────────────────────────────
  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId) {
      throw new ForbiddenException('No college context on token');
    }
    if (
      user.role !== 'SUPER_ADMIN' &&
      override &&
      override !== user.collegeId
    ) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private async assertModule(collegeId: string, moduleKey: string) {
    const cm = await this.prisma.collegeModule.findUnique({
      where: { collegeId_moduleKey: { collegeId, moduleKey } },
      select: { enabled: true },
    });
    if (cm && !cm.enabled) {
      throw new ForbiddenException(
        `The ${moduleKey} module is disabled for this college`,
      );
    }
  }

  private async resolveAcademicYearId(collegeId: string): Promise<string> {
    const current =
      (await this.prisma.academicYear.findFirst({
        where: { collegeId, isCurrent: true },
        select: { id: true },
      })) ??
      (await this.prisma.academicYear.findFirst({
        where: { collegeId },
        orderBy: { startDate: 'desc' },
        select: { id: true },
      }));
    if (!current) {
      throw new BadRequestException(
        'No academic year configured for this college',
      );
    }
    return current.id;
  }

  private mapJob(
    j: {
      id: string;
      title: string;
      description: string;
      salaryRange: string;
      experience: string;
      type: string;
      urgent: boolean;
      requirements: string[];
      createdAt: Date;
      college?: { name: string } | null;
      saves?: { userId: string }[];
      applications?: { userId: string | null }[];
    },
    userId: string,
  ) {
    return {
      id: j.id,
      title: j.title,
      description: j.description,
      salaryRange: j.salaryRange,
      experience: j.experience,
      type: j.type,
      urgent: j.urgent,
      requirements: j.requirements ?? [],
      isSaved: (j.saves ?? []).some((s) => s.userId === userId),
      hasApplied: (j.applications ?? []).some((a) => a.userId === userId),
      collegeName: j.college?.name ?? '',
      createdAt: j.createdAt.toISOString(),
    };
  }

  // ── List ─────────────────────────────────────────────────
  // Global: every user sees jobs posted by ALL colleges.
  async list(user: JwtUser, _collegeIdParam?: string) {
    const jobs = await this.prisma.collegeJob.findMany({
      where: {},
      orderBy: { createdAt: 'desc' },
      include: {
        college: { select: { name: true } },
        saves: { select: { userId: true } },
        applications: { select: { userId: true } },
      },
    });

    return jobs.map((j) => this.mapJob(j, user.id));
  }

  // ── Detail ───────────────────────────────────────────────
  // Global: any user can view any college's job.
  async detail(user: JwtUser, id: string, _collegeIdParam?: string) {
    const j = await this.prisma.collegeJob.findFirst({
      where: { id },
      include: {
        college: { select: { name: true } },
        saves: { select: { userId: true } },
        applications: { select: { userId: true } },
      },
    });
    if (!j) throw new NotFoundException('Job not found');
    return this.mapJob(j, user.id);
  }

  // ── Create ───────────────────────────────────────────────
  async create(user: JwtUser, dto: CreateJobDto, collegeIdParam?: string) {
    const collegeId = this.resolveCollege(user, collegeIdParam);
    await this.assertModule(collegeId, 'careers');

    const academicYearId = await this.resolveAcademicYearId(collegeId);
    const created = await this.prisma.collegeJob.create({
      data: {
        collegeId,
        academicYearId,
        title: dto.title.trim(),
        description: dto.description.trim(),
        salaryMin: dto.salaryMin,
        salaryMax: dto.salaryMax,
        salaryRange:
          dto.salaryRange?.trim() || `${dto.salaryMin} - ${dto.salaryMax}`,
        experience: dto.experience.trim(),
        type: dto.type.trim(),
        urgent: dto.urgent ?? false,
        requirements: dto.requirements ?? [],
      },
      include: { college: { select: { name: true } } },
    });
    return this.mapJob(created, user.id);
  }

  // ── Save (toggle for current user) ───────────────────────
  // Global: any user can save any college's job.
  async toggleSave(user: JwtUser, jobId: string, _collegeIdParam?: string) {
    const j = await this.prisma.collegeJob.findFirst({
      where: { id: jobId },
      select: { id: true },
    });
    if (!j) throw new NotFoundException('Job not found');

    const existing = await this.prisma.jobSave.findUnique({
      where: { jobId_userId: { jobId, userId: user.id } },
      select: { id: true },
    });

    if (existing) {
      await this.prisma.jobSave.delete({ where: { id: existing.id } });
    } else {
      await this.prisma.jobSave.create({
        data: { jobId, userId: user.id },
      });
    }
    return { saved: !existing };
  }

  // ── Saved jobs ───────────────────────────────────────────
  // Global: a user's saved jobs across ALL colleges.
  async saved(user: JwtUser, _collegeIdParam?: string) {
    const saves = await this.prisma.jobSave.findMany({
      where: { userId: user.id },
      include: {
        job: {
          include: {
            college: { select: { name: true } },
            saves: { select: { userId: true } },
            applications: { select: { userId: true } },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    return saves
      .map((s) => s.job)
      .filter((j): j is NonNullable<typeof j> => j != null)
      .map((j) => this.mapJob(j, user.id));
  }

  // ── Apply ────────────────────────────────────────────────
  // Global: any user can apply to any college's job.
  async apply(
    user: JwtUser,
    jobId: string,
    dto: ApplyJobDto,
    _collegeIdParam?: string,
  ) {
    const j = await this.prisma.collegeJob.findFirst({
      where: { id: jobId },
      select: { id: true },
    });
    if (!j) throw new NotFoundException('Job not found');

    const application = await this.prisma.jobApplication.create({
      data: {
        jobId,
        userId: user.id,
        applicantName: dto.applicantName.trim(),
        applicantEmail: dto.applicantEmail.trim(),
        applicantPhone: dto.applicantPhone?.trim() || null,
        experience: dto.experience?.trim() || null,
        linkedin: dto.linkedin?.trim() || null,
        resumeUrl: dto.resumeUrl || null,
      },
    });
    return { success: true, applicationId: application.id };
  }

  // ── Applicants (admin only) ──────────────────────────────
  async listApplicants(
    user: JwtUser,
    jobId: string,
    collegeIdParam?: string,
  ) {
    const collegeId = this.resolveCollege(user, collegeIdParam);
    await this.assertModule(collegeId, 'careers');

    if (user.role !== 'SUPER_ADMIN' && user.role !== 'COLLEGE_ADMIN') {
      throw new ForbiddenException('Not allowed to view applicants');
    }

    const job = await this.prisma.collegeJob.findFirst({
      where: { id: jobId, collegeId },
      select: { id: true, title: true },
    });
    if (!job) throw new NotFoundException('Job not found');

    const apps = await this.prisma.jobApplication.findMany({
      where: { jobId },
      orderBy: { createdAt: 'desc' },
    });

    return {
      jobId: job.id,
      jobTitle: job.title,
      total: apps.length,
      applicants: apps.map((a) => ({
        id: a.id,
        applicantName: a.applicantName,
        applicantEmail: a.applicantEmail,
        applicantPhone: a.applicantPhone,
        experience: a.experience,
        linkedin: a.linkedin,
        resumeUrl: a.resumeUrl,
        status: a.status,
        createdAt: a.createdAt.toISOString(),
      })),
    };
  }
}
