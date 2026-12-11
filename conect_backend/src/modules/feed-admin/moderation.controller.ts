import {
  Controller, Get, Param, Put, Query, Body, UseGuards,
  NotFoundException, ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/moderation')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class ModerationController {
  constructor(private prisma: PrismaService) {}

  @Get('dashboard')
  async dashboard(@CurrentUser() user: JwtUser) {
    const schoolId = user.role === 'SUPER_ADMIN' ? undefined : user.schoolId;
    const baseWhere = schoolId ? { schoolId } : {};

    const [total, pending, escalated, resolved, dismissed] = await Promise.all([
      this.prisma.reportedPost.count({ where: baseWhere }),
      this.prisma.reportedPost.count({ where: { ...baseWhere, status: 'PENDING' } }),
      this.prisma.reportedPost.count({ where: { ...baseWhere, status: 'ESCALATED' } }),
      this.prisma.reportedPost.count({ where: { ...baseWhere, status: 'ACTION_TAKEN' } }),
      this.prisma.reportedPost.count({ where: { ...baseWhere, status: 'DISMISSED' } }),
    ]);

    return { total, pending, escalated, resolved, dismissed, underReview: 0 };
  }

  @Get('reports')
  async reports(
    @CurrentUser() user: JwtUser,
    @Query('status') status?: string,
  ) {
    const where: any = {};
    if (user.role !== 'SUPER_ADMIN') where.schoolId = user.schoolId;
    if (status) where.status = status;

    const items = await this.prisma.reportedPost.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: 100,
      include: {
        post: {
          select: {
            id: true, content: true, status: true,
            author: { select: { id: true, name: true, email: true, role: true } },
          },
        },
        reporter: { select: { id: true, name: true, role: true } },
      },
    });

    return { items };
  }

  @Get('reports/:id')
  async report(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    const report = await this.prisma.reportedPost.findUnique({
      where: { id },
      include: {
        post: {
          include: {
            author: { select: { id: true, name: true, email: true, role: true } },
          },
        },
      },
    });

    if (!report) throw new NotFoundException('Report not found');
    if (user.role !== 'SUPER_ADMIN' && report.schoolId !== user.schoolId) {
      throw new ForbiddenException('Not your school');
    }

    return { report };
  }

  @Put('reports/:id/action')
  async takeAction(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { action: string; note?: string },
  ) {
    const report = await this.prisma.reportedPost.findUnique({ where: { id } });
    if (!report) throw new NotFoundException('Report not found');

    const newStatus = ['ESCALATE'].includes(body.action) ? 'ESCALATED'
      : ['DISMISS'].includes(body.action) ? 'DISMISSED' : 'ACTION_TAKEN';

    return this.prisma.reportedPost.update({
      where: { id },
      data: {
        status: newStatus,
        resolvedBy: user.id,
        resolvedAt: new Date(),
      },
    });
  }
}
