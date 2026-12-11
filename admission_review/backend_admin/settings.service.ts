import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class SettingsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  async getInstitution(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const school = await this.prisma.school.findUnique({
      where: { id: schoolId },
    });
    if (!school) throw new NotFoundException('School not found');
    return school;
  }

  async updateInstitution(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const school = await this.prisma.school.findUnique({ where: { id: schoolId } });
    if (!school) throw new NotFoundException('School not found');

    const updated = await this.prisma.school.update({
      where: { id: schoolId },
      data: {
        ...(body.name && { name: body.name }),
        ...(body.type && { type: body.type }),
        ...(body.board !== undefined && { board: body.board }),
        ...(body.establishedYear !== undefined && { establishedYear: body.establishedYear }),
        ...(body.logoUrl !== undefined && { logoUrl: body.logoUrl }),
        ...(body.description !== undefined && { description: body.description }),
        ...(body.website !== undefined && { website: body.website }),
        ...(body.email !== undefined && { email: body.email }),
        ...(body.phone !== undefined && { phone: body.phone }),
        ...(body.altPhone !== undefined && { altPhone: body.altPhone }),
        ...(body.addressLine1 !== undefined && { addressLine1: body.addressLine1 }),
        ...(body.addressLine2 !== undefined && { addressLine2: body.addressLine2 }),
        ...(body.city !== undefined && { city: body.city }),
        ...(body.district !== undefined && { district: body.district }),
        ...(body.state !== undefined && { state: body.state }),
        ...(body.country !== undefined && { country: body.country }),
        ...(body.pincode !== undefined && { pincode: body.pincode }),
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'school.updated',
        targetType: 'School',
        targetId: schoolId,
      },
    });
    return updated;
  }

  async updateAcademicYear(
    user: JwtUser,
    body: {
      academicYear?: string;
      sessionStartDate?: string;
      sessionEndDate?: string;
      workingDays?: string[];
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const updated = await this.prisma.school.update({
      where: { id: schoolId },
      data: {
        ...(body.academicYear && { academicYear: body.academicYear }),
        ...(body.sessionStartDate && { sessionStartDate: new Date(body.sessionStartDate) }),
        ...(body.sessionEndDate && { sessionEndDate: new Date(body.sessionEndDate) }),
        ...(body.workingDays && { workingDays: body.workingDays }),
      },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'school.academic_year_updated',
        targetType: 'School',
        targetId: schoolId,
        metadata: { academicYear: body.academicYear },
      },
    });
    return {
      academicYear: updated.academicYear,
      sessionStartDate: updated.sessionStartDate?.toISOString() ?? null,
      sessionEndDate: updated.sessionEndDate?.toISOString() ?? null,
      workingDays: updated.workingDays,
    };
  }

  async listUsers(
    user: JwtUser,
    opts: { search?: string; role?: string },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId };
    if (opts.role) where.role = opts.role;
    if (opts.search) {
      where.OR = [
        { name: { contains: opts.search, mode: 'insensitive' } },
        { email: { contains: opts.search, mode: 'insensitive' } },
      ];
    }
    const users = await this.prisma.user.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: 200,
    });
    return users.map((u) => ({
      id: u.id,
      name: u.name,
      email: u.email,
      role: u.role,
      avatarUrl: u.avatarUrl,
      active: !!u.refreshToken && u.refreshToken !== 'DEACTIVATED',
      createdAt: u.createdAt.toISOString(),
    }));
  }

  async updateUserRole(user: JwtUser, id: string, role: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const target = await this.prisma.user.findFirst({
      where: { id, schoolId },
    });
    if (!target) throw new NotFoundException('User not found');
    if (target.role === 'SUPER_ADMIN') {
      throw new ConflictException('Cannot modify super admin');
    }
    if (role === 'SUPER_ADMIN') {
      throw new ConflictException('Cannot grant super admin');
    }
    const updated = await this.prisma.user.update({
      where: { id },
      data: { role: role as any },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'user.role_changed',
        targetType: 'User',
        targetId: id,
        metadata: { from: target.role, to: role },
      },
    });
    return { id: updated.id, role: updated.role };
  }

  async deactivateUser(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const target = await this.prisma.user.findFirst({ where: { id, schoolId } });
    if (!target) throw new NotFoundException('User not found');
    if (target.id === user.id) {
      throw new ConflictException('Cannot deactivate yourself');
    }
    await this.prisma.user.update({
      where: { id },
      data: { refreshToken: 'DEACTIVATED' },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'user.deactivated',
        targetType: 'User',
        targetId: id,
      },
    });
    return { success: true };
  }

  async activateUser(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const target = await this.prisma.user.findFirst({ where: { id, schoolId } });
    if (!target) throw new NotFoundException('User not found');
    await this.prisma.user.update({
      where: { id },
      data: { refreshToken: null },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'user.activated',
        targetType: 'User',
        targetId: id,
      },
    });
    return { success: true };
  }

  async auditLog(user: JwtUser, page: number, limit: number) {
    const { schoolId } = this.schoolScope.scope(user);

    // Get user IDs of this school so audit log only shows activity related to this institution
    const schoolUsers = await this.prisma.user.findMany({
      where: { schoolId },
      select: { id: true },
    });
    const userIds = schoolUsers.map((u) => u.id);

    const where = {
      OR: [
        { actorId: { in: userIds } },
        { targetType: 'School', targetId: schoolId },
      ],
    };

    const [items, total] = await Promise.all([
      this.prisma.auditLog.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.auditLog.count({ where }),
    ]);

    // Enrich with actor names
    const actorIds = [...new Set(items.map((i) => i.actorId))];
    const actors = await this.prisma.user.findMany({
      where: { id: { in: actorIds } },
      select: { id: true, name: true, role: true },
    });
    const actorMap = new Map(actors.map((a) => [a.id, a]));

    return {
      total,
      page,
      limit,
      items: items.map((i) => ({
        id: i.id,
        action: i.action,
        targetType: i.targetType,
        targetId: i.targetId,
        metadata: i.metadata,
        createdAt: i.createdAt.toISOString(),
        actorName: actorMap.get(i.actorId)?.name ?? 'Unknown',
        actorRole: actorMap.get(i.actorId)?.role ?? '',
      })),
    };
  }

  // ── Notification preferences — stored in AuditLog metadata (small MVP)
  async getNotificationPreferences(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    // Store preference in a single AuditLog record keyed by school
    const record = await this.prisma.auditLog.findFirst({
      where: {
        targetType: 'School',
        targetId: schoolId,
        action: 'settings.notification_preferences',
      },
      orderBy: { createdAt: 'desc' },
    });
    const defaults = {
      attendanceAlerts: true,
      feeReminders: true,
      examResults: true,
      announcements: true,
      weeklyDigest: false,
    };
    if (!record || !record.metadata) return defaults;
    return { ...defaults, ...(record.metadata as any) };
  }

  // 1. Get global platform settings
async getPlatformSettings() {
  return this.prisma.platformSettings.findFirst();
}

// 2. Update global settings
async updatePlatformSettings(data: any) {
  return this.prisma.platformSettings.upsert({
    where: { id: 'global' }, // Use a singleton record
    update: data,
    create: { id: 'global', ...data },
  });
}

  async updateNotificationPreferences(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'settings.notification_preferences',
        targetType: 'School',
        targetId: schoolId,
        metadata: body,
      },
    });
    return body;
  }
}