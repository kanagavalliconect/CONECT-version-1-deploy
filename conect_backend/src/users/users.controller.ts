import {
  Controller, Post, Body, UseGuards, BadRequestException,
  Get, Param, Patch, Delete, Query, Put,
} from '@nestjs/common';
import * as bcrypt from 'bcrypt';
import { JwtAuthGuard } from '../common/guards/jwt-auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { Roles } from '../common/decorators/roles.decorator';
import { PrismaService } from '../database/prisma.service';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { JwtUser } from '../common/interfaces/jwt-user.interface';

@Controller('users')
@UseGuards(JwtAuthGuard, RolesGuard)
export class UsersController {
  constructor(private prisma: PrismaService) {}

  // ═══════════════════════════════════════════════════════════
  // MANAGER MANAGEMENT
  // ═══════════════════════════════════════════════════════════
    // ═══════════════════════════════════════════════════════════
  // BULK STATUS UPDATE (activate/deactivate multiple managers)
  // ═══════════════════════════════════════════════════════════
  @Patch('managers/bulk-status')
  @Roles('SUPER_ADMIN')
  async bulkUpdateStatus(
    @CurrentUser() actor: JwtUser,
    @Body() body: { ids: string[]; status: string },
  ) {
    if (!body.ids?.length) throw new BadRequestException('No managers selected');

    await this.prisma.user.updateMany({
      where: { id: { in: body.ids }, role: 'ADMIN' },
      data: { status: body.status },
    });

    for (const id of body.ids) {
      await this.prisma.managerActivity.create({
        data: {
          userId: id,
          action: 'STATUS_CHANGED',
          details: `Bulk status update to ${body.status}`,
          performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
        },
      });
    }

    return { message: 'Bulk update successful', count: body.ids.length };
  }

  // ═══════════════════════════════════════════════════════════
  // EXPORT MANAGERS AS CSV
  // ═══════════════════════════════════════════════════════════
  @Get('managers/export/csv')
  @Roles('SUPER_ADMIN')
  async exportManagersCsv() {
    const managers = await this.prisma.user.findMany({
      where: { role: 'ADMIN' },
      include: {
        school: { select: { name: true, code: true, institutionType: true } },
      },
      orderBy: { createdAt: 'desc' },
    });

    const header = 'ID,Name,Email,Phone,Status,School,School Code,Institution Type,Created\n';
    const rows = managers.map((m) => [
      m.id,
      `"${m.name}"`,
      m.email,
      m.phone || '',
      m.status || 'ACTIVE',
      `"${m.school?.name || ''}"`,
      m.school?.code || '',
      m.school?.institutionType || '',
      m.createdAt.toISOString(),
    ].join(',')).join('\n');

    return { csv: header + rows, count: managers.length };
  }

