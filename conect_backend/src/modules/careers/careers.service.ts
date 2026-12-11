import { ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class CareersService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

    async createJob(
    user: JwtUser,
    data: {
      title: string;
      description: string;
      salaryMin: number;
      salaryMax: number;
      salaryRange: string;
      experience: string;
      type: string;
      urgent?: boolean;
      requirements?: string[];
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    // Only ADMIN / SUPER_ADMIN can post jobs
    if (user.role !== 'ADMIN' && user.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only admins can post jobs');
    }

    const job = await this.prisma.job.create({
      data: {
        schoolId,
        title: data.title,
        description: data.description,
        salaryMin: data.salaryMin,
        salaryMax: data.salaryMax,
        salaryRange: data.salaryRange,
        experience: data.experience,
        type: data.type,
        urgent: data.urgent ?? false,
        requirements: data.requirements ?? [],
      },
    });

    return {
      id: job.id,
      title: job.title,
      description: job.description,
      salaryRange: job.salaryRange,
      experience: job.experience,
      type: job.type,
      urgent: job.urgent,
      requirements: job.requirements,
      isSaved: false,
      createdAt: job.createdAt.toISOString(),
    };
  }

    async list(user: JwtUser) {
    // ✅ GLOBAL — no schoolId filter
    const jobs = await this.prisma.job.findMany({
      orderBy: [{ urgent: 'desc' }, { createdAt: 'desc' }],
      include: {
        savedBy: { where: { userId: user.id }, select: { id: true } },
        school: { select: { name: true, code: true } },
      },
    });
    return jobs.map((j) => ({
      id: j.id,
      title: j.title,
      description: j.description,
      salaryRange: j.salaryRange,
      experience: j.experience,
      type: j.type,
      urgent: j.urgent,
      requirements: j.requirements,
      isSaved: j.savedBy.length > 0,
      schoolName: j.school?.name ?? '',
      schoolCode: j.school?.code ?? '',
      schoolId: j.schoolId,
      isOwned: user.role === 'SUPER_ADMIN' || j.schoolId === user.schoolId,
      createdAt: j.createdAt.toISOString(),
    }));
  }

    async updateJob(user: JwtUser, jobId: string, data: Partial<{ title: string; description: string; salaryMin: number; salaryMax: number; salaryRange: string; experience: string; type: string; urgent: boolean; requirements: string[] }>) {
    const job = await this.prisma.job.findUnique({ where: { id: jobId } });
    if (!job) throw new NotFoundException('Job not found');

    if (user.role !== 'SUPER_ADMIN' && (user.role !== 'ADMIN' || job.schoolId !== user.schoolId)) {
      throw new ForbiddenException('You can only edit your own school\'s jobs');
    }

    return this.prisma.job.update({ where: { id: jobId }, data });
  }

  async deleteJob(user: JwtUser, jobId: string) {
    const job = await this.prisma.job.findUnique({ where: { id: jobId } });
    if (!job) throw new NotFoundException('Job not found');

    if (user.role !== 'SUPER_ADMIN' && (user.role !== 'ADMIN' || job.schoolId !== user.schoolId)) {
      throw new ForbiddenException('You can only delete your own school\'s jobs');
    }

    await this.prisma.job.delete({ where: { id: jobId } });
    return { success: true };
  }

  async getOne(user: JwtUser, id: string) {
    const job = await this.prisma.job.findUnique({ where: { id } });
    if (!job) throw new NotFoundException('Job not found');
    this.schoolScope.assertSameSchool(user, job.schoolId);
    return {
      id: job.id,
      title: job.title,
      description: job.description,
      salaryRange: job.salaryRange,
      experience: job.experience,
      type: job.type,
      urgent: job.urgent,
      requirements: job.requirements,
    };
  }

    async toggleSaveJob(user: JwtUser, jobId: string) {
    const job = await this.prisma.job.findUnique({ where: { id: jobId } });
    if (!job) throw new NotFoundException('Job not found');
    this.schoolScope.assertSameSchool(user, job.schoolId);

    const existing = await this.prisma.savedJob.findUnique({
      where: { jobId_userId: { jobId, userId: user.id } },
    });

    if (existing) {
      await this.prisma.savedJob.delete({ where: { id: existing.id } });
      return { saved: false };
    } else {
      await this.prisma.savedJob.create({ data: { jobId, userId: user.id } });
      return { saved: true };
    }
  }

  async getSavedJobs(user: JwtUser) {
    const saved = await this.prisma.savedJob.findMany({
      where: { userId: user.id },
      include: { job: true },
      orderBy: { createdAt: 'desc' },
    });
    return saved.map((s) => ({
      id: s.job.id,
      title: s.job.title,
      description: s.job.description,
      salaryRange: s.job.salaryRange,
      experience: s.job.experience,
      type: s.job.type,
      urgent: s.job.urgent,
      requirements: s.job.requirements,
      isSaved: true,
      createdAt: s.job.createdAt.toISOString(),
    }));
  }

  async apply(user: JwtUser, jobId: string, resumeUrl: string) {
    const job = await this.prisma.job.findUnique({ where: { id: jobId } });
    if (!job) throw new NotFoundException('Job not found');
    this.schoolScope.assertSameSchool(user, job.schoolId);

    const existing = await this.prisma.jobApplication.findUnique({
      where: { jobId_userId: { jobId, userId: user.id } },
    });
    if (existing) throw new ConflictException('Already applied');

    return this.prisma.jobApplication.create({
      data: { jobId, userId: user.id, resumeUrl },
    });
  }
}