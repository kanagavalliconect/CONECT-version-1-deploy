import {
  Controller,
  Get,
  Post,
  Delete,
  Param,
  Body,
  Query,
  UseGuards,
  NotFoundException,
  ForbiddenException,
  InternalServerErrorException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/super-moderation')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN')
export class SuperAdminModerationController {
  constructor(private prisma: PrismaService) {}

  // ── List all posts ──
  @Get('all-posts')
  async allPosts(
    @Query('search') search?: string,
    @Query('schoolId') schoolId?: string,
    @Query('status') status?: string,
    @Query('page') page = '1',
    @Query('limit') limit = '20',
  ) {
    try {
      const where: any = {};
      if (schoolId) where.schoolId = schoolId;
      if (status) where.status = status;
      if (search) {
        where.OR = [
          { content: { contains: search, mode: 'insensitive' } },
          { title: { contains: search, mode: 'insensitive' } },
          { author: { name: { contains: search, mode: 'insensitive' } } },
        ];
      }

      const pageNum = parseInt(page, 10) || 1;
      const limitNum = parseInt(limit, 10) || 20;

      const [items, total] = await Promise.all([
        this.prisma.post.findMany({
          where,
          include: {
            author: {
              select: {
                id: true,
                name: true,
                email: true,
                role: true,
                avatarUrl: true,
                status: true,
              },
            },
            school: { select: { id: true, name: true, code: true } },
          },
          orderBy: { createdAt: 'desc' },
          skip: (pageNum - 1) * limitNum,
          take: limitNum,
        }),
        this.prisma.post.count({ where }),
      ]);

      return { total, page: pageNum, limit: limitNum, items };
    } catch (e: any) {
      console.error('allPosts error:', e);
      throw new InternalServerErrorException(e.message);
    }
  }

  // ── Remove a post ──
  @Delete('posts/:id')
  async removePost(
    @CurrentUser() user: JwtUser,
    @Param('id') postId: string,
    @Body() body?: { reason?: string },
  ) {
    const post = await this.prisma.post.findUnique({ where: { id: postId } });
    if (!post) throw new NotFoundException('Post not found');

    await this.prisma.post.update({
      where: { id: postId },
      data: { status: 'REMOVED' },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'post.removed_by_super_admin',
        targetType: 'Post',
        targetId: postId,
        metadata: {
          reason: body?.reason ?? 'No reason provided',
          schoolId: post.schoolId,
          authorId: post.authorId,
        },
      },
    });

    return { success: true, status: 'REMOVED' };
  }

  // ── Restore a post ──
  @Post('posts/:id/restore')
  async restorePost(
    @CurrentUser() user: JwtUser,
    @Param('id') postId: string,
  ) {
    const post = await this.prisma.post.findUnique({ where: { id: postId } });
    if (!post) throw new NotFoundException('Post not found');

    await this.prisma.post.update({
      where: { id: postId },
      data: { status: 'PUBLISHED' },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'post.restored_by_super_admin',
        targetType: 'Post',
        targetId: postId,
      },
    });

    return { success: true, status: 'PUBLISHED' };
  }

  // ── Block a user ──
  @Post('users/:userId/block')
  async blockUser(
    @CurrentUser() actor: JwtUser,
    @Param('userId') userId: string,
    @Body() body: { reason?: string },
  ) {
    if (userId === actor.id) {
      throw new ForbiddenException('You cannot block yourself');
    }

    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new NotFoundException('User not found');
    if (user.role === 'SUPER_ADMIN') {
      throw new ForbiddenException('Cannot block another Super Admin');
    }

    await this.prisma.user.update({
      where: { id: userId },
      data: {
        status: 'BLOCKED',
        refreshToken: null,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'user.blocked',
        targetType: 'User',
        targetId: userId,
        metadata: {
          reason: body.reason ?? 'No reason provided',
          email: user.email,
          role: user.role,
        },
      },
    });

    return { success: true, status: 'BLOCKED' };
  }

  // ── Unblock a user ──
  @Post('users/:userId/unblock')
  async unblockUser(
    @CurrentUser() actor: JwtUser,
    @Param('userId') userId: string,
  ) {
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new NotFoundException('User not found');

    await this.prisma.user.update({
      where: { id: userId },
      data: { status: 'ACTIVE' },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: actor.id,
        action: 'user.unblocked',
        targetType: 'User',
        targetId: userId,
      },
    });

    return { success: true, status: 'ACTIVE' };
  }

  // ── Blocked users list ──
  @Get('blocked-users')
  async blockedUsers() {
    return this.prisma.user.findMany({
      where: { status: 'BLOCKED' },
      select: {
        id: true,
        name: true,
        email: true,
        role: true,
        avatarUrl: true,
        createdAt: true,
        school: { select: { name: true, code: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  // ── Moderation stats (used by dashboard) ──
  @Get('stats')
  async stats() {
    try {
      const [totalReports, escalated, activeRestrictions, pendingAppeals] =
        await Promise.all([
          this.prisma.reportedPost.count(),
          this.prisma.reportedPost.count({ where: { status: 'ESCALATED' } }),
          this.prisma.user.count({ where: { status: 'BLOCKED' } }),
          Promise.resolve(0), // Placeholder — no Appeal model yet
        ]);
      return { totalReports, escalated, activeRestrictions, pendingAppeals };
    } catch (e: any) {
      console.error('moderation stats error:', e);
      // Return zeros so the dashboard doesn't crash
      return {
        totalReports: 0,
        escalated: 0,
        activeRestrictions: 0,
        pendingAppeals: 0,
      };
    }
  }
}