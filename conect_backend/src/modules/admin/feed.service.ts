import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class FeedAdminService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
    private notifications: NotificationsService,
  ) {}

    async dashboard(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const [
      totalPosts,
      publishedPosts,
      totalComments,
      pendingReports,
      totalReactions,
    ] = await Promise.all([
      this.prisma.post.count({ where: { schoolId } }),
      this.prisma.post.count({ where: { schoolId, status: 'PUBLISHED' } }),
      this.prisma.comment.count({ where: { post: { schoolId } } }),
      this.prisma.reportedPost.count({ where: { schoolId, status: 'PENDING' } }),
      this.prisma.reaction.count({ where: { post: { schoolId } } }),
    ]);

    const recent = await this.prisma.post.findMany({
      where: { schoolId },
      orderBy: { createdAt: 'desc' },
      take: 5,
      include: {
        author: { select: { name: true, role: true } },
      },
    });

    return {
      stats: {
        totalPosts,
        publishedPosts,
        totalComments,
        pendingReports,
        totalReactions,
      },
      recent: recent.map((p) => ({
        id: p.id,
        title: p.title,
        content: p.content.substring(0, 80),
        category: p.category,
        status: p.status,
        authorName: p.author.name,
        authorRole: p.author.role,
        createdAt: p.createdAt.toISOString(),
      })),
    };
  }

    async dashboardPlatform(user: JwtUser) {
    // No schoolId filter — every post across every school
    const [
      totalPosts,
      publishedPosts,
      totalComments,
      pendingReports,
      totalReactions,
    ] = await Promise.all([
      this.prisma.post.count(),
      this.prisma.post.count({ where: { status: 'PUBLISHED' } }),
      this.prisma.comment.count(),
      this.prisma.reportedPost.count({ where: { status: 'PENDING' } }),
      this.prisma.reaction.count(),
    ]);

    const recent = await this.prisma.post.findMany({
      orderBy: { createdAt: 'desc' },
      take: 10,
      include: {
        author: { select: { name: true, role: true } },
        school: { select: { name: true, code: true } },
      },
    });

    return {
      stats: {
        totalPosts,
        publishedPosts,
        totalComments,
        pendingReports,
        totalReactions,
      },
      recent: recent.map((p) => ({
        id: p.id,
        title: p.title,
        content: p.content.substring(0, 80),
        category: p.category,
        status: p.status,
        authorName: p.author.name,
        authorRole: p.author.role,
        schoolName: p.school.name,
        createdAt: p.createdAt.toISOString(),
      })),
    };
  }

    async getSavedPosts(user: JwtUser) {
    // Super Admin sees all saved posts platform-wide
    // If you only want the count, you can change this to `this.prisma.savedPost.count()`
    const saved = await this.prisma.savedPost.findMany({
      orderBy: { createdAt: 'desc' },
      take: 100,
      include: {
        post: {
          include: {
            author: { select: { name: true, role: true } },
            school: { select: { name: true } },
          },
        },
        user: { select: { name: true, role: true } },
      },
    });

    return saved.map((s) => ({
      id: s.id,
      savedAt: s.createdAt.toISOString(),
      savedBy: s.user.name,
      savedByRole: s.user.role,
      post: {
        id: s.post.id,
        title: s.post.title,
        content: s.post.content.substring(0, 100),
        category: s.post.category,
        authorName: s.post.author.name,
        schoolName: s.post.school.name,
        reactionsCount: s.post.claps, // or query reactions count if needed
      },
    }));
  }
  

  

  async posts(
    user: JwtUser,
    opts: {
      search?: string;
      category?: string;
      status?: string;
      page: number;
      limit: number;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId };
    if (opts.status) where.status = opts.status;
    if (opts.category && opts.category !== 'ALL') where.category = opts.category;
    if (opts.search) {
      where.OR = [
        { title: { contains: opts.search, mode: 'insensitive' } },
        { content: { contains: opts.search, mode: 'insensitive' } },
        { author: { name: { contains: opts.search, mode: 'insensitive' } } },
      ];
    }

    const [items, total] = await Promise.all([
      this.prisma.post.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (opts.page - 1) * opts.limit,
        take: opts.limit,
        include: {
          author: { select: { name: true, role: true, avatarUrl: true } },
          _count: { select: { comments: true, reactions: true, reports: true } },
        },
      }),
      this.prisma.post.count({ where }),
    ]);

    return {
      total,
      page: opts.page,
      limit: opts.limit,
      items: items.map((p) => ({
        id: p.id,
        title: p.title,
        content: p.content,
        category: p.category,
        status: p.status,
        hashtags: p.hashtags,
        mediaUrl: p.mediaUrl,
        authorName: p.author.name,
        authorRole: p.author.role,
        authorAvatarUrl: p.author.avatarUrl,
        commentsCount: p._count.comments,
        reactionsCount: p._count.reactions,
        reportsCount: p._count.reports,
        createdAt: p.createdAt.toISOString(),
      })),
    };
  }

    async deletePost(user: JwtUser, id: string) {
    const post = user.role === 'SUPER_ADMIN'
      ? await this.prisma.post.findUnique({ where: { id } })
      : await this.prisma.post.findFirst({
          where: { id, schoolId: user.schoolId },
        });
    if (!post) throw new NotFoundException('Post not found');
    await this.prisma.post.delete({ where: { id } });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'post.deleted_by_admin',
        targetType: 'Post',
        targetId: id,
        metadata: { title: post.title, content: post.content.substring(0, 80) },
      },
    });

    return { success: true };
  }

  async updateStatus(user: JwtUser, id: string, status: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const post = await this.prisma.post.findFirst({ where: { id, schoolId } });
    if (!post) throw new NotFoundException('Post not found');
    const updated = await this.prisma.post.update({ where: { id }, data: { status } });
    await this.prisma.auditLog.create({ data: { actorId: user.id, action: `post.status_${status.toLowerCase()}`, targetType: 'Post', targetId: id } });
    return { id: updated.id, status: updated.status };
  }

  async reports(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const items = await this.prisma.reportedPost.findMany({
      where: { schoolId }, orderBy: [{ status: 'asc' }, { createdAt: 'desc' }], take: 100,
      include: {
        post: { select: { id: true, title: true, content: true, author: { select: { name: true } } } },
        reporter: { select: { name: true, role: true } },
      },
    });
    return items.map((r) => ({
      id: r.id, reason: r.reason, details: r.details, status: r.status,
      createdAt: r.createdAt.toISOString(), resolvedAt: r.resolvedAt?.toISOString() ?? null,
      post: { id: r.post.id, title: r.post.title, content: r.post.content.substring(0, 120), authorName: r.post.author.name },
      reporterName: r.reporter.name, reporterRole: r.reporter.role,
    }));
  }

  async resolveReport(user: JwtUser, id: string, body: { action: 'DISMISS' | 'REMOVE'; note?: string }) {
    const { schoolId } = this.schoolScope.scope(user);
    const report = await this.prisma.reportedPost.findFirst({ where: { id, schoolId } });
    if (!report) throw new NotFoundException('Report not found');
    if (body.action === 'REMOVE') {
      await this.prisma.post.delete({ where: { id: report.postId } });
    } else {
      await this.prisma.reportedPost.update({ where: { id }, data: { status: 'DISMISSED', resolvedBy: user.id, resolvedAt: new Date() } });
    }
    await this.prisma.auditLog.create({
      data: { actorId: user.id, action: `report.${body.action.toLowerCase()}`, targetType: 'ReportedPost', targetId: id, metadata: { postId: report.postId, note: body.note ?? null } },
    });
    return { success: true };
  }

  async comments(user: JwtUser, postId?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { post: { schoolId } };
    if (postId) where.postId = postId;
    const items = await this.prisma.comment.findMany({
      where, orderBy: { createdAt: 'desc' }, take: 100,
      include: { author: { select: { name: true, role: true } }, post: { select: { id: true, title: true, content: true } } },
    });
    return items.map((c) => ({
      id: c.id, content: c.content, createdAt: c.createdAt.toISOString(), authorName: c.author.name,
      authorRole: c.author.role, postId: c.post.id, postExcerpt: (c.post.title ?? c.post.content).substring(0, 80),
    }));
  }

  async deleteComment(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const comment = await this.prisma.comment.findFirst({ where: { id, post: { schoolId } } });
    if (!comment) throw new NotFoundException('Comment not found');
    await this.prisma.comment.delete({ where: { id } });
    await this.prisma.auditLog.create({ data: { actorId: user.id, action: 'comment.deleted_by_admin', targetType: 'Comment', targetId: id } });
    return { success: true };
  }

  async notify(
    user: JwtUser,
    body: {
      title: string;
      body: string;
      targetRoles?: string[];
      category?: string;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const allowedRoles = ['STUDENT', 'COLLEGE_STUDENT', 'TEACHER', 'COLLEGE_FACULTY', 'PARENT', 'PUBLIC'];
    const targetRoles = (body.targetRoles?.length ? body.targetRoles : ['STUDENT', 'TEACHER', 'PARENT'])
      .filter((role) => allowedRoles.includes(role));
    if (!targetRoles.length) return { created: 0, message: 'No valid target roles' };

    const created = await this.prisma.post.create({
      data: { schoolId, authorId: user.id, title: body.title, content: body.body, category: body.category ?? 'NOTICE', status: 'PUBLISHED' },
    });
    await this.prisma.auditLog.create({
      data: { actorId: user.id, action: 'announcement.sent', targetType: 'Post', targetId: created.id, metadata: { title: body.title, targetRoles } },
    });
    const recipients = await this.prisma.user.findMany({
      where: { schoolId, status: 'ACTIVE', role: { in: targetRoles as any } },
      select: { id: true },
    });
    const result = await this.notifications.createNotifications(
      recipients.map((recipient) => recipient.id),
      {
        actorId: user.id,
        type: 'ANNOUNCEMENT',
        title: 'New announcement: ' + body.title,
        message: body.body.slice(0, 240),
        entityId: created.id,
        entityType: 'FEED_ANNOUNCEMENT',
      },
    );
    return { id: created.id, ...result, message: 'Announcement published to feed' };
  }
}
