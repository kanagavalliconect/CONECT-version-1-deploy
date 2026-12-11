import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class ClinicalService {
  constructor(private prisma: PrismaService) {}

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId)
      throw new ForbiddenException('No college context on token');
    if (user.role !== 'SUPER_ADMIN' && override && override !== user.collegeId)
      throw new ForbiddenException('Cross-college access denied');
    return user.collegeId;
  }

  async rotations(user: JwtUser, studentId?: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    return this.prisma.clinicalRotation.findMany({
      where: { collegeId, ...(studentId ? { studentId } : {}) },
      include: { student: { select: { id: true, name: true } } },
      orderBy: { startDate: 'desc' },
    });
  }

  async createRotation(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.studentId || !dto?.department || !dto?.startDate || !dto?.endDate)
      throw new BadRequestException(
        'studentId, department, startDate and endDate are required',
      );
    return this.prisma.clinicalRotation.create({
      data: {
        collegeId,
        studentId: dto.studentId,
        department: dto.department,
        hospital: dto.hospital ?? null,
        startDate: new Date(dto.startDate),
        endDate: new Date(dto.endDate),
        status: dto.status ?? 'ACTIVE',
      },
    });
  }

  async logbook(user: JwtUser, rotationId: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    return this.prisma.clinicalLogbookEntry.findMany({
      where: { collegeId, rotationId },
      orderBy: { date: 'desc' },
    });
  }

  async createLogbook(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.rotationId || !dto?.studentId || !dto?.date || !dto?.procedure)
      throw new BadRequestException(
        'rotationId, studentId, date and procedure are required',
      );
    return this.prisma.clinicalLogbookEntry.create({
      data: {
        collegeId,
        rotationId: dto.rotationId,
        studentId: dto.studentId,
        date: new Date(dto.date),
        procedure: dto.procedure,
        notes: dto.notes ?? null,
      },
    });
  }

  async assessments(user: JwtUser, studentId?: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    return this.prisma.clinicalAssessment.findMany({
      where: { collegeId, ...(studentId ? { studentId } : {}) },
      include: { rotation: { select: { id: true, department: true } } },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createAssessment(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (
      !dto?.rotationId ||
      !dto?.studentId ||
      dto?.score == null ||
      dto?.maxScore == null
    )
      throw new BadRequestException(
        'rotationId, studentId, score and maxScore are required',
      );
    const score = Number(dto.score);
    const maxScore = Number(dto.maxScore);
    const grade =
      dto.grade ??
      (maxScore > 0
        ? `${Math.round((score / maxScore) * 100)}%`
        : null);
    return this.prisma.clinicalAssessment.create({
      data: {
        collegeId,
        rotationId: dto.rotationId,
        studentId: dto.studentId,
        score,
        maxScore,
        grade,
      },
    });
  }

  async removeRotation(user: JwtUser, id: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const rotation = await this.prisma.clinicalRotation.findFirst({
      where: { id, collegeId },
    });
    if (!rotation) throw new NotFoundException('Rotation not found');
    await this.prisma.clinicalRotation.delete({ where: { id } });
    return { message: 'Rotation deleted' };
  }
}