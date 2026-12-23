import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
} from '@nestjs/common';
import * as bcrypt from 'bcrypt';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { ensurePublicCollege } from '../../common/public-host';
import { CreateFeedPostDto } from './dto/create-feed-post.dto';
import { UpdateFeedPostDto } from './dto/update-feed-post.dto';

const AUTHOR_SELECT = {
  id: true,
  name: true,
  email: true,
  avatarUrl: true,
  role: true,
} as const;

@Injectable()
export class FeedService {
  /** Short-lived in-memory cache for the feed list (key → {data, expires}). */
  private readonly cache = new Map<
    string,
    { data: any; expires: number }
  >();

  constructor(private prisma: PrismaService) {}

  // ── helpers ────────────────────────────────────────────────────────────
  private isAdmin(user: JwtUser) {
    return user.role === 'SUPER_ADMIN' || user.role === 'COLLEGE_ADMIN';
  }

  /** Minimal profanity filter (extendable). */
  private static readonly PROFANITY = [
    'fuck',
    'shit',
    'bitch',
    'asshole',
    'bastard',
  ];
  private assertClean(text: string) {
    const lower = (text ?? '').toLowerCase();
    if (FeedService.PROFANITY.some((w) => lower.includes(w))) {
      throw new BadRequestException(
        'Inappropriate language is not allowed',
      );
    }
  }

  /** Reject identical content reposted by the same author within a window. */
  private async assertNotDuplicate(
    userId: string,
    content: string,
    windowMs = 60_000,
  ) {
    const since = new Date(Date.now() - windowMs);
    const dupe = await this.prisma.feedPost.findFirst({
      where: {
        authorId: userId,
        title: content,
        deletedAt: null,
        createdAt: { gte: since },
      },
      select: { id: true },
    });
    if (dupe) {
      throw new BadRequestException(
        'You are posting the same content too quickly',
      );
    }
  }

  /**
   * Who may edit/delete a post:
   *  - SUPER_ADMIN: any post.
   *  - COLLEGE_ADMIN: only posts from their OWN college.
   *  - everyone else: only their own posts.
   */
  private canModify(user: JwtUser, post: { authorId: string | null; collegeId: string }) {
    if (user.role === 'SUPER_ADMIN') return true;
    if (user.role === 'COLLEGE_ADMIN') return post.collegeId === user.collegeId;
    return post.authorId === user.id;
  }

  /**
   * Global (Twitter/Instagram-style) scope: every authenticated user sees all
   * public posts across ALL colleges. `isPublic` is the only gate.
   */
  private scopeWhere(_user: JwtUser): any {
    return { isPublic: true, deletedAt: null };
  }

  private async authorIdFor(user: JwtUser): Promise<string> {
    const id = user.id ?? '';
    if (user.role === 'COLLEGE_ADMIN') {
      const profile = await this.prisma.userProfile.findFirst({
        where: { collegeAdminId: id },
      });
      if (profile?.userId) return profile.userId;
      let existingUser = await this.prisma.user.findUnique({
        where: { id: id },
      });
      if (existingUser) return id;
      const hashedPassword = await bcrypt.hash(id + '_temp_pass', 10);
      const newUser = await this.prisma.user.create({
        data: {
          id,
          email: user.email,
          password: hashedPassword,
          name: user.name,
          role: user.role,
          collegeId: user.collegeId,
        },
      });
      return newUser.id;
    }
    return id;
  }

