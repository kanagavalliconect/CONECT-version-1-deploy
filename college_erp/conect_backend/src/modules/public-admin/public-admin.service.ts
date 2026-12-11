import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { ensurePublicCollege } from '../../common/public-host';

/**
 * Super Admin control over the PUBLIC community:
 *  - list / inspect every public user
 *  - activate / deactivate a public user's access
 *  - delete a public user (and soft-delete their posts)
 *  - list / delete public posts
 *  - send a warning notification to a public user
 * Every mutation is written to the audit log.
 */
@Injectable()
export class PublicAdminService {
  constructor(private prisma: PrismaService) {}

  private async findPublicUser(id: string) {
    const user = await this.prisma.user.findFirst({
      where: { id, role: 'PUBLIC' },
      select: { id: true, name: true, email: true, isActive: true },
    });
    if (!user) throw new NotFoundException('Public user not found');
    return user;
  }

  private async audit(
    actor: JwtUser,
    action: string,
    targetType: string,
    targetId: string,
    metadata?: any,
  ) {
    try {
      await this.prisma.auditLog.create({
        data: {
          actorId: actor.id,
          action,
          targetType,
          targetId,
          metadata: metadata ?? undefined,
        },
      });
    } catch {
      // Audit logging must never break the primary operation.
    }
  }

  async listUsers(_actor: JwtUser) {
    const users = await this.prisma.user.findMany({
      where: { role: 'PUBLIC' },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        name: true,
        email: true,
        avatarUrl: true,
        isActive: true,
        createdAt: true,
        _count: { select: { feedPosts: true } },
      },
    });

    return {
      total: users.length,
      active: users.filter((u) => u.isActive).length,
      inactive: users.filter((u) => !u.isActive).length,
      users: users.map((u) => ({
        id: u.id,
        name: u.name,
        email: u.email,
        avatarUrl: u.avatarUrl,
        isActive: u.isActive,
        createdAt: u.createdAt,
        postCount: u._count.feedPosts,
      })),
    };
  }

  async setStatus(actor: JwtUser, id: string, isActive: boolean) {
    await this.findPublicUser(id);
    await this.prisma.user.update({
      where: { id },
      data: {
        isActive,
        // Revoke any active session when disabling access.
        ...(isActive ? {} : { refreshToken: null }),
      },
    });
    await this.audit(actor, 'PUBLIC_USER_STATUS', 'User', id, { isActive });
    return { ok: true, id, isActive };
  }

  async deleteUser(actor: JwtUser, id: string) {
    await this.findPublicUser(id);
    // Soft-delete their posts first so they disappear from the feed, then
    // remove the user (their notifications/links cascade away).
    await this.prisma.feedPost.updateMany({
      where: { authorId: id, deletedAt: null },
      data: { deletedAt: new Date() },
    });
    await this.prisma.user.delete({ where: { id } });
    await this.audit(actor, 'PUBLIC_USER_DELETE', 'User', id);
    return { ok: true, id };
  }

  async listPosts(_actor: JwtUser) {
    const posts = await this.prisma.feedPost.findMany({
      where: { author: { role: 'PUBLIC' }, deletedAt: null },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        title: true,
        content: true,
        imageUrl: true,
        category: true,
        createdAt: true,
        author: { select: { id: true, name: true, email: true } },
      },
    });

    return {
      total: posts.length,
      posts: posts.map((p) => ({
        id: p.id,
        title: p.title,
        content: p.content,
        imageUrl: p.imageUrl,
        category: p.category,
        createdAt: p.createdAt,
        authorId: p.author?.id ?? null,
        authorName: p.author?.name ?? 'Unknown',
        authorEmail: p.author?.email ?? '',
      })),
    };
  }

  async deletePost(actor: JwtUser, id: string) {
    const post = await this.prisma.feedPost.findUnique({
      where: { id },
      select: { id: true, title: true, authorId: true },
    });
    if (!post) throw new NotFoundException('Post not found');
    await this.prisma.feedPost.update({
      where: { id },
      data: { deletedAt: new Date() },
    });

    // Notify the author that their content was removed.
    if (post.authorId) {
      try {
        const collegeId = await ensurePublicCollege(this.prisma);
        await this.prisma.notification.create({
          data: {
            collegeId,
            userId: post.authorId,
            title: 'Post Removed',
            message: `Your post "${post.title}" was removed by the administrator for violating the community guidelines.`,
            category: 'GENERAL',
          },
        });
      } catch {
        // Notification failure must not block the deletion.
      }
    }

    await this.audit(actor, 'PUBLIC_POST_DELETE', 'FeedPost', id, {
      authorId: post.authorId,
    });
    return { ok: true, id };
  }

  async warnUser(actor: JwtUser, id: string, message: string) {
    const user = await this.findPublicUser(id);
    const collegeId = await ensurePublicCollege(this.prisma);
    await this.prisma.notification.create({
      data: {
        collegeId,
        userId: user.id,
        title: 'Community Warning',
        message: message.trim(),
        category: 'GENERAL',
      },
    });
    await this.audit(actor, 'PUBLIC_USER_WARN', 'User', id, { message });
    return { ok: true, id };
  }
}