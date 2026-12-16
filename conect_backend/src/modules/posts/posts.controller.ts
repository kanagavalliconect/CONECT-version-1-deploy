import {
  Controller,
  Get,
  Post,
  Body,
  Param,
  Query,
  UseGuards,
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { r2Storage } from '../feeds/r2-storage.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('posts')
@UseGuards(JwtAuthGuard)
export class PostsController {
  constructor(private prisma: PrismaService) {}

  // ═══════════════════════════════════════════════════
  // GLOBAL FEED — everyone sees everyone's posts
  // ═══════════════════════════════════════════════════
  
    @Get()
  async getFeed(
    @CurrentUser() user: JwtUser,
    @Query('category') category?: string,
  ) {
    const categoryFilter: any = {};
    if (category && category !== 'all') {
      categoryFilter.category = category;
    }

    // Role-based filters for platform-wide posts
    const roleMatch: string[] = ['ALL'];
    if (user.role === 'STUDENT') roleMatch.push('STUDENTS');
    if (user.role === 'TEACHER') roleMatch.push('TEACHERS');
    if (user.role === 'PARENT') roleMatch.push('PARENTS');
    if (user.role === 'ADMIN') roleMatch.push('ADMINS');
    if (user.role === 'PUBLIC') roleMatch.push('PUBLIC');

        const where: any = {
      AND: [
        categoryFilter,
        // Hide REMOVED / TEMP_HIDDEN posts (except for Super Admin)
        user.role === 'SUPER_ADMIN'
          ? {}
          : { NOT: { status: { in: ['REMOVED', 'TEMP_HIDDEN'] } } },
        // Hide posts from blocked users
        { author: { status: { not: 'BLOCKED' } } },
        // Visibility rules: institution posts + role-scoped platform posts
        {
          OR: [
            {
              AND: [
                { audience: 'INSTITUTION' },
                { schoolId: user.schoolId },
              ],
            },
            {
              AND: [
                { audience: { in: ['PUBLIC', 'PLATFORM'] } },
                {
                  OR: [
                    { targetAudience: null },
                    { targetAudience: { in: roleMatch } },
                  ],
                },
              ],
            },
          ],
        },
      ],
    };

    

    return this.prisma.post.findMany({
      where,
      include: {
        author: {
          select: { id: true, name: true, avatarUrl: true, role: true },
        },
        school: { select: { id: true, name: true, code: true } },
        reactions: { select: { id: true, type: true, userId: true } },
        comments: {
          select: { id: true, content: true, authorId: true, createdAt: true },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
  }
  

  // ═══════════════════════════════════════════════════
  // CREATE POST (with target school + audience)
  // ═══════════════════════════════════════════════════
    @Post()
  async createPost(
    @CurrentUser() user: JwtUser,
    @Body()
    body: {
      content: string;
      category?: string;
      title?: string;
      hashtags?: string;
      mediaUrl?: string;
      targetSchoolId?: string;      // for institution-specific posts
      targetAudience?: string;      // 'ALL' | 'STUDENTS' | 'TEACHERS' | 'PARENTS' | 'ADMINS' | 'PUBLIC'
      audience?: string;            // 'INSTITUTION' | 'PUBLIC' | 'PLATFORM'
    },
  ) {
    if (!body.content?.trim()) {
      throw new BadRequestException('Content is required');
    }

    if (user.status === 'BLOCKED') {
      throw new ForbiddenException('Your account is blocked');
    }

    const mediaUrl = body.mediaUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.mediaUrl, user.id, 'feeds', 'post-media')
      : body.mediaUrl;

    let targetSchoolId = user.schoolId;
    let isPlatformWide = false;

    if (user.role === 'SUPER_ADMIN') {
      // If no targetSchoolId, it's a platform-wide post
      if (body.targetSchoolId) {
        targetSchoolId = body.targetSchoolId;
      } else if (body.targetAudience || body.audience === 'PUBLIC' || body.audience === 'PLATFORM') {
        isPlatformWide = true;
      } else {
        targetSchoolId = user.schoolId;
      }
    } else if (body.targetSchoolId && body.targetSchoolId !== user.schoolId) {
      throw new ForbiddenException('Only Super Admin can post to other schools');
    }

    return this.prisma.post.create({
      data: {
        authorId: user.id,
        schoolId: targetSchoolId,
        content: body.content.trim(),
        category: body.category ?? 'ALL',
        title: body.title ?? null,
        hashtags: body.hashtags ?? null,
        mediaUrl: mediaUrl ?? null,
        audience: isPlatformWide
            ? (body.audience ?? 'PLATFORM')
            : (body.audience ?? 'INSTITUTION'),
        targetAudience: body.targetAudience ?? (isPlatformWide ? 'ALL' : null),
      },
       include: { 

        author: { select: { id: true, name: true, avatarUrl: true, role: true } },
      },
    });
  }

  

  // ═══════════════════════════════════════════════════
  // REPORT POST
  // ═══════════════════════════════════════════════════
  @Post(':id/report')
  async reportPost(
    @CurrentUser() user: JwtUser,
    @Param('id') postId: string,
    @Body() body: { reason: string; details?: string },
  ) {
    if (!body.reason) throw new BadRequestException('Reason is required');

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true, schoolId: true, authorId: true },
    });
    if (!post) throw new NotFoundException('Post not found');

    if (user.role !== 'SUPER_ADMIN' && post.schoolId !== user.schoolId) {
      throw new ForbiddenException('You cannot report posts outside your institution');
    }

    if (post.authorId === user.id) {
      throw new ForbiddenException('You cannot report your own post');
    }

    const existing = await this.prisma.reportedPost.findFirst({
      where: { postId, reporterId: user.id },
    });
    if (existing) {
      return {
        success: true,
        referenceId: existing.referenceId,
        message: 'You have already reported this post',
        alreadyReported: true,
      };
    }

    const report = await this.prisma.$transaction(async (tx) => {
      const r = await tx.reportedPost.create({
        data: {
          postId,
          schoolId: post.schoolId,
          reporterId: user.id,
          reason: body.reason,
          details: body.details ?? null,
          status: 'PENDING',
        },
      });

      await tx.post.update({
        where: { id: postId },
        data: { reportCount: { increment: 1 } },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'post.reported',
          targetType: 'Post',
          targetId: postId,
          metadata: { reason: body.reason, reportId: r.id, referenceId: r.referenceId },
        },
      });

      return r;
    });

    return {
      success: true,
      referenceId: report.referenceId,
      message: 'Report submitted successfully',
      alreadyReported: false,
    };
  }

  // ═══════════════════════════════════════════════════
  // CLAP / REACT TO POST
  // ═══════════════════════════════════════════════════
  @Post(':id/clap')
  async clapPost(
    @CurrentUser() user: JwtUser,
    @Param('id') postId: string,
  ) {
    const existing = await this.prisma.reaction.findUnique({
      where: { postId_userId: { postId, userId: user.id } },
    });

    if (existing) {
      await this.prisma.reaction.delete({ where: { id: existing.id } });
      await this.prisma.post.update({
        where: { id: postId },
        data: { claps: { decrement: 1 } },
      });
    } else {
      await this.prisma.reaction.create({
        data: { postId, userId: user.id, type: 'LIKE' },
      });
      await this.prisma.post.update({
        where: { id: postId },
        data: { claps: { increment: 1 } },
      });
    }

    return { success: true };
  }
}