  /** Ensure a profile row exists for a User or CollegeAdmin (auto-provisioning). */
  async ensureProfile(userId: string) {
    const existing = await this.prisma.userProfile.findFirst({
      where: {
        OR: [{ userId: userId }, { collegeAdminId: userId }],
      },
    });
    if (existing) return existing;
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { name: true, avatarUrl: true },
    });
    // College admins live in a separate table; fall back to it for the avatar.
    const admin = user
      ? null
      : await this.prisma.collegeAdmin.findUnique({
          where: { id: userId },
          select: { avatarUrl: true },
        });
    try {
      return await this.prisma.userProfile.create({
        data: {
          ...(user ? { userId } : { collegeAdminId: userId }),
          avatarUrl: user?.avatarUrl ?? admin?.avatarUrl ?? null,
        },
      });
    } catch {
      // A concurrent request may have created it; return the persisted row.
      return this.prisma.userProfile.findFirst({
        where: {
          OR: [{ userId: userId }, { collegeAdminId: userId }],
        },
      });
    }
  }

  private async notify(
    userId: string | null | undefined,
    postId: string,
    title: string,
    message: string,
  ) {
    if (!userId) return;
    const post = await this.prisma.feedPost.findUnique({
      where: { id: postId },
      select: { collegeId: true },
    });
    if (!post) return;
    await this.prisma.notification.create({
      data: {
        collegeId: post.collegeId,
        userId,
        title,
        message,
        category: 'GENERAL',
        postId,
      },
    });
  }

  private async mentionNotify(
    content: string,
    collegeId: string,
    postId: string,
    actorId: string,
  ) {
    const tokens = Array.from(
      new Set(
        (content.match(/@([A-Za-z0-9._-]+)/g) ?? []).map((t) =>
          t.slice(1).toLowerCase(),
        ),
      ),
    );
    if (tokens.length === 0) return;
    const users = await this.prisma.user.findMany({
      where: {
        collegeId,
        id: { not: actorId },
        name: { in: tokens.map((t) => t) },
      },
      select: { id: true },
    });
    // Also match by name case-insensitively for multi-word names.
    const all = await this.prisma.user.findMany({
      where: { collegeId, id: { not: actorId } },
      select: { id: true, name: true },
    });
    const lower = new Map(all.map((u) => [u.name.toLowerCase(), u.id]));
    const ids = new Set<string>(users.map((u) => u.id));
    for (const t of tokens) {
      const id = lower.get(t);
      if (id) ids.add(id);
    }
    for (const id of ids) {
      await this.notify(
        id,
        postId,
        'You were mentioned',
        'You were mentioned in a post',
      );
    }
  }

  private async decorate(posts: any[], viewerId?: string) {
    const ids = posts.map((p) => p.id);
    let clapped = new Set<string>();
    let reposted = new Set<string>();
    if (viewerId && ids.length) {
      const [c, r] = await Promise.all([
        this.prisma.feedClap.findMany({
          where: { userId: viewerId, postId: { in: ids } },
          select: { postId: true },
        }),
        this.prisma.feedRepost.findMany({
          where: { userId: viewerId, postId: { in: ids } },
          select: { postId: true },
        }),
      ]);
      clapped = new Set(c.map((x) => x.postId));
      reposted = new Set(r.map((x) => x.postId));
    }

    // Resolve each poster's display identity:
    //  - Users (student/teacher/parent): name + updated profile avatar.
    //  - College admins (no User row): the college name + logo.
    const userIds = Array.from(
      new Set(posts.map((p) => p.authorId).filter(Boolean)),
    ) as string[];
    const collegeIds = Array.from(
      new Set(posts.map((p) => p.collegeId).filter(Boolean)),
    ) as string[];
    const [profiles, colleges] = await Promise.all([
      userIds.length
        ? this.prisma.userProfile.findMany({
            where: {
              OR: [
                { userId: { in: userIds } },
                { collegeAdminId: { in: userIds } },
              ],
            },
            select: { userId: true, collegeAdminId: true, avatarUrl: true },
          })
        : Promise.resolve(
            [] as {
              userId: string | null;
              collegeAdminId: string | null;
              avatarUrl: string | null;
            }[],
          ),
      collegeIds.length
        ? this.prisma.college.findMany({
            where: { id: { in: collegeIds } },
            select: { id: true, name: true, logoUrl: true },
          })
        : Promise.resolve(
            [] as { id: string; name: string; logoUrl: string | null }[],
          ),
    ]);
    const profileMap = new Map<string, string | null>();
    for (const p of profiles) {
      if (p.userId) profileMap.set(p.userId, p.avatarUrl);
      if (p.collegeAdminId) profileMap.set(p.collegeAdminId, p.avatarUrl);
    }
    const collegeMap = new Map(colleges.map((x) => [x.id, x]));

    return posts.map((p) => {
      let author = p.author;
      if (author) {
        // Prefer the user's updated profile picture.
        author = {
          ...author,
          avatarUrl: profileMap.get(author.id) ?? author.avatarUrl,
        };
      } else {
        // College-admin post: represent the college.
        const col = collegeMap.get(p.collegeId);
        if (col) {
          author = {
            id: col.id,
            name: col.name,
            email: null,
            avatarUrl: col.logoUrl,
            role: 'COLLEGE_ADMIN',
          };
        }
      }
      return {
        ...p,
        author,
        collegeName: collegeMap.get(p.collegeId)?.name ?? p.collegeName ?? null,
        clapCount: p._count?.claps ?? 0,
        commentCount: p._count?.comments ?? 0,
        repostCount: p._count?.reposts ?? 0,
        clapped: clapped.has(p.id),
        reposted: reposted.has(p.id),
        _count: undefined,
      };
    });
  }

  // ── posts ──────────────────────────────────────────────────────────────
  async create(user: JwtUser, dto: CreateFeedPostDto) {
    // PUBLIC users have no college of their own; their posts are anchored to a
    // single hidden host college so FeedPost.collegeId (required) is satisfied.
    let collegeId = user.collegeId;
    if (!collegeId) {
      if (user.role === 'PUBLIC') {
        collegeId = await ensurePublicCollege(this.prisma);
      } else {
        throw new ForbiddenException(
          'No college context on token. Contact your administrator to assign a college.',
        );
      }
    }
    const authorId = await this.authorIdFor(user);
    this.assertClean(`${dto.title} ${dto.content ?? ''}`);
    await this.assertNotDuplicate(user.id, dto.title.trim());
    const post = await this.prisma.feedPost.create({
      data: {
        collegeId,
        authorId,
        title: dto.title,
        content: dto.content ?? null,
        category: dto.category ?? null,
        imageUrl: dto.imageUrl ?? null,
        videoUrl: dto.videoUrl ?? null,
        isBreaking: dto.isBreaking ?? false,
        isPublic: dto.isPublic ?? true,
        publishedAt: dto.publishedAt ? new Date(dto.publishedAt) : new Date(),
      },
      include: { author: { select: AUTHOR_SELECT } },
    });
    return {
      ...post,
      clapCount: 0,
      commentCount: 0,
      repostCount: 0,
      clapped: false,
      reposted: false,
    };
  }

  async list(
    user: JwtUser,
    query: {
      page?: number;
      take?: number;
      breakingOnly?: boolean;
      search?: string;
      category?: string;
      authorId?: string;
      following?: boolean | string;
    },
  ) {
    const page = Math.max(query.page ?? 1, 1);
    const take = Math.min(Math.max(query.take ?? 20, 1), 50);
    const skip = (page - 1) * take;

    // Short-lived cache (per viewer + query) to absorb hot-feed refetches.
    const cacheKey = `feed:${user.id}:${page}:${take}:${JSON.stringify(
      query,
    )}`;
    const cached = this.cache.get(cacheKey);
    if (cached && cached.expires > Date.now()) return cached.data;

    const where: any = this.scopeWhere(user);
    if (query.breakingOnly) where.isBreaking = true;
    if (query.category) where.category = query.category;
    if (query.authorId) where.authorId = query.authorId;
    if (query.following === true || (query.following as any) === 'true') {
      // Home "Following" feed: only posts from accounts/colleges the viewer follows.
      const rows = await this.prisma.follow.findMany({
        where: { followerId: user.id },
        select: { followingId: true },
      });
      const followingIds = rows.map((r) => r.followingId).filter(Boolean);

      // Posts from followed users: authorId == followingId (user.id).
      const authorIds = followingIds;

      // Posts from followed colleges: collegeId == followingId (collegeId),
      // since college-admin posts use the admin's userId as authorId.
      const collegeIds = followingIds;

      if (authorIds.length || collegeIds.length) {
        const orFilters: any[] = [];
        if (authorIds.length) orFilters.push({ authorId: { in: authorIds } });
        if (collegeIds.length) orFilters.push({ collegeId: { in: collegeIds } });
        where.OR = orFilters;
      } else {
        where.authorId = { in: ['__none__'] };
      }
    }
    if (query.search) {
      where.OR = [
        { title: { contains: query.search, mode: 'insensitive' } },
        { content: { contains: query.search, mode: 'insensitive' } },
      ];
    }

    const [posts, total] = await this.prisma.$transaction([
      this.prisma.feedPost.findMany({
        where,
        include: {
          author: { select: AUTHOR_SELECT },
          _count: { select: { claps: true, comments: true, reposts: true } },
        },
        orderBy: [
          { isBreaking: 'desc' },
          { publishedAt: 'desc' },
          { createdAt: 'desc' },
        ],
        skip,
        take,
      }),
      this.prisma.feedPost.count({ where }),
    ]);

    const result = {
      posts: await this.decorate(posts, user.id),
      meta: { page, take, total, totalPages: Math.ceil(total / take) },
    };
    // Bound the cache and store for a short TTL.
    if (this.cache.size > 2000) this.cache.clear();
    this.cache.set(cacheKey, { data: result, expires: Date.now() + 15_000 });
    return result;
  }

  async getOne(user: JwtUser, id: string) {
    const post = await this.prisma.feedPost.findFirst({
      where: { id, ...this.scopeWhere(user) },
      include: {
        author: { select: AUTHOR_SELECT },
        _count: { select: { claps: true, comments: true, reposts: true } },
      },
    });
    if (!post) throw new NotFoundException('Feed post not found');
    const [d] = await this.decorate([post], user.id);
    return d;
  }

  async update(user: JwtUser, id: string, dto: UpdateFeedPostDto) {
    const existing = await this.prisma.feedPost.findFirst({ where: { id } });
    if (!existing) throw new NotFoundException('Feed post not found');
    if (!this.canModify(user, existing)) {
      throw new ForbiddenException('You can only edit your own feed posts');
    }
    return this.prisma.feedPost.update({
      where: { id },
      data: {
        ...(dto.title !== undefined ? { title: dto.title } : {}),
        ...(dto.content !== undefined ? { content: dto.content } : {}),
        ...(dto.imageUrl !== undefined ? { imageUrl: dto.imageUrl } : {}),
        ...(dto.videoUrl !== undefined ? { videoUrl: dto.videoUrl } : {}),
        ...(dto.isBreaking !== undefined ? { isBreaking: dto.isBreaking } : {}),
        ...(dto.isPublic !== undefined ? { isPublic: dto.isPublic } : {}),
        ...(dto.publishedAt !== undefined
          ? { publishedAt: new Date(dto.publishedAt) }
          : {}),
      },
      include: { author: { select: AUTHOR_SELECT } },
    });
  }

  async remove(user: JwtUser, id: string) {
    const existing = await this.prisma.feedPost.findFirst({ where: { id } });
    if (!existing) throw new NotFoundException('Feed post not found');
    if (!this.canModify(user, existing)) {
      throw new ForbiddenException('You can only delete your own feed posts');
    }
    // Soft delete: keep the row for audit/moderation, hide it from feeds.
    const result = await this.prisma.feedPost.update({
      where: { id },
      data: { deletedAt: new Date() },
      select: { id: true },
    });
    // Invalidate the per-user feed cache so deleted posts don't reappear
    // on the next list() (e.g. after logout/login).
    const prefix = `feed:${user.id}:`;
    for (const key of this.cache.keys()) {
      if (key.startsWith(prefix)) {
        this.cache.delete(key);
      }
    }
    return result;
  }

  // ── claps ──────────────────────────────────────────────────────────────
  async clap(user: JwtUser, id: string, on: boolean) {
    const post = await this.prisma.feedPost.findFirst({
      where: { id, ...this.scopeWhere(user) },
      select: { id: true, authorId: true },
    });
    if (!post) throw new NotFoundException('Feed post not found');
    if (on) {
      try {
        await this.prisma.feedClap.create({
          data: { postId: id, userId: user.id },
        });
        if (post.authorId && post.authorId !== user.id) {
          await this.notify(
            post.authorId,
            id,
            'New clap',
            'Someone clapped your post',
          );
        }
      } catch (e) {
        if ((e as any)?.code !== 'P2002') throw e;
      }
    } else {
      await this.prisma.feedClap.deleteMany({
        where: { postId: id, userId: user.id },
      });
    }
    const count = await this.prisma.feedClap.count({ where: { postId: id } });
    return { clapped: on, clapCount: count };
  }

  // ── reposts ────────────────────────────────────────────────────────────
  async repost(user: JwtUser, id: string, on: boolean) {
    const post = await this.prisma.feedPost.findFirst({
      where: { id, ...this.scopeWhere(user) },
      select: { id: true, authorId: true },
    });
    if (!post) throw new NotFoundException('Feed post not found');
    if (on) {
      try {
        await this.prisma.feedRepost.create({
          data: { postId: id, userId: user.id },
        });
        if (post.authorId && post.authorId !== user.id) {
          await this.notify(
            post.authorId,
            id,
            'New repost',
            'Someone reposted your post',
          );
        }
      } catch (e) {
        if ((e as any)?.code !== 'P2002') throw e;
      }
    } else {
      await this.prisma.feedRepost.deleteMany({
        where: { postId: id, userId: user.id },
      });
    }
    const count = await this.prisma.feedRepost.count({ where: { postId: id } });
    return { reposted: on, repostCount: count };
  }

  // ── comments ───────────────────────────────────────────────────────────
  async comments(user: JwtUser, id: string) {
    const post = await this.prisma.feedPost.findFirst({
      where: { id, ...this.scopeWhere(user) },
      select: { id: true },
    });
    if (!post) throw new NotFoundException('Feed post not found');
    const rows = await this.prisma.feedComment.findMany({
      where: { postId: id, parentId: null, deletedAt: null },
      include: {
        replies: {
          where: { deletedAt: null },
          orderBy: { createdAt: 'asc' },
        },
        _count: { select: { replies: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
    // Resolve commenter identities (User OR CollegeAdmin) in one batch.
    const ids = new Set<string>();
    for (const c of rows) {
      ids.add(c.userId);
      for (const r of c.replies) ids.add(r.userId);
    }
    const identities = await this.resolveIdentities([...ids], '');
    const byId = new Map(identities.map((u) => [u.id, u]));
    const finalAuthor = (uid: string) =>
        byId.get(uid) ?? { id: uid, name: 'User', avatarUrl: null, role: null };
    return rows.map((c) => ({
      id: c.id,
      content: c.content,
      createdAt: c.createdAt.toISOString(),
      userId: c.userId,
      user: finalAuthor(c.userId),
      replyCount: c._count.replies,
      replies: c.replies.map((r) => ({
        id: r.id,
        content: r.content,
        createdAt: r.createdAt.toISOString(),
        userId: r.userId,
        user: finalAuthor(r.userId),
      })),
    }));
  }

  async addComment(
    user: JwtUser,
    id: string,
    content: string,
    parentId?: string,
  ) {
    const post = await this.prisma.feedPost.findFirst({
      where: { id, ...this.scopeWhere(user) },
      select: { id: true, authorId: true, collegeId: true },
    });
    if (!post) throw new NotFoundException('Feed post not found');
    if (!content?.trim())
      throw new BadRequestException('Comment cannot be empty');
    this.assertClean(content);
    {
      const since = new Date(Date.now() - 60_000);
      const dupe = await this.prisma.feedComment.findFirst({
        where: {
          userId: user.id,
          postId: id,
          content: content.trim(),
          deletedAt: null,
          createdAt: { gte: since },
        },
        select: { id: true },
      });
      if (dupe) {
        throw new BadRequestException(
          'You are commenting the same thing too quickly',
        );
      }
    }

    let parent: any = null;
    if (parentId) {
      parent = await this.prisma.feedComment.findFirst({
        where: { id: parentId, postId: id },
        select: { id: true, userId: true },
      });
      if (!parent) throw new BadRequestException('Parent comment not found');
    }

    const comment = await this.prisma.feedComment.create({
      data: {
        postId: id,
        userId: user.id,
        content: content.trim(),
        parentId: parent?.id ?? null,
      },
    });
    const [author] = await this.resolveIdentities([user.id], '');
    const commentUser = author ?? {
      id: user.id,
      name: 'User',
      avatarUrl: null,
      role: null,
    };

    if (parent?.userId && parent.userId !== user.id) {
      await this.notify(
        parent.userId,
        id,
        'New reply',
        'Someone replied to your comment',
      );
    } else if (!parent && post.authorId && post.authorId !== user.id) {
      await this.notify(
        post.authorId,
        id,
        'New comment',
        'Someone commented on your post',
      );
    }
    await this.mentionNotify(content, post.collegeId, id, user.id);
    return {
      id: comment.id,
      content: comment.content,
      createdAt: comment.createdAt.toISOString(),
      userId: comment.userId,
      user: commentUser,
    };
  }

  async updateComment(user: JwtUser, id: string, content: string) {
    const c = await this.prisma.feedComment.findFirst({
      where: { id, deletedAt: null },
    });
    if (!c) throw new NotFoundException('Comment not found');
    if (c.userId !== user.id)
      throw new ForbiddenException('You can only edit your own comments');
    return this.prisma.feedComment.update({
      where: { id },
      data: { content, updatedAt: new Date() },
    });
  }

  async removeComment(user: JwtUser, id: string) {
    const c = await this.prisma.feedComment.findFirst({
      where: { id, deletedAt: null },
    });
    if (!c) throw new NotFoundException('Comment not found');
    if (c.userId !== user.id)
      throw new ForbiddenException('You can only delete your own comments');
    // Soft delete to preserve the thread's integrity/audit.
    return this.prisma.feedComment.update({
      where: { id },
      data: { deletedAt: new Date() },
      select: { id: true },
    });
  }

  // ── reports / moderation ────────────────────────────────────────────────
  async report(user: JwtUser, id: string, reason: string) {
    const post = await this.prisma.feedPost.findFirst({
      where: { id, ...this.scopeWhere(user) },
      select: { id: true },
    });
    if (!post) throw new NotFoundException('Feed post not found');
    return this.prisma.feedReport.create({
      data: { postId: id, reporterId: user.id, reason },
    });
  }

  async moderation(user: JwtUser, status?: string) {
    if (!this.isAdmin(user)) throw new ForbiddenException('Admins only');
    const where: any = { post: { deletedAt: null } };
    if (user.role !== 'SUPER_ADMIN' && user.collegeId) {
      where.post.collegeId = user.collegeId;
    }
    if (status) where.status = status as any;
    return this.prisma.feedReport.findMany({
      where,
      include: {
        reporter: { select: AUTHOR_SELECT },
        post: { select: { id: true, title: true, authorId: true } },
      },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
  }

  async resolveReport(user: JwtUser, id: string, status: string) {
    if (!this.isAdmin(user)) throw new ForbiddenException('Admins only');
    return this.prisma.feedReport.update({
      where: { id },
      data: { status: status as any },
    });
  }

  // ── profiles ────────────────────────────────────────────────────────────
  async getProfile(viewer: JwtUser, id: string) {
    // College-admin posts are represented by the COLLEGE id. Resolve a college
    // profile directly (no User/CollegeAdmin row exists for it).
    const college = await this.prisma.college.findUnique({
      where: { id },
      select: { id: true, name: true, logoUrl: true },
    });
    if (college) {
      const [posts, followers, isFollowing] = await Promise.all([
        this.prisma.feedPost.count({
          where: { collegeId: id, isPublic: true, deletedAt: null },
        }),
        this.prisma.follow.count({ where: { followingId: id } }),
        this.prisma.follow.count({
          where: { followerId: viewer.id, followingId: id },
        }),
      ]);
      return {
        id,
        name: college.name,
        role: 'COLLEGE_ADMIN',
        avatarUrl: college.logoUrl,
        coverUrl: null,
        bio: null,
        academic: null,
        stats: { posts, claps: 0, reposts: 0, followers, following: 0 },
        isFollowing: isFollowing > 0,
        isMe: false,
      };
    }
    // Read-only: never provision a profile row on a GET (no side effects).
    const profile = await this.prisma.userProfile.findFirst({
      where: {
        OR: [{ userId: id }, { collegeAdminId: id }],
      },
    });
    const [posts, claps, reposts, followers, following, isFollowing] =
      await Promise.all([
        this.prisma.feedPost.count({
          where: { authorId: id, isPublic: true, deletedAt: null },
        }),
        this.prisma.feedClap.count({ where: { userId: id } }),
        this.prisma.feedRepost.count({ where: { userId: id } }),
        this.prisma.follow.count({ where: { followingId: id } }),
        this.prisma.follow.count({ where: { followerId: id } }),
        this.prisma.follow.count({
          where: { followerId: viewer.id, followingId: id },
        }),
      ]);
    const person = await this.prisma.user.findUnique({
      where: { id },
      select: {
        id: true,
        name: true,
        role: true,
        avatarUrl: true,
        collegeId: true,
      },
    });
    // College admins are stored separately from User; resolve them too.
    const admin = person
      ? null
      : await this.prisma.collegeAdmin.findUnique({
          where: { id },
          select: {
            id: true,
            name: true,
            role: true,
            avatarUrl: true,
            collegeId: true,
          },
        });
    const resolved = person ?? admin;
    // A college admin's profile represents the college, not the individual.
    let displayName = resolved?.name ?? 'User';
    let avatarUrl = profile?.avatarUrl ?? resolved?.avatarUrl ?? null;
    if (admin && admin.collegeId) {
      const college = await this.prisma.college.findUnique({
        where: { id: admin.collegeId },
        select: { name: true, logoUrl: true },
      });
      if (college) {
        displayName = college.name;
        avatarUrl = profile?.avatarUrl ?? college.logoUrl ?? avatarUrl;
      }
    }
    let academic: any = null;
    const student = await this.prisma.student.findFirst({
      where: { userId: id },
      select: { course: true, semester: true, department: true },
    });
    if (student) academic = student;
    return {
      id,
      name: displayName,
      role: resolved?.role ?? null,
      avatarUrl,
      coverUrl: profile?.coverUrl ?? null,
      bio: profile?.bio ?? null,
      academic,
      stats: { posts, claps, reposts, followers, following },
      isFollowing: isFollowing > 0,
      isMe: viewer.id === id,
    };
  }

  // ── follow graph (Twitter/Instagram-style) ─────────────────────────────
  async follow(viewer: JwtUser, targetId: string, on: boolean) {
    if (targetId === viewer.id) {
      throw new BadRequestException('You cannot follow yourself');
    }
    // Any identity can be followed: a User, a CollegeAdmin, or a College.
    const exists = await this.prisma.user.findUnique({
      where: { id: targetId },
      select: { id: true },
    });
    const existsAdmin =
      exists ??
      (await this.prisma.collegeAdmin.findUnique({
        where: { id: targetId },
        select: { id: true },
      }));
    const existsCollege =
      existsAdmin ??
      (await this.prisma.college.findUnique({
        where: { id: targetId },
        select: { id: true },
      }));
    if (!existsCollege) throw new NotFoundException('Account not found');

    if (on) {
      try {
        await this.prisma.follow.create({
          data: { followerId: viewer.id, followingId: targetId },
        });
      } catch (e) {
        if ((e as any)?.code !== 'P2002') throw e;
      }
    } else {
      await this.prisma.follow.deleteMany({
        where: { followerId: viewer.id, followingId: targetId },
      });
    }
    // Invalidate the viewer's feed cache so the Following tab refreshes
    // immediately after follow/unfollow instead of returning a stale cached result.
    const prefix = `feed:${viewer.id}:`;
    for (const key of this.cache.keys()) {
      if (key.startsWith(prefix)) {
        this.cache.delete(key);
      }
    }
    const followers = await this.prisma.follow.count({
      where: { followingId: targetId },
    });
    return { following: on, followers };
  }

  async followers(viewer: JwtUser, id: string) {
    const rows = await this.prisma.follow.findMany({
      where: { followingId: id },
      select: { followerId: true },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });
    return this.resolveIdentities(
      rows.map((r) => r.followerId),
      viewer.id,
    );
  }

  async following(viewer: JwtUser, id: string) {
    const rows = await this.prisma.follow.findMany({
      where: { followerId: id },
      select: { followingId: true },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });
    return this.resolveIdentities(
      rows.map((r) => r.followingId),
      viewer.id,
    );
  }

  /** Resolve a list of identity ids (User or CollegeAdmin) to display rows. */
  private async resolveIdentities(ids: string[], viewerId: string) {
    if (ids.length === 0) return [];
    const [users, admins] = await Promise.all([
      this.prisma.user.findMany({
        where: { id: { in: ids } },
        select: { id: true, name: true, avatarUrl: true, role: true },
      }),
      this.prisma.collegeAdmin.findMany({
        where: { id: { in: ids } },
        select: { id: true, name: true, avatarUrl: true, role: true },
      }),
    ]);
    const byId = new Map<string, any>();
    for (const u of users) byId.set(u.id, u);
    for (const a of admins) byId.set(a.id, a);
    // Preserve the original follow order.
    return ids
      .map((id) => byId.get(id))
      .filter(Boolean)
      .map((u) => ({
        id: u.id,
        name: u.name,
        avatarUrl: u.avatarUrl,
        role: u.role,
        isMe: u.id === viewerId,
      }));
  }

  async updateProfile(
    user: JwtUser,
    dto: { bio?: string; coverUrl?: string; avatarUrl?: string },
  ) {
    await this.ensureProfile(user.id);

    const profile = await this.prisma.userProfile.findFirst({
      where: {
        OR: [{ userId: user.id }, { collegeAdminId: user.id }],
      },
    });
    if (!profile) throw new NotFoundException('Profile not found');

    return this.prisma.userProfile.update({
      where: { id: profile.id },
      data: {
        ...(dto.bio !== undefined ? { bio: dto.bio } : {}),
        ...(dto.coverUrl !== undefined ? { coverUrl: dto.coverUrl } : {}),
        ...(dto.avatarUrl !== undefined ? { avatarUrl: dto.avatarUrl } : {}),
      },
    });
  }

  async profilePosts(
    user: JwtUser,
    id: string,
    tab: string,
    page = 1,
    authorSource?: string,
  ) {
    const perPage = 20;
    const skip = (Math.max(page, 1) - 1) * perPage;
    if (tab === 'reposts') {
      const reps = await this.prisma.feedRepost.findMany({
        where: { userId: id, post: { deletedAt: null, isPublic: true } },
        include: {
          post: {
            include: {
              author: { select: AUTHOR_SELECT },
              _count: {
                select: { claps: true, comments: true, reposts: true },
              },
            },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: perPage,
      });
      return this.decorate(
        reps.map((r) => r.post),
        user.id,
      );
    }
    if (tab === 'replies') {
      // Posts the user has commented on, with their latest reply as context.
      const comments = await this.prisma.feedComment.findMany({
        where: {
          userId: id,
          deletedAt: null,
          post: { isPublic: true, deletedAt: null },
        },
        include: {
          post: {
            include: {
              author: { select: AUTHOR_SELECT },
              _count: {
                select: { claps: true, comments: true, reposts: true },
              },
            },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: perPage * 2,
      });
      const seen = new Set<string>();
      const posts: any[] = [];
      for (const c of comments) {
        if (!c.post || seen.has(c.post.id)) continue;
        seen.add(c.post.id);
        posts.push({
          ...c.post,
          replyContent: c.content,
          replyCreatedAt: c.createdAt.toISOString(),
        });
      }
      return this.decorate(posts.slice(0, perPage), user.id);
    }
    const where: any = { isPublic: true, deletedAt: null };
    // College profiles: match by collegeId (college-admin posts use the admin's
    // userId as authorId, not the collegeId). User profiles: match by authorId.
    if (authorSource === 'COLLEGE') {
      where.collegeId = id;
    } else if (authorSource === 'SCHOOL') {
      where.authorId = id;
    } else {
      where.authorId = id;
    }
    if (tab === 'media') {
      where.OR = [{ imageUrl: { not: null } }, { videoUrl: { not: null } }];
    }
    const posts = await this.prisma.feedPost.findMany({
      where,
      include: {
        author: { select: AUTHOR_SELECT },
        _count: { select: { claps: true, comments: true, reposts: true } },
      },
      orderBy: { createdAt: 'desc' },
      skip,
      take: perPage,
    });
    return this.decorate(posts, user.id);
  }

  async searchProfiles(actor: JwtUser, query: string) {
    if (!query || query.trim().length < 2) return [];
    const users = await this.prisma.user.findMany({
      where: {
        name: { contains: query.trim(), mode: 'insensitive' },
      },
      select: { id: true, name: true, email: true, avatarUrl: true, role: true },
      take: 20,
    });
    return users.map((u) => ({
      id: u.id,
      name: u.name,
      email: u.email,
      avatarUrl: u.avatarUrl,
      role: u.role,
    }));
  }
}