  @Get('managers')
  @Roles('SUPER_ADMIN')
  async listManagers(
    @Query('search') search?: string,
    @Query('status') status?: string,
    @Query('type') type?: string,
  ) {
    const where: any = { role: 'ADMIN' };
    if (status) where.status = status;
    if (search) {
      where.OR = [
        { name: { contains: search, mode: 'insensitive' } },
        { email: { contains: search, mode: 'insensitive' } },
      ];
    }

    const managers = await this.prisma.user.findMany({
      where,
      select: {
        id: true,
        name: true,
        email: true,
        phone: true,
        avatarUrl: true,
        role: true,
        createdAt: true,
        schoolId: true,
        school: {
          select: {
            id: true, name: true, code: true, type: true,
            institutionType: true, status: true,
          },
        },
        managerAssignments: {
          where: { status: 'ACTIVE' },
          select: { id: true, assignedAt: true, schoolId: true },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    return { managers, total: managers.length };
  }

  @Get('managers/stats')
  @Roles('SUPER_ADMIN')
  async managerStats() {
    const total = await this.prisma.user.count({ where: { role: 'ADMIN' } });
    const assigned = await this.prisma.user.count({
      where: { role: 'ADMIN', managerAssignments: { some: { status: 'ACTIVE' } } },
    });
    const unassigned = total - assigned;

    const byType = await this.prisma.managerAssignment.groupBy({
      by: ['schoolId'],
      where: { status: 'ACTIVE' },
    });

    return {
      total,
      assigned,
      unassigned,
      active: assigned,
      inactive: unassigned,
    };
  }

  @Get('managers/:id')
  @Roles('SUPER_ADMIN')
  async getManager(@Param('id') id: string) {
    const manager = await this.prisma.user.findFirst({
      where: { id, role: 'ADMIN' },
      include: {
        school: true,
        managerAssignments: {
          orderBy: { assignedAt: 'desc' },
          include: { school: { select: { id: true, name: true, code: true } } },
        },
        managerPermissions: true,
        managerActivities: {
          orderBy: { createdAt: 'desc' },
          take: 50,
        },
      },
    });
    if (!manager) throw new BadRequestException('Manager not found');
    return manager;
  }

  @Post('manager')
  @Roles('SUPER_ADMIN')
  async createManager(
    @CurrentUser() actor: JwtUser,
    @Body()
    body: {
      name: string;
      email: string;
      password?: string;
      schoolId: string;
    },
  ) {
    const existing = await this.prisma.user.findUnique({
      where: { email: body.email },
    });
    if (existing) throw new BadRequestException('Email already in use');

    const hashedPassword = await bcrypt.hash(body.password || 'changeme123', 10);

    const user = await this.prisma.user.create({
      data: {
        name: body.name,
        email: body.email,
        password: hashedPassword,
        role: 'ADMIN',
        schoolId: body.schoolId,
      },
      select: { id: true, name: true, email: true, role: true, schoolId: true },
    });

    await this.prisma.managerAssignment.create({
      data: {
        userId: user.id,
        schoolId: body.schoolId,
        assignedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
        status: 'ACTIVE',
      },
    });

    await this.prisma.managerActivity.create({
      data: {
        userId: user.id,
        action: 'MANAGER_CREATED',
        details: `Created by Super Admin and assigned to school ${body.schoolId}`,
        performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
      },
    });

    return { message: 'Manager created successfully', user };
  }

  @Put('managers/:id')
  @Roles('SUPER_ADMIN')
  async updateManager(
    @CurrentUser() actor: JwtUser,
    @Param('id') id: string,
    @Body() body: { name?: string; email?: string; phone?: string },
  ) {
    const updated = await this.prisma.user.update({
      where: { id },
      data: {
        ...(body.name && { name: body.name }),
        ...(body.email && { email: body.email }),
        ...(body.phone && { phone: body.phone }),
      },
      select: { id: true, name: true, email: true, phone: true },
    });

    await this.prisma.managerActivity.create({
      data: {
        userId: id,
        action: 'MANAGER_UPDATED',
        details: 'Profile details updated',
        performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
      },
    });

    return updated;
  }

  @Post('managers/:id/assign')
  @Roles('SUPER_ADMIN')
  async assignManager(
    @CurrentUser() actor: JwtUser,
    @Param('id') userId: string,
    @Body() body: { schoolId: string; reason?: string },
  ) {
    // End current assignments
    await this.prisma.managerAssignment.updateMany({
      where: { userId, status: 'ACTIVE' },
      data: {
        status: 'ENDED',
        endedAt: new Date(),
        endedReason: body.reason || 'Reassigned',
      },
    });

    // Create new assignment
    const assignment = await this.prisma.managerAssignment.create({
      data: {
        userId,
        schoolId: body.schoolId,
        assignedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
        status: 'ACTIVE',
      },
    });

    // Update user's schoolId
    await this.prisma.user.update({
      where: { id: userId },
      data: { schoolId: body.schoolId },
    });

    await this.prisma.managerActivity.create({
      data: {
        userId,
        action: 'INSTITUTION_ASSIGNED',
        details: `Assigned to school ${body.schoolId}`,
        performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
      },
    });

    return { message: 'Manager assigned successfully', assignment };
  }

  @Get('managers/:id/permissions')
  @Roles('SUPER_ADMIN')
  async getPermissions(@Param('id') userId: string) {
    const permissions = await this.prisma.managerPermission.findMany({
      where: { userId },
    });
    return permissions;
  }

  @Put('managers/:id/permissions')
  @Roles('SUPER_ADMIN')
  async updatePermissions(
    @CurrentUser() actor: JwtUser,
    @Param('id') userId: string,
    @Body() body: { permissions: { moduleKey: string; enabled: boolean }[] },
  ) {
    for (const p of body.permissions) {
      await this.prisma.managerPermission.upsert({
        where: { userId_moduleKey: { userId, moduleKey: p.moduleKey } },
        update: { enabled: p.enabled, updatedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id },
        create: {
          userId,
          moduleKey: p.moduleKey,
          enabled: p.enabled,
          updatedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
        },
      });
    }

    await this.prisma.managerActivity.create({
      data: {
        userId,
        action: 'PERMISSIONS_UPDATED',
        details: `Updated ${body.permissions.length} permission(s)`,
        performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
      },
    });

    return { message: 'Permissions updated', count: body.permissions.length };
  }

  @Patch('managers/:id/status')
  @Roles('SUPER_ADMIN')
  async updateStatus(
    @CurrentUser() actor: JwtUser,
    @Param('id') userId: string,
    @Body() body: { status: string },
  ) {
    const user = await this.prisma.user.update({
      where: { id: userId },
      data: { status: body.status },
      select: { id: true, name: true, status: true },
    });

    await this.prisma.managerActivity.create({
      data: {
        userId,
        action: 'STATUS_CHANGED',
        details: `Status changed to ${body.status}`,
        performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
      },
    });

    return user;
  }

  @Get('managers/:id/activity')
  @Roles('SUPER_ADMIN')
  async getActivity(@Param('id') userId: string) {
    return this.prisma.managerActivity.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
  }

  @Delete('managers/:id')
  @Roles('SUPER_ADMIN')
  async deleteManager(
    @CurrentUser() actor: JwtUser,
    @Param('id') userId: string,
  ) {
    await this.prisma.managerActivity.create({
      data: {
        userId,
        action: 'MANAGER_DELETED',
        details: 'Manager account removed by Super Admin',
        performedBy: (actor as any).userId ?? (actor as any).sub ?? (actor as any).id,
      },
    });

    await this.prisma.managerAssignment.updateMany({
      where: { userId },
      data: { status: 'ENDED', endedAt: new Date(), endedReason: 'Manager deleted' },
    });

    return { message: 'Manager deactivated. History preserved.' };
  }

    // ═══════════════════════════════════════════════════════════
  // STANDALONE: All Assignments
  // ═══════════════════════════════════════════════════════════
  @Get('managers/assignments/all')
  @Roles('SUPER_ADMIN')
  async allAssignments() {
    const assignments = await this.prisma.managerAssignment.findMany({
      include: {
        user: { select: { id: true, name: true, email: true } },
        school: { select: { id: true, name: true, code: true, institutionType: true, type: true } },
      },
      orderBy: { assignedAt: 'desc' },
    });

    const schools = await this.prisma.school.findMany({
      where: { status: 'ACTIVE' },
      select: {
        id: true, name: true, code: true, institutionType: true, type: true,
        managerAssignments: {
          where: { status: 'ACTIVE' },
          include: { user: { select: { id: true, name: true, email: true } } },
        },
      },
    });

    const unassignedSchools = schools.filter((s) => s.managerAssignments.length === 0);

    return { assignments, schools, unassignedSchools };
  }

    // ═══════════════════════════════════════════════════════════
  // RESET USER PASSWORD (Admin can reset for their school)
  // ═══════════════════════════════════════════════════════════
  @Post(':id/reset-password')
  @Roles('ADMIN', 'SUPER_ADMIN')
  async resetUserPassword(
    @CurrentUser() actor: JwtUser,
    @Param('id') userId: string,
    @Body() body: { newPassword: string },
  ) {
    if (!body.newPassword || body.newPassword.length < 6) {
      throw new BadRequestException('Password must be at least 6 characters');
    }
    

    const targetUser = await this.prisma.user.findUnique({
      where: { id: userId },
    });

    if (!targetUser) throw new BadRequestException('User not found');

    if (
  actor.role === 'SUPER_ADMIN' &&
  !['ADMIN', 'COLLEGE_ADMIN'].includes(targetUser.role)
) {
  throw new BadRequestException(
    'Super Admin can reset passwords only for institution admins',
  );
}


    // Security: Admin can only reset passwords for users in their own school
    if (actor.role === 'ADMIN' && targetUser.schoolId !== actor.schoolId) {
      throw new BadRequestException('You can only reset passwords for your own school');
    }

    const hashed = await bcrypt.hash(body.newPassword, 10);

    await this.prisma.user.update({
      where: { id: userId },
      data: {
        password: hashed,
        refreshToken: null, // Force logout on all devices
      },
    });

    return { success: true, message: 'Password updated successfully' };
  }

  // ═══════════════════════════════════════════════════════════
  // STANDALONE: All Manager Permissions Overview
  // ═══════════════════════════════════════════════════════════
  @Get('managers/permissions/all')
  @Roles('SUPER_ADMIN')
  async allPermissions() {
    const managers = await this.prisma.user.findMany({
      where: { role: 'ADMIN' },
      select: {
        id: true, name: true, email: true,
        school: { select: { name: true } },
        managerPermissions: { select: { moduleKey: true, enabled: true } },
      },
      orderBy: { name: 'asc' },
    });
    return { managers };
  }

    @Get('managers/available-schools')
  @Roles('SUPER_ADMIN')
  async availableSchools() {
    const schools = await this.prisma.school.findMany({
      orderBy: { name: 'asc' },
    });
    return schools.map((s) => ({
      id: s.id,
      name: s.name,
      code: s.code,
      type: s.type,
      institutionType: s.institutionType,
      status: s.status,
    }));
  }




}







