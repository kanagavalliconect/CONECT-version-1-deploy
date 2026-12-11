import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class FeeHeadsService {
  constructor(private prisma: PrismaService) {}

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId)
      throw new ForbiddenException('No college context on token');
    if (user.role !== 'SUPER_ADMIN' && override && override !== user.collegeId)
      throw new ForbiddenException('Cross-college access denied');
    return user.collegeId;
  }

  async list(user: JwtUser, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const [heads, scholarships] = await Promise.all([
      this.prisma.feeHead.findMany({
        where: { collegeId },
        orderBy: { name: 'asc' },
      }),
      this.prisma.scholarship.findMany({
        where: { collegeId },
        orderBy: { name: 'asc' },
      }),
    ]);
    return { feeHeads: heads, scholarships };
  }

  async createHead(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.name || !dto?.code)
      throw new BadRequestException('name and code are required');
    return this.prisma.feeHead.create({
      data: {
        collegeId,
        name: dto.name,
        code: dto.code,
        recurring: dto.recurring ?? true,
        isActive: dto.isActive ?? true,
      },
    });
  }

  async updateHead(user: JwtUser, id: string, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const head = await this.prisma.feeHead.findFirst({
      where: { id, collegeId },
    });
    if (!head) throw new NotFoundException('Fee head not found');
    return this.prisma.feeHead.update({
      where: { id },
      data: {
        ...(dto.name !== undefined && { name: dto.name }),
        ...(dto.code !== undefined && { code: dto.code }),
        ...(dto.recurring !== undefined && { recurring: dto.recurring }),
        ...(dto.isActive !== undefined && { isActive: dto.isActive }),
      },
    });
  }

  async removeHead(user: JwtUser, id: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const head = await this.prisma.feeHead.findFirst({
      where: { id, collegeId },
    });
    if (!head) throw new NotFoundException('Fee head not found');
    await this.prisma.feeHead.delete({ where: { id } });
    return { message: 'Fee head deleted' };
  }

  async createScholarship(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.name) throw new BadRequestException('name is required');
    return this.prisma.scholarship.create({
      data: {
        collegeId,
        name: dto.name,
        type: dto.type ?? 'MERIT',
        amount: dto.amount ?? 0,
        isActive: dto.isActive ?? true,
      },
    });
  }

  async installments(user: JwtUser, studentFeeId: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    return this.prisma.feeInstallment.findMany({
      where: { collegeId, studentFeeId },
      orderBy: { dueDate: 'asc' },
    });
  }

  async createInstallment(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.studentFeeId || dto?.amount == null || !dto?.dueDate)
      throw new BadRequestException(
        'studentFeeId, amount and dueDate are required',
      );
    return this.prisma.feeInstallment.create({
      data: {
        collegeId,
        studentFeeId: dto.studentFeeId,
        amount: dto.amount,
        dueDate: new Date(dto.dueDate),
        status: dto.status ?? 'PENDING',
      },
    });
  }

  async refunds(user: JwtUser, studentFeeId: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    return this.prisma.feeRefund.findMany({
      where: { collegeId, studentFeeId },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createRefund(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.studentFeeId || dto?.amount == null)
      throw new BadRequestException('studentFeeId and amount are required');
    return this.prisma.feeRefund.create({
      data: {
        collegeId,
        studentFeeId: dto.studentFeeId,
        amount: dto.amount,
        deduction: dto.deduction ?? 0,
        netRefunded: Math.max(0, dto.amount - (dto.deduction ?? 0)),
        createdBy: user.id,
        reason: dto.reason ?? null,
        status: dto.status ?? 'PENDING',
      },
    });
  }
}

