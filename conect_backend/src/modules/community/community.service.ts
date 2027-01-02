import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  ConflictException,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../database/prisma.service';
import { InstitutionContextService } from '../../database/institution-context.service';
import { NotificationsService } from '../notifications/notifications.service';
import { CommunityActor, CommunitySource } from './community-auth.guard';

@Injectable()
export class CommunityService {
  private readonly logger = new Logger(CommunityService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly institutionContext: InstitutionContextService,
    private readonly notifications: NotificationsService,
  ) {}


  private async collegeRowsOrEmpty(query: string, ...values: unknown[]): Promise<any[]> {
    try {
      return await this.prisma.queryCollege<any[]>(query, ...values);
    } catch {
      this.logger.warn('College community database unavailable; returning school-only results.');
      return [];
    }
  }
  private key(source: CommunitySource, id: string) {
    return `${source}:${id}`;
  }

  private collegeMediaUrl(value: unknown): string | null {
    if (typeof value !== 'string' || !value.trim()) return null;
    const url = value.trim();
    if (/^(https?:|data:|blob:)/i.test(url)) return url;
    const base = (process.env.COLLEGE_PUBLIC_URL || 'https://pleasant-elegance-production-61b48141.up.railway.app')
      .replace(/\/+$/, '');
    return `${base}/${url.replace(/^\/+/, '').replace(/^api\//i, '')}`;
  }

  private canManageEventRegistrations(actor: CommunityActor, source: CommunitySource, event: any) {
    if (actor.role === 'SUPER_ADMIN') return true;
    if (actor.source === source && event.createdById === actor.id) return true;
    if (actor.source !== source || actor.institutionId !== event.institutionId) return false;
    return source === 'SCHOOL'
      ? actor.role === 'ADMIN'
      : actor.role === 'COLLEGE_ADMIN';
  }

  private async importLegacySchoolFollows(userId: string) {
    const follows = await this.institutionContext.run('SCHOOL', () =>
      this.prisma.follow.findMany({
        where: { OR: [{ followerId: userId }, { followingId: userId }] },
        select: { followerId: true, followingId: true },
      }),
    );
    if (!follows.length) return;

    await this.prisma.communityFollow.createMany({
      data: follows.map((follow) => ({
        followerKey: this.key('SCHOOL', follow.followerId),
        followingKey: this.key('SCHOOL', follow.followingId),
      })),
      skipDuplicates: true,
    });
  }

  async feed(
    actor: CommunityActor,
    page = 1,
    limit = 25,
    following = false,
    profileSource?: CommunitySource,
    profileId?: string,
    sourceFilter?: CommunitySource,
    cursorValue?: string,
    categoryFilter?: string,
  ) {
    const take = Math.min(Math.max(limit, 1), 50);
    let cursor: { createdAt: Date; source: 'SCHOOL' | 'COLLEGE'; id: string } | null = null;
    if (cursorValue) {
      try {
        const decoded = JSON.parse(Buffer.from(cursorValue, 'base64url').toString('utf8'));
        const createdAt = new Date(decoded.createdAt);
        if (
          !Number.isNaN(createdAt.getTime()) &&
          ['SCHOOL', 'COLLEGE'].includes(decoded.source) &&
          typeof decoded.id === 'string' && decoded.id.length > 0
        ) {
          cursor = { createdAt, source: decoded.source, id: decoded.id };
        }
      } catch {
        throw new BadRequestException('Invalid feed cursor. Refresh the feed and try again.');
      }
      if (!cursor) throw new BadRequestException('Invalid feed cursor. Refresh the feed and try again.');
    }
    const skip = cursor ? 0 : (Math.max(page, 1) - 1) * take;
    const queryTake = cursor ? take + 1 : skip + take + 1;
    const followingKeys = following
      ? (
          await this.prisma.communityFollow.findMany({
            where: { followerKey: actor.key, status: 'ACCEPTED' },
            select: { followingKey: true },
          })
        ).map((item) => item.followingKey)
      : null;
    const followedSchoolIds = followingKeys
      ?.filter((key) => key.startsWith('SCHOOL:'))
      .map((key) => key.slice(7));
    const followedCollegeIds = followingKeys
      ?.filter((key) => key.startsWith('COLLEGE:'))
      .map((key) => key.slice(8));

    const schoolWhere = {
      status: 'PUBLISHED' as const,
      ...(following
        ? { authorId: { in: followedSchoolIds?.length ? followedSchoolIds : ['__no_followed_school__'] } }
        : {}),
      ...(profileSource && profileId
        ? { authorId: profileSource === 'SCHOOL' ? profileId : '__no_matching_school_author__' }
        : {}),
      ...(sourceFilter === 'COLLEGE'
        ? { authorId: '__no_matching_school_author__' }
        : {}),
      ...(categoryFilter && categoryFilter !== 'ALL' ? { category: categoryFilter } : {}),
      ...(cursor
        ? {
            OR: cursor.source === 'SCHOOL'
              ? [
                  { createdAt: { lt: cursor.createdAt } },
                  { createdAt: cursor.createdAt, id: { gt: cursor.id } },
                ]
              : [{ createdAt: { lt: cursor.createdAt } }],
          }
        : {}),
    };
    const collegeFilter = following ? followedCollegeIds ?? [] : null;
    const [schoolPosts, collegeRows] = await Promise.all([
      sourceFilter === 'COLLEGE'
        ? Promise.resolve([])
        : this.prisma.post.findMany({
        where: schoolWhere,
        include: {
          author: { select: { id: true, name: true, role: true, avatarUrl: true } },
          school: { select: { name: true } },
          _count: { select: { reactions: true, comments: true } },
          // Feed refresh must restore the current School user's persisted
          // reaction. College identities live in a separate database and
          // must never be matched against School user IDs.
          reactions: {
            where: { userId: actor.source === 'SCHOOL' ? actor.id : '' },
            select: { type: true },
          },
        },
        orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
        take: queryTake,
      }),
      sourceFilter === 'SCHOOL'
        ? Promise.resolve([])
        : this.collegeRowsOrEmpty(
      `SELECT p.id, p."collegeId", p."authorId", p.title, p.content,
              p.category, p."imageUrl", p."videoUrl", p."isBreaking",
              p."publishedAt", p."createdAt", c.name AS "institutionName",
              COALESCE(u.name, a.name, c.name) AS "authorName",
              COALESCE(u.role::text, a.role::text, 'COLLEGE_ADMIN') AS "authorRole",
              u."avatarUrl" AS "authorAvatarUrl",
              (SELECT COUNT(*)::int FROM "FeedClap" fc WHERE fc."postId" = p.id) AS "reactionsCount",
              (SELECT COUNT(*)::int FROM "FeedComment" cm WHERE cm."postId" = p.id) AS "commentsCount"
       FROM "FeedPost" p
       JOIN "College" c ON c.id = p."collegeId"
       LEFT JOIN "User" u ON u.id = p."authorId"
       LEFT JOIN "CollegeAdmin" a ON a.id = p."authorId"
       WHERE p."isPublic" = true
         AND ($2::text[] IS NULL OR p."authorId" = ANY($2::text[]))
         AND ($3::text IS NULL OR (p."authorId" = $3 AND $4::text = 'COLLEGE'))
         AND ($5::text IS NULL OR $5::text = 'COLLEGE')
         AND ($9::text IS NULL OR $9::text = 'ALL' OR p.category = $9::text)
         AND p."deletedAt" IS NULL
         AND ($6::timestamptz IS NULL OR p."publishedAt" < $6::timestamptz
              OR (p."publishedAt" = $6::timestamptz
                  AND ($7::text = 'SCHOOL' OR ($7::text = 'COLLEGE' AND p.id > $8::text))))
       ORDER BY p."publishedAt" DESC, p.id ASC
       LIMIT $1`,
      queryTake,
      collegeFilter,
      profileId ?? null,
      profileSource ?? null,
      sourceFilter ?? null,
      cursor?.createdAt ?? null,
      cursor?.source ?? null,
      cursor?.id ?? null,
      categoryFilter ?? null,
      ),
    ]);

    const normalized = [
      ...schoolPosts.map((post) => ({
        id: post.id,
        communityId: this.key('SCHOOL', post.author.id),
        isFollowing: false,
        isMe: false,
        source: 'SCHOOL',
        authorId: post.author.id,
        author: { ...post.author, id: this.key('SCHOOL', post.author.id) },
        authorName: post.author.name,
        authorRole: post.author.role,
        authorAvatarUrl: post.author.avatarUrl,
        title: post.title,
        content: post.content,
        category: post.category,
        hashtags: post.hashtags,
        mediaUrl: post.mediaUrl,
        imageUrl: null,
        videoUrl: null,
        reactionsCount: post._count.reactions,
        commentsCount: post._count.comments,
        clapCount: post._count.reactions,
        commentCount: post._count.comments,
        repostCount: 0,
        clapped: actor.source === 'SCHOOL' && post.reactions.length > 0,
        myReaction:
          actor.source === 'SCHOOL' ? post.reactions[0]?.type ?? null : null,
        reposted: false,
        createdAt: post.createdAt,
        school: post.school,
        schoolName: post.school.name,
        audience: post.audience,
        isBreaking: false,
      })),
      ...collegeRows.map((post) => ({
        id: post.id,
        communityId: post.authorId ? this.key('COLLEGE', String(post.authorId)) : null,
        isFollowing: false,
        isMe: false,
        source: 'COLLEGE',
        authorId: post.authorId,
        author: {
          id: post.authorId ? this.key('COLLEGE', String(post.authorId)) : null,
          name: post.authorName,
          role: post.authorRole,
          avatarUrl: post.authorAvatarUrl,
        },
        authorName: post.authorName,
        authorRole: post.authorRole,
        authorAvatarUrl: this.collegeMediaUrl(post.authorAvatarUrl),
        title: post.title,
        content: post.content ?? '',
        category: post.category ?? 'ALL',
        hashtags: null,
        mediaUrl: this.collegeMediaUrl(post.imageUrl ?? post.videoUrl),
        imageUrl: this.collegeMediaUrl(post.imageUrl),
        videoUrl: this.collegeMediaUrl(post.videoUrl),
        reactionsCount: Number(post.reactionsCount ?? 0),
        commentsCount: Number(post.commentsCount ?? 0),
        clapCount: Number(post.reactionsCount ?? 0),
        commentCount: Number(post.commentsCount ?? 0),
        repostCount: 0,
        clapped: false,
        reposted: false,
        createdAt: post.publishedAt ?? post.createdAt,
        school: { name: post.institutionName },
        schoolName: post.institutionName,
        audience: 'PUBLIC',
        isBreaking: post.isBreaking,
      })),
    ].sort((a, b) =>
      new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime() ||
      a.source.localeCompare(b.source) ||
      String(a.id).localeCompare(String(b.id)),
    );

    const posts: any[] = normalized.slice(skip, skip + take);
    const schoolPostKeys = posts
      .filter((post) => post.source === 'SCHOOL')
      .map((post) => this.key('SCHOOL', String(post.id)));
    if (schoolPostKeys.length) {
      const [engagementRows, ownSchoolClaps] = await Promise.all([
        this.prisma.querySchool<any[]>(
          `SELECT keys."postKey",
                  COUNT(claps.id)::int AS "clapCount",
                  COALESCE(BOOL_OR(claps."actorKey" = $2), false) AS mine,
                  (SELECT COUNT(*)::int FROM "CommunityPostCirculation" c
                   WHERE c."postKey" = keys."postKey") AS "circulationCount",
                  (SELECT COUNT(*)::int FROM "CommunityPostComment" cm
                   WHERE cm."postKey" = keys."postKey") AS "commentCount",
                  EXISTS (SELECT 1 FROM "CommunityPostCirculation" mine
                          WHERE mine."postKey" = keys."postKey" AND mine."actorKey" = $2) AS reposted
           FROM unnest($1::text[]) AS keys("postKey")
           LEFT JOIN "CommunityPostClap" claps ON claps."postKey" = keys."postKey"
           GROUP BY keys."postKey"`,
          schoolPostKeys, actor.key,
        ),
        actor.source === 'SCHOOL'
          ? this.prisma.reaction.findMany({
              where: { postId: { in: posts.filter((post) => post.source === 'SCHOOL').map((post) => String(post.id)) }, userId: actor.id },
              select: { postId: true },
            })
          : Promise.resolve([] as Array<{ postId: string }>),
      ]);
      const engagementByPost = new Map(engagementRows.map((row) => [String(row.postKey), row]));
      const ownClapIds = new Set(ownSchoolClaps.map((row) => row.postId));
      for (const post of posts) {
        if (post.source !== 'SCHOOL') continue;
        const postKey = this.key('SCHOOL', String(post.id));
        const engagement = engagementByPost.get(postKey);
        post.clapCount += Number(engagement?.clapCount ?? 0);
        post.commentCount += Number(engagement?.commentCount ?? 0);
        post.repostCount = Number(engagement?.circulationCount ?? 0);
        post.clapped = Boolean(engagement?.mine) || ownClapIds.has(String(post.id));
        post.reposted = Boolean(engagement?.reposted);
      }
    }

    const profileKeys = [...new Set(
      posts.map((post) => post.communityId).filter((key): key is string => Boolean(key)),
    )];
    if (profileKeys.length) {
      const edges = await this.prisma.communityFollow.findMany({
        where: { followerKey: actor.key, followingKey: { in: profileKeys } },
        select: { followingKey: true, status: true },
      });
      const follows = new Map(edges.map((edge) => [edge.followingKey, edge.status]));
      for (const post of posts) {
        post.isMe = post.communityId === actor.key;
        const status = post.communityId ? follows.get(post.communityId) : undefined;
        post.isFollowing = status === 'ACCEPTED';
        post.followStatus = status ?? null;
      }
    }

    const hasMore = normalized.length > skip + take;
    const lastPost = posts[posts.length - 1];
    const nextCursor = hasMore && lastPost
      ? Buffer.from(JSON.stringify({
          createdAt: new Date(lastPost.createdAt).toISOString(),
          source: lastPost.source,
          id: lastPost.id,
        })).toString('base64url')
      : null;
    return {
      posts,
      meta: {
        take,
        hasMore,
        nextCursor,
      },
    };
  }

  private async ensureSchoolPost(postId: string) {
    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true, status: true },
    });
    if (!post || post.status !== 'PUBLISHED') throw new NotFoundException('School post not found');
  }

  async clapSchoolPost(actor: CommunityActor, postId: string, on: boolean) {
    await this.ensureSchoolPost(postId);
    const postKey = this.key('SCHOOL', postId);
    if (on) {
      await this.prisma.executeSchool(
        `INSERT INTO "CommunityPostClap" (id, "postKey", "actorKey", "createdAt")
         VALUES ($1, $2, $3, NOW()) ON CONFLICT ("postKey", "actorKey") DO NOTHING`,
        `cpc_${randomUUID()}`, postKey, actor.key,
      );
    } else {
      await this.prisma.executeSchool(
        `DELETE FROM "CommunityPostClap" WHERE "postKey" = $1 AND "actorKey" = $2`,
        postKey, actor.key,
      );
      if (actor.source === 'SCHOOL') {
        await this.prisma.reaction.deleteMany({ where: { postId, userId: actor.id } });
      }
    }
    const [nativeCount, communityRows, ownRows] = await Promise.all([
      this.prisma.reaction.count({ where: { postId } }),
      this.prisma.querySchool<any[]>(
        `SELECT COUNT(*)::int AS count FROM "CommunityPostClap" WHERE "postKey" = $1`, postKey,
      ),
      this.prisma.querySchool<any[]>(
        `SELECT id FROM "CommunityPostClap" WHERE "postKey" = $1 AND "actorKey" = $2 LIMIT 1`, postKey, actor.key,
      ),
    ]);
    return {
      clapped: ownRows.length > 0 || (actor.source === 'SCHOOL' && await this.prisma.reaction.count({ where: { postId, userId: actor.id } }) > 0),
      clapCount: nativeCount + Number(communityRows[0]?.count ?? 0),
    };
  }

  async circulateSchoolPost(actor: CommunityActor, postId: string, on: boolean) {
    await this.ensureSchoolPost(postId);
    const postKey = this.key('SCHOOL', postId);
    if (on) {
      await this.prisma.executeSchool(
        `INSERT INTO "CommunityPostCirculation" (id, "postKey", "actorKey", "createdAt")
         VALUES ($1, $2, $3, NOW()) ON CONFLICT ("postKey", "actorKey") DO NOTHING`,
        `cps_${randomUUID()}`, postKey, actor.key,
      );
    } else {
      await this.prisma.executeSchool(
        `DELETE FROM "CommunityPostCirculation" WHERE "postKey" = $1 AND "actorKey" = $2`,
        postKey, actor.key,
      );
    }
    const [countRows, ownRows] = await Promise.all([
      this.prisma.querySchool<any[]>(
        `SELECT COUNT(*)::int AS count FROM "CommunityPostCirculation" WHERE "postKey" = $1`, postKey,
      ),
      this.prisma.querySchool<any[]>(
        `SELECT id FROM "CommunityPostCirculation" WHERE "postKey" = $1 AND "actorKey" = $2 LIMIT 1`, postKey, actor.key,
      ),
    ]);
    return { reposted: ownRows.length > 0, repostCount: Number(countRows[0]?.count ?? 0) };
  }

  async schoolPostComments(actor: CommunityActor, postId: string) {
    await this.ensureSchoolPost(postId);
    const postKey = this.key('SCHOOL', postId);
    const [nativeComments, communityRows] = await Promise.all([
      this.prisma.comment.findMany({
        where: { postId },
        include: { author: { select: { id: true, name: true, role: true, avatarUrl: true } } },
        orderBy: { createdAt: 'asc' },
      }),
      this.prisma.querySchool<any[]>(
        `SELECT id, "actorKey", content, "parentId", "createdAt"
         FROM "CommunityPostComment" WHERE "postKey" = $1 ORDER BY "createdAt" ASC`, postKey,
      ),
    ]);
    const items = nativeComments.map((comment) => ({
      id: comment.id,
      userId: `SCHOOL:${comment.authorId}`,
      content: comment.content,
      parentId: comment.parentId,
      createdAt: comment.createdAt,
      source: 'SCHOOL_NATIVE',
      canEdit: false,
      user: { id: `SCHOOL:${comment.author.id}`, name: comment.author.name, role: comment.author.role, avatarUrl: comment.author.avatarUrl },
    }));
    const communityItems = await Promise.all(communityRows.map(async (comment) => {
      const [source, ...idParts] = String(comment.actorKey).split(':');
      const user = await this.resolveProfile(source as CommunitySource, idParts.join(':'));
      return {
        id: String(comment.id),
        userId: String(comment.actorKey),
        content: String(comment.content),
        parentId: comment.parentId ? String(comment.parentId) : null,
        createdAt: comment.createdAt,
        source: 'COMMUNITY',
        canEdit: String(comment.actorKey) === actor.key,
        user: user ? { id: String(comment.actorKey), name: user.name, role: user.role, avatarUrl: user.avatarUrl } : null,
      };
    }));
    const byId = new Map<string, any>();
    for (const item of [...items, ...communityItems]) byId.set(item.id, { ...item, replyCount: 0, replies: [] });
    const roots: any[] = [];
    for (const item of byId.values()) {
      const parent = item.parentId ? byId.get(item.parentId) : null;
      if (parent) {
        parent.replies.push(item);
        parent.replyCount += 1;
      } else {
        roots.push(item);
      }
    }
    return roots;
  }

  async addSchoolPostComment(actor: CommunityActor, postId: string, rawContent: unknown, parentId?: string) {
    await this.ensureSchoolPost(postId);
    const content = typeof rawContent === 'string' ? rawContent.trim() : '';
    if (!content || content.length > 2000) throw new BadRequestException('Comment must be between 1 and 2000 characters');
    const postKey = this.key('SCHOOL', postId);
    if (parentId) {
      const parent = await this.prisma.querySchool<any[]>(
        `SELECT id FROM "CommunityPostComment" WHERE id = $1 AND "postKey" = $2 LIMIT 1`, parentId, postKey,
      );
      if (!parent.length) throw new BadRequestException('Reply target was not found');
    }
    const id = `cpc_${randomUUID()}`;
    await this.prisma.executeSchool(
      `INSERT INTO "CommunityPostComment" (id, "postKey", "actorKey", content, "parentId", "createdAt", "updatedAt")
       VALUES ($1, $2, $3, $4, $5, NOW(), NOW())`,
      id, postKey, actor.key, content, parentId ?? null,
    );
    return {
      id, userId: actor.key, content, parentId: parentId ?? null,
      createdAt: new Date(), source: 'COMMUNITY', canEdit: true, replyCount: 0, replies: [],
      user: { id: actor.key, name: actor.name, role: actor.role },
    };
  }

  async updateCommunityComment(actor: CommunityActor, id: string, rawContent: unknown) {
    const content = typeof rawContent === 'string' ? rawContent.trim() : '';
    if (!content || content.length > 2000) throw new BadRequestException('Comment must be between 1 and 2000 characters');
    const updated = await this.prisma.querySchool<any[]>(
      `UPDATE "CommunityPostComment" SET content = $1, "updatedAt" = NOW()
       WHERE id = $2 AND "actorKey" = $3 RETURNING id`, content, id, actor.key,
    );
    if (!updated.length) throw new ForbiddenException('You can only edit your own comment');
    return { success: true };
  }

  async deleteCommunityComment(actor: CommunityActor, id: string) {
    const deleted = await this.prisma.querySchool<any[]>(
      `DELETE FROM "CommunityPostComment" WHERE id = $1 AND "actorKey" = $2 RETURNING id`, id, actor.key,
    );
    if (!deleted.length) throw new ForbiddenException('You can only delete your own comment');
    return { success: true };
  }

  async discoveryCareers(actor: CommunityActor, sourceFilter?: CommunitySource) {
    const schoolViewerId = actor.source === 'SCHOOL' ? actor.id : '__no_school_user__';
    const collegeViewerId = actor.source === 'COLLEGE' ? actor.id : '__no_college_user__';
    const [schoolJobs, collegeJobs] = await Promise.all([
      sourceFilter === 'COLLEGE' ? Promise.resolve([]) : this.prisma.querySchool<any[]>(
        `SELECT j.id, j.title, j.description, j."salaryMin", j."salaryMax",
                j."salaryRange", j.experience, j.type, j.urgent, j.requirements,
                j."createdAt", COALESCE(s.name, '') AS "institutionName",
                EXISTS (SELECT 1 FROM "SavedJob" sj
                        WHERE sj."jobId" = j.id AND sj."userId" = $1) AS "isSaved"
         FROM "Job" j LEFT JOIN "School" s ON s.id = j."schoolId"
         ORDER BY j.urgent DESC, j."createdAt" DESC LIMIT 250`,
        schoolViewerId,
      ),
      sourceFilter === 'SCHOOL' ? Promise.resolve([]) : this.collegeRowsOrEmpty(
        `SELECT j.id, j.title, j.description, j."salaryMin", j."salaryMax",
                j."salaryRange", j.experience, j.type, j.urgent, j.requirements,
                j."createdAt", COALESCE(c.name, '') AS "institutionName",
                EXISTS (SELECT 1 FROM "JobSave" js
                        WHERE js."jobId" = j.id AND js."userId" = $1) AS "isSaved"
         FROM "CollegeJob" j LEFT JOIN "College" c ON c.id = j."collegeId"
         ORDER BY j.urgent DESC, j."createdAt" DESC LIMIT 250`,
        collegeViewerId,
      ),
    ]);

    const normalize = (rows: any[], source: CommunitySource) => rows.map((row) => ({
      id: this.key(source, String(row.id)),
      source,
      title: row.title,
      description: row.description ?? '',
      salaryMin: Number(row.salaryMin ?? 0),
      salaryMax: Number(row.salaryMax ?? 0),
      salaryRange: row.salaryRange ?? '',
      experience: row.experience ?? '',
      type: row.type ?? '',
      urgent: row.urgent === true,
      requirements: Array.isArray(row.requirements) ? row.requirements : [],
      isSaved: row.isSaved === true,
      hasApplied: false,
      createdAt: new Date(row.createdAt).toISOString(),
      schoolName: source === 'SCHOOL' ? row.institutionName : '',
      collegeName: source === 'COLLEGE' ? row.institutionName : '',
      institutionName: row.institutionName,
      isOwned: false,
    }));

    return [
      ...normalize(schoolJobs, 'SCHOOL'),
      ...normalize(collegeJobs, 'COLLEGE'),
    ].sort((a, b) => Number(b.urgent) - Number(a.urgent)
      || new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime());
  }

  async discoveryEvents(actor: CommunityActor, category?: string, sourceFilter?: CommunitySource) {
    const schoolViewerId = actor.source === 'SCHOOL' ? actor.id : '__no_school_user__';
    const collegeViewerId = actor.source === 'COLLEGE' ? actor.id : '__no_college_user__';
    const [schoolResult, collegeResult] = await Promise.allSettled([
      sourceFilter === 'COLLEGE' ? Promise.resolve([]) : this.prisma.querySchool<any[]>(
        `SELECT e.id, e."schoolId" AS "institutionId", e."createdById",
                e.title, e.category, COALESCE(e.description, '') AS description,
                e.location, e."startAt", e."endAt", e.attendees,
                COALESCE(s.name, '') AS "institutionName",
                EXISTS (SELECT 1 FROM "Rsvp" r
                        WHERE r."eventId" = e.id AND r."userId" = $1) AS rsvp
         FROM "Event" e LEFT JOIN "School" s ON s.id = e."schoolId"
         WHERE ($2 = '' OR e.category = $2)
         ORDER BY e."startAt" ASC LIMIT 500`,
        schoolViewerId,
        category?.trim() ?? '',
      ),
      sourceFilter === 'SCHOOL' ? Promise.resolve([]) : this.prisma.queryCollege<any[]>(
        `SELECT e.id, e."collegeId" AS "institutionId", e."createdById",
                e.title, e.category, COALESCE(e.description, '') AS description,
                e.location, e."startAt", e."endAt",
                COUNT(r.id)::int AS attendees,
                COALESCE(c.name, '') AS "institutionName",
                COALESCE(bool_or(r."userId" = $1), false) AS rsvp
         FROM "CollegeEvent" e
         LEFT JOIN "College" c ON c.id = e."collegeId"
         LEFT JOIN "EventRsvp" r ON r."eventId" = e.id
         WHERE ($2 = '' OR e.category = $2)
         GROUP BY e.id, e."collegeId", e."createdById", c.name
         ORDER BY e."startAt" ASC LIMIT 500`,
        collegeViewerId,
        category?.trim() ?? '',
      ),
    ]);

    const requestedResults = [
      { source: 'SCHOOL', requested: sourceFilter !== 'COLLEGE', result: schoolResult },
      { source: 'COLLEGE', requested: sourceFilter !== 'SCHOOL', result: collegeResult },
    ].filter((entry) => entry.requested);
    const failures = requestedResults.filter((entry) => entry.result.status === 'rejected');
    const available = requestedResults.filter((entry) => entry.result.status === 'fulfilled');

    for (const failure of failures) {
      this.logger.warn(
        `${failure.source} event query failed.`,
      );
    }
    if (available.length === 0 && failures.length > 0) {
      throw (failures[0].result as PromiseRejectedResult).reason;
    }

    const schoolEvents = schoolResult.status === 'fulfilled' ? schoolResult.value : [];
    const collegeEvents = collegeResult.status === 'fulfilled' ? collegeResult.value : [];

    const events = [
      ...schoolEvents.map((row) => ({ row, source: 'SCHOOL' as CommunitySource })),
      ...collegeEvents.map((row) => ({ row, source: 'COLLEGE' as CommunitySource })),
    ];
    const eventKeys = events.map(({ row, source }) => this.key(source, String(row.id)));
    let communityRsvps: any[] = [];
    if (eventKeys.length) {
      try {
        communityRsvps = await this.prisma.querySchool<any[]>(
          `SELECT "eventKey", "actorKey" FROM "CommunityEventRsvp"
           WHERE "eventKey" = ANY($1::text[])`, eventKeys);
      } catch (error) {
        // Event listings can still be shown when the shared RSVP table has
        // not been migrated yet; native attendee counts remain available.
        this.logger.warn(`Shared event RSVP counts could not be loaded: ${String(error)}`);
      }
    }
    const rsvpsByEvent = new Map<string, string[]>();
    for (const rsvp of communityRsvps) {
      const current = rsvpsByEvent.get(rsvp.eventKey) ?? [];
      current.push(rsvp.actorKey);
      rsvpsByEvent.set(rsvp.eventKey, current);
    }

    const normalize = (row: any, source: CommunitySource) => {
      const eventKey = this.key(source, String(row.id));
      const sharedRsvps = rsvpsByEvent.get(eventKey) ?? [];
      return {
      id: eventKey,
      source,
      title: row.title,
      category: row.category ?? '',
      description: row.description ?? '',
      location: row.location ?? '',
      startAt: new Date(row.startAt).toISOString(),
      endAt: new Date(row.endAt).toISOString(),
      attendees: Number(row.attendees ?? 0) + sharedRsvps.length,
      rsvp: row.rsvp === true || sharedRsvps.includes(actor.key),
      canManageRegistrations: this.canManageEventRegistrations(actor, source, row),
      isPast: new Date(row.endAt).getTime() < Date.now(),
      schoolName: source === 'SCHOOL' ? row.institutionName : '',
      collegeName: source === 'COLLEGE' ? row.institutionName : '',
      institutionName: row.institutionName,
    };
    };

    return events
      .map(({ row, source }) => normalize(row, source))
      .sort((a, b) => new Date(a.startAt).getTime() - new Date(b.startAt).getTime());
  }

  async gamesLeaderboard(actor: CommunityActor) {
    const [schoolRows, collegeRows] = await Promise.all([
      this.prisma.querySchool<any[]>(
        `SELECT gs."userId", u.name, u."avatarUrl", COALESCE(s.name, '') AS "institutionName",
                SUM(gs.score)::int AS "totalScore"
         FROM "GameScore" gs
         JOIN "User" u ON u.id = gs."userId"
         LEFT JOIN "School" s ON s.id = u."schoolId"
         GROUP BY gs."userId", u.name, u."avatarUrl", s.name
         ORDER BY SUM(gs.score) DESC, u.name ASC
         LIMIT 40`,
      ),
      this.collegeRowsOrEmpty(
        `SELECT gs."userId", u.name, u."avatarUrl", COALESCE(c.name, '') AS "institutionName",
                SUM(gs.score)::int AS "totalScore"
         FROM "GameScore" gs
         JOIN "User" u ON u.id = gs."userId"
         LEFT JOIN "College" c ON c.id = u."collegeId"
         GROUP BY gs."userId", u.name, u."avatarUrl", c.name
         ORDER BY SUM(gs.score) DESC, u.name ASC
         LIMIT 40`,
      ),
    ]);
    return [...schoolRows.map((row) => ({ ...row, source: 'SCHOOL' as const })),
      ...collegeRows.map((row) => ({ ...row, source: 'COLLEGE' as const }))]
      .map((row) => ({
        rank: 0,
        userId: this.key(row.source, String(row.userId)),
        name: String(row.name ?? 'Unknown'),
        avatarUrl: row.avatarUrl ?? null,
        institutionName: String(row.institutionName ?? ''),
        source: row.source,
        totalScore: Number(row.totalScore ?? 0),
        isMe: this.key(row.source, String(row.userId)) === actor.key,
      }))
      .sort((a, b) => b.totalScore - a.totalScore || a.name.localeCompare(b.name))
      .slice(0, 20)
      .map((row, index) => ({ ...row, rank: index + 1 }));
  }

  async dailyGamesLeaderboard(actor: CommunityActor) {
    const [schoolRows, collegeRows] = await Promise.all([
      this.prisma.querySchool<any[]>(
        `SELECT a."userId", u.name, u."avatarUrl", COALESCE(s.name, '') AS "institutionName",
                a."pointsEarned", a."createdAt"
         FROM "DailyChallengeAttempt" a
         JOIN "DailyChallenge" d ON d.id = a."challengeId"
         JOIN "User" u ON u.id = a."userId"
         LEFT JOIN "School" s ON s.id = u."schoolId"
         WHERE d.date = CURRENT_DATE AND a.solved = true
         ORDER BY a."pointsEarned" DESC, a."createdAt" ASC
         LIMIT 50`,
      ),
      this.collegeRowsOrEmpty(
        `SELECT a."userId", u.name, u."avatarUrl", COALESCE(c.name, '') AS "institutionName",
                a."pointsEarned", a."createdAt"
         FROM "DailyChallengeAttempt" a
         JOIN "DailyChallenge" d ON d.id = a."challengeId"
         JOIN "User" u ON u.id = a."userId"
         LEFT JOIN "College" c ON c.id = u."collegeId"
         WHERE d.date = CURRENT_DATE AND a.solved = true
         ORDER BY a."pointsEarned" DESC, a."createdAt" ASC
         LIMIT 50`,
      ),
    ]);
    return [...schoolRows.map((row) => ({ ...row, source: 'SCHOOL' as const })),
      ...collegeRows.map((row) => ({ ...row, source: 'COLLEGE' as const }))]
      .map((row) => ({
        rank: 0,
        userId: this.key(row.source, String(row.userId)),
        name: String(row.name ?? 'Unknown'),
        avatarUrl: row.avatarUrl ?? null,
        institutionName: String(row.institutionName ?? ''),
        source: row.source,
        pointsEarned: Number(row.pointsEarned ?? 0),
        solvedAt: row.createdAt,
        isMe: this.key(row.source, String(row.userId)) === actor.key,
      }))
      .sort((a, b) => b.pointsEarned - a.pointsEarned || new Date(a.solvedAt).getTime() - new Date(b.solvedAt).getTime())
      .slice(0, 20)
      .map((row, index) => ({ ...row, rank: index + 1 }));
  }

  async setEventRsvp(actor: CommunityActor, source: CommunitySource, id: string, on: boolean) {
    // Confirm the namespaced event exists before accepting attendance.
    await this.discoveryEvent(actor, source, id);
    const eventKey = this.key(source, id);

    // Preserve existing same-campus registrations and avoid counting one user twice.
    let hasNativeRsvp = false;
    if (actor.source === source) {
      const rows = source === 'SCHOOL'
        ? await this.prisma.querySchool<any[]>(
            `SELECT 1 FROM "Rsvp" WHERE "eventId" = $1 AND "userId" = $2 LIMIT 1`, id, actor.id)
        : await this.prisma.queryCollege<any[]>(
            `SELECT 1 FROM "EventRsvp" WHERE "eventId" = $1 AND "userId" = $2 LIMIT 1`, id, actor.id);
      hasNativeRsvp = rows.length > 0;
    }

    if (on && !hasNativeRsvp) {
      await this.prisma.executeSchool(
        `INSERT INTO "CommunityEventRsvp" ("id", "eventKey", "actorKey")
         VALUES ($1, $2, $3) ON CONFLICT ("eventKey", "actorKey") DO NOTHING`,
        randomUUID(), eventKey, actor.key);
    } else {
      await this.prisma.executeSchool(
        `DELETE FROM "CommunityEventRsvp" WHERE "eventKey" = $1 AND "actorKey" = $2`,
        eventKey, actor.key);
      if (!on && actor.source === source) {
        if (source === 'SCHOOL') {
          await this.prisma.executeSchool(
            `DELETE FROM "Rsvp" WHERE "eventId" = $1 AND "userId" = $2`, id, actor.id);
        } else {
          await this.prisma.executeCollege(
            `DELETE FROM "EventRsvp" WHERE "eventId" = $1 AND "userId" = $2`, id, actor.id);
        }
      }
    }

    return this.discoveryEvent(actor, source, id);
  }

  async eventAttendees(actor: CommunityActor, source: CommunitySource, id: string) {
    await this.discoveryEvent(actor, source, id);

    const nativeRows = source === 'SCHOOL'
      ? await this.prisma.querySchool<any[]>(
          `SELECT r."userId", r."fullName"
           FROM "Rsvp" r
           WHERE r."eventId" = $1
           ORDER BY r."createdAt" ASC`, id)
      : await this.prisma.queryCollege<any[]>(
          `SELECT r."userId", u.name AS "fullName"
           FROM "EventRsvp" r
           JOIN "User" u ON u.id = r."userId"
           WHERE r."eventId" = $1
           ORDER BY r."createdAt" ASC`, id);

    let sharedRows: any[] = [];
    try {
      sharedRows = await this.prisma.querySchool<any[]>(
        `SELECT "actorKey", "createdAt" FROM "CommunityEventRsvp"
         WHERE "eventKey" = $1 ORDER BY "createdAt" ASC`, this.key(source, id));
    } catch {
      // Native event registrations can still be shown if shared RSVP storage
      // is unavailable or its migration has not been applied yet.
      this.logger.warn('Shared event attendee records are unavailable.');
    }

    const attendeesByKey = new Map<string, { actorKey: string; fullName?: string }>();
    for (const registration of nativeRows) {
      const actorKey = this.key(source, String(registration.userId));
      attendeesByKey.set(actorKey, {
        actorKey,
        fullName: registration.fullName ? String(registration.fullName) : undefined,
      });
    }
    for (const rsvp of sharedRows) {
      const actorKey = String(rsvp.actorKey);
      if (!attendeesByKey.has(actorKey)) attendeesByKey.set(actorKey, { actorKey });
    }

    const attendees = await Promise.all([...attendeesByKey.values()].map(async (attendee) => {
      const [profileSource, ...profileId] = attendee.actorKey.split(':');
      if (profileSource !== 'SCHOOL' && profileSource !== 'COLLEGE') return null;
      const profile = await this.resolveProfile(profileSource, profileId.join(':'));
      return profile ? {
        userId: attendee.actorKey,
        name: attendee.fullName ?? profile.name,
        avatarUrl: profile.avatarUrl ?? null,
        role: profile.role,
        isMe: attendee.actorKey === actor.key,
      } : null;
    }));
    return attendees.filter((attendee) => attendee !== null);
  }

  async eventRegistrations(actor: CommunityActor, source: CommunitySource, id: string) {
    let event: any;
    let nativeRegistrations: any[] = [];

    if (source === 'SCHOOL') {
      const events = await this.prisma.querySchool<any[]>(
        `SELECT e.id, e.title, e."schoolId" AS "institutionId", e."createdById"
         FROM "Event" e WHERE e.id = $1 LIMIT 1`, id);
      event = events[0];
      if (!event) throw new NotFoundException('Event not found');
      if (!this.canManageEventRegistrations(actor, source, event)) {
        throw new ForbiddenException('Only the event organizer or school administrators can view registrations');
      }
      nativeRegistrations = await this.prisma.querySchool<any[]>(
        `SELECT r.id AS "registrationId", r."userId",
                COALESCE(r."fullName", u.name) AS name,
                COALESCE(r.email, u.email) AS email,
                COALESCE(r.phone, u.phone, '') AS phone,
                COALESCE(s.name, '') AS "institutionName",
                COALESCE(s.pincode, '') AS pincode,
                u.role::text AS role, r."createdAt" AS "registeredAt"
         FROM "Rsvp" r
         JOIN "User" u ON u.id = r."userId"
         LEFT JOIN "School" s ON s.id = u."schoolId"
         WHERE r."eventId" = $1
         ORDER BY r."createdAt" DESC`, id);
    } else {
      const events = await this.prisma.queryCollege<any[]>(
        `SELECT e.id, e.title, e."collegeId" AS "institutionId", e."createdById"
         FROM "CollegeEvent" e WHERE e.id = $1 LIMIT 1`, id);
      event = events[0];
      if (!event) throw new NotFoundException('Event not found');
      if (!this.canManageEventRegistrations(actor, source, event)) {
        throw new ForbiddenException('Only the event poster or college administrators can view registrations');
      }
      nativeRegistrations = await this.prisma.queryCollege<any[]>(
        `SELECT r.id AS "registrationId", r."userId", u.name,
                u.email, COALESCE(st.phone, sf.phone, '') AS phone,
                COALESCE(c.name, '') AS "institutionName",
                COALESCE(c.pincode, '') AS pincode,
                u.role::text AS role, r."createdAt" AS "registeredAt"
         FROM "EventRsvp" r
         JOIN "User" u ON u.id = r."userId"
         LEFT JOIN "Student" st ON st."userId" = u.id
         LEFT JOIN "Staff" sf ON sf."userId" = u.id
         JOIN "CollegeEvent" e ON e.id = r."eventId"
         LEFT JOIN "College" c ON c.id = e."collegeId"
         WHERE r."eventId" = $1
         ORDER BY r."createdAt" DESC`, id);
    }

    const sharedRows = await this.prisma.querySchool<any[]>(
      `SELECT "actorKey", "createdAt" AS "registeredAt"
       FROM "CommunityEventRsvp" WHERE "eventKey" = $1
       ORDER BY "createdAt" DESC`, this.key(source, id));
    const nativeKeys = new Set(nativeRegistrations.map((registration) =>
      this.key(source, String(registration.userId))));
    const sharedRegistrations = await Promise.all(sharedRows.map(async (rsvp) => {
      const [profileSource, ...profileId] = String(rsvp.actorKey).split(':');
      if (profileSource !== 'SCHOOL' && profileSource !== 'COLLEGE') return null;
      const actorKey = String(rsvp.actorKey);
      if (nativeKeys.has(actorKey)) return null;
      const profile = await this.resolveProfile(profileSource, profileId.join(':'));
      if (!profile) return null;
      return {
        registrationId: actorKey,
        userId: actorKey,
        name: profile.name ?? 'Attendee',
        email: profile.email ?? '',
        phone: profile.phone ?? '',
        institutionName: profile.institutionName ?? '',
        pincode: profile.pincode ?? '',
        role: profile.role ?? 'STUDENT',
        registeredAt: rsvp.registeredAt,
      };
    }));

    const registrations = [...nativeRegistrations, ...sharedRegistrations.filter((row) => row !== null)]
      .sort((a, b) => new Date(b.registeredAt).getTime() - new Date(a.registeredAt).getTime());
    return {
      event: { id: event.id, source, title: event.title },
      totalRegistrations: registrations.length,
      registrations,
    };
  }

  async discoveryCareer(actor: CommunityActor, source: CommunitySource, id: string) {
    const career = (await this.discoveryCareers(actor))
      .find((item) => item.id === this.key(source, id));
    if (!career) throw new NotFoundException('Career opportunity not found');
    return career;
  }

  async toggleCareerSave(
    actor: CommunityActor,
    source: CommunitySource,
    id: string,
  ) {
    await this.discoveryCareer(actor, source, id);
    if (actor.source !== source) {
      throw new ForbiddenException(
        'Sign in to the job posting institution to save this job.',
      );
    }

    if (source === 'SCHOOL') {
      return this.institutionContext.run('SCHOOL', async () => {
        const existing = await this.prisma.savedJob.findUnique({
          where: { jobId_userId: { jobId: id, userId: actor.id } },
          select: { id: true },
        });
        if (existing) {
          await this.prisma.savedJob.delete({ where: { id: existing.id } });
          return { saved: false };
        }
        await this.prisma.savedJob.create({
          data: { jobId: id, userId: actor.id },
        });
        return { saved: true };
      });
    }

    const existing = await this.prisma.queryCollege<any[]>(
      `SELECT id FROM "JobSave" WHERE "jobId" = $1 AND "userId" = $2 LIMIT 1`,
      id,
      actor.id,
    );
    if (existing.length) {
      await this.prisma.executeCollege(
        `DELETE FROM "JobSave" WHERE "jobId" = $1 AND "userId" = $2`,
        id,
        actor.id,
      );
      return { saved: false };
    }

    await this.prisma.executeCollege(
      `INSERT INTO "JobSave" (id, "jobId", "userId", "createdAt") VALUES ($1, $2, $3, NOW())`,
      randomUUID(),
      id,
      actor.id,
    );
    return { saved: true };
  }

  async applyForCareer(
    actor: CommunityActor,
    source: CommunitySource,
    id: string,
    body: any,
  ) {
    await this.discoveryCareer(actor, source, id);
    if (source !== 'COLLEGE') {
      throw new BadRequestException(
        'School career applications must use the school careers endpoint.',
      );
    }

    const applicantName = String(body?.applicantName ?? actor.name).trim();
    const applicantEmail = String(body?.applicantEmail ?? actor.email).trim();
    const resumeUrl = String(body?.resumeUrl ?? '').trim();
    if (!applicantName || !applicantEmail || !resumeUrl) {
      throw new BadRequestException(
        'Applicant name, email, and resume are required.',
      );
    }

    const duplicate = await this.prisma.queryCollege<any[]>(
      `SELECT id FROM "JobApplication"
       WHERE "jobId" = $1 AND lower("applicantEmail") = lower($2)
       LIMIT 1`,
      id,
      applicantEmail,
    );
    if (duplicate.length) {
      throw new ConflictException(
        'An application has already been submitted for this job.',
      );
    }

    const collegeUser = actor.source === 'COLLEGE'
      ? await this.prisma.queryCollege<any[]>(
          `SELECT id FROM "User" WHERE id = $1 LIMIT 1`,
          actor.id,
        )
      : [];
    const applicationId = randomUUID();
    await this.prisma.executeCollege(
      `INSERT INTO "JobApplication"
        (id, "jobId", "userId", "applicantName", "applicantEmail", "applicantPhone", experience, linkedin, "resumeUrl", status, "createdAt")
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'PENDING', NOW())`,
      applicationId,
      id,
      collegeUser.length ? actor.id : null,
      applicantName,
      applicantEmail,
      body?.applicantPhone ? String(body.applicantPhone).trim() : null,
      body?.experience ? String(body.experience).trim() : null,
      body?.linkedin ? String(body.linkedin).trim() : null,
      resumeUrl,
    );
    return {
      success: true,
      applicationId,
      message: 'Application submitted successfully.',
    };
  }

  async discoveryEvent(actor: CommunityActor, source: CommunitySource, id: string) {
    const event = (await this.discoveryEvents(actor))
      .find((item) => item.id === this.key(source, id));
    if (!event) throw new NotFoundException('Event not found');
    return event;
  }

  async searchProfiles(search = '', viewer: CommunityActor) {
    const term = search.trim();
    const [schoolUsers, collegeUsers] = await Promise.all([
      this.prisma.user.findMany({
        where: {
          status: { not: 'BLOCKED' },
          ...(term ? { OR: [{ name: { contains: term, mode: 'insensitive' } }, { email: { contains: term, mode: 'insensitive' } }] } : {}),
        },
        select: {
          id: true, name: true, email: true, role: true, avatarUrl: true, bio: true,
          school: { select: { name: true } },
        },
        take: 50,
        orderBy: { name: 'asc' },
      }),
      this.prisma.queryCollege<any[]>(
        `SELECT id, name, email, role::text AS role, "avatarUrl", c.name AS "institutionName"
         FROM "User" u LEFT JOIN "College" c ON c.id = u."collegeId"
         WHERE u."isActive" = true AND ($1 = '' OR u.name ILIKE '%' || $1 || '%' OR u.email ILIKE '%' || $1 || '%')
         UNION ALL
         SELECT a.id, a.name, a.email, a.role::text AS role, NULL::text AS "avatarUrl", c.name AS "institutionName"
         FROM "CollegeAdmin" a LEFT JOIN "College" c ON c.id = a."collegeId"
         WHERE ($1 = '' OR a.name ILIKE '%' || $1 || '%' OR a.email ILIKE '%' || $1 || '%')
         LIMIT 50`,
        term,
      ),
    ]);
    const profiles = [
      ...schoolUsers.map((user) => ({ ...user, communityId: this.key('SCHOOL', user.id), source: 'SCHOOL', institutionName: user.school.name })),
      ...collegeUsers.map((user) => ({ ...user, communityId: this.key('COLLEGE', user.id), source: 'COLLEGE' })),
    ];
    const keys = profiles.map((profile) => profile.communityId);
    const edges = keys.length
      ? await this.prisma.communityFollow.findMany({
          where: { followerKey: viewer.key, followingKey: { in: keys } },
          select: { followingKey: true, status: true },
        })
      : [];
    const follows = new Map(edges.map((edge) => [edge.followingKey, edge.status]));
    return profiles.map((profile) => ({
      ...profile,
      isFollowing: follows.get(profile.communityId) === 'ACCEPTED',
      followStatus: follows.get(profile.communityId) ?? null,
      isMe: viewer.key === profile.communityId,
    }));
  }

  async profile(source: CommunitySource, id: string, viewer: CommunityActor) {
    const profile = await this.resolveProfile(source, id);
    if (!profile) throw new NotFoundException('Profile not found');
    if (source === 'SCHOOL') await this.importLegacySchoolFollows(id);
    const key = this.key(source, id);
    const [followersCount, followingCount, following] = await Promise.all([
      this.prisma.communityFollow.count({ where: { followingKey: key, status: 'ACCEPTED' } }),
      this.prisma.communityFollow.count({ where: { followerKey: key, status: 'ACCEPTED' } }),
      this.prisma.communityFollow.findUnique({ where: { followerKey_followingKey: { followerKey: viewer.key, followingKey: key } }, select: { id: true, status: true } }),
    ]);
    return { ...profile, communityId: key, followersCount, followingCount, isFollowing: following?.status === 'ACCEPTED', followStatus: following?.status ?? null, isMe: viewer.key === key };
  }

  async setFollow(actor: CommunityActor, source: CommunitySource, targetId: string, on: boolean) {
    const followingKey = this.key(source, targetId);
    if (actor.key === followingKey) throw new BadRequestException('You cannot follow yourself');
    const target = await this.resolveProfile(source, targetId);
    if (!target) throw new NotFoundException('Profile not found');
    if (on) {
      const status = source === 'COLLEGE' ? 'PENDING' : 'ACCEPTED';
      const created = await this.prisma.communityFollow.createMany({
        data: [{ followerKey: actor.key, followingKey, status }],
        skipDuplicates: true,
      });
      if (created.count > 0) {
        await this.institutionContext.run(source, () =>
          this.notifications.createNotification({
            recipientId: targetId,
            type: status === 'PENDING' ? 'FOLLOW_REQUEST' : 'FOLLOW',
            title: status === 'PENDING' ? 'New follow request' : 'New follower',
            message: status === 'PENDING'
              ? `${actor.name} requested to follow you.`
              : `${actor.name} started following you.`,
            entityId: actor.key,
            entityType: 'USER',
          }),
        );
      }
    } else {
      await this.prisma.communityFollow.deleteMany({ where: { followerKey: actor.key, followingKey } });
      if (actor.source === source) {
        await this.institutionContext.run(source, () =>
          this.prisma.follow.deleteMany({
            where: { followerId: actor.id, followingId: targetId },
          }),
        );
      }
    }
    return this.profile(source, targetId, actor);
  }

  async followList(source: CommunitySource, id: string, direction: 'followers' | 'following') {
    if (source === 'SCHOOL') await this.importLegacySchoolFollows(id);
    const profileKey = this.key(source, id);
    const edges = await this.prisma.communityFollow.findMany({
      where: direction === 'followers'
        ? { followingKey: profileKey, status: 'ACCEPTED' }
        : { followerKey: profileKey, status: 'ACCEPTED' },
      orderBy: { createdAt: 'desc' },
    });
    const keys = edges.map((edge) => direction === 'followers' ? edge.followerKey : edge.followingKey);
    return Promise.all(keys.map(async (key) => {
      const [profileSource, ...parts] = key.split(':');
      if ((profileSource !== 'SCHOOL' && profileSource !== 'COLLEGE') || !parts.length) return null;
      const profile = await this.resolveProfile(profileSource, parts.join(':'));
      return profile ? { ...profile, communityId: key, source: profileSource } : null;
    })).then((profiles) => profiles.filter(Boolean));
  }

  async followRequests(actor: CommunityActor) {
    if (actor.source !== 'COLLEGE') {
      throw new ForbiddenException('Only college members can manage college follow requests');
    }
    const requests = await this.prisma.communityFollow.findMany({
      where: { followingKey: actor.key, status: 'PENDING' },
      orderBy: { createdAt: 'desc' },
    });
    return Promise.all(requests.map(async (request) => {
      const [source, ...idParts] = request.followerKey.split(':');
      if ((source !== 'SCHOOL' && source !== 'COLLEGE') || !idParts.length) return null;
      const profile = await this.resolveProfile(source, idParts.join(':'));
      return profile
        ? { ...profile, communityId: request.followerKey, source, requestedAt: request.createdAt }
        : null;
    })).then((profiles) => profiles.filter(Boolean));
  }

  async respondToFollowRequest(
    actor: CommunityActor,
    followerSource: CommunitySource,
    followerId: string,
    accept: boolean,
  ) {
    if (actor.source !== 'COLLEGE') {
      throw new ForbiddenException('Only college members can manage college follow requests');
    }
    const followerKey = this.key(followerSource, followerId);
    const request = await this.prisma.communityFollow.findUnique({
      where: { followerKey_followingKey: { followerKey, followingKey: actor.key } },
    });
    if (!request || request.status !== 'PENDING') {
      throw new NotFoundException('Follow request not found');
    }
    if (accept) {
      await this.prisma.communityFollow.update({
        where: { id: request.id },
        data: { status: 'ACCEPTED' },
      });
      if (followerSource === 'SCHOOL') {
        await this.institutionContext.run('SCHOOL', () =>
          this.notifications.createNotification({
            recipientId: followerId,
            type: 'FOLLOW_ACCEPTED',
            title: 'Follow request accepted',
            message: `${actor.name} accepted your follow request.`,
            entityId: actor.key,
            entityType: 'USER',
          }),
        );
      }
    } else {
      await this.prisma.communityFollow.delete({ where: { id: request.id } });
    }
    return { success: true, accepted: accept };
  }

  async chatThreads(actor: CommunityActor) {
    const rows = await this.prisma.querySchool<any[]>(
      `SELECT DISTINCT ON (q."peerKey") q."peerKey", q.id, q.content,
              q."createdAt", q."senderKey",
              (SELECT COUNT(*)::int FROM "CommunityMessage" unread
               WHERE unread."senderKey" = q."peerKey"
                 AND unread."recipientKey" = $1 AND unread."readAt" IS NULL) AS unread
       FROM (
         SELECT m.id, m.content, m."createdAt", m."senderKey",
                CASE WHEN m."senderKey" = $1 THEN m."recipientKey" ELSE m."senderKey" END AS "peerKey"
         FROM "CommunityMessage" m
         WHERE m."senderKey" = $1 OR m."recipientKey" = $1
       ) q
       ORDER BY q."peerKey", q."createdAt" DESC`,
      actor.key,
    );
    const threads = await Promise.all(rows.map(async (row) => {
      const [source, ...idParts] = String(row.peerKey).split(':');
      if ((source !== 'SCHOOL' && source !== 'COLLEGE') || idParts.length === 0) return null;
      const profile = await this.resolveProfile(source, idParts.join(':'));
      if (!profile) return null;
      return {
        partnerId: row.peerKey,
        id: row.peerKey,
        name: profile.name,
        role: profile.role,
        partner: { id: row.peerKey, name: profile.name, role: profile.role },
        lastMessage: row.content,
        lastMessageAt: row.createdAt,
        unread: Number(row.unread ?? 0),
      };
    }));
    return threads.filter(Boolean);
  }

  async chatUnreadCount(actor: CommunityActor) {
    const rows = await this.prisma.querySchool<any[]>(
      `SELECT COUNT(*)::int AS count FROM "CommunityMessage"
       WHERE "recipientKey" = $1 AND "readAt" IS NULL`,
      actor.key,
    );
    return { count: Number(rows[0]?.count ?? 0) };
  }

  async chatMessages(actor: CommunityActor, source: CommunitySource, id: string) {
    const peerKey = this.key(source, id);
    const profile = await this.resolveProfile(source, id);
    if (!profile) throw new NotFoundException('Chat member not found');
    const rows = await this.prisma.querySchool<any[]>(
      `SELECT id, "senderKey", "recipientKey", content, "createdAt", "readAt"
       FROM "CommunityMessage"
       WHERE ("senderKey" = $1 AND "recipientKey" = $2)
          OR ("senderKey" = $2 AND "recipientKey" = $1)
       ORDER BY "createdAt" ASC`,
      actor.key,
      peerKey,
    );
    await this.markChatRead(actor, source, id);
    return rows.map((row) => ({
      id: row.id,
      senderId: row.senderKey,
      receiverId: row.recipientKey,
      content: row.content,
      createdAt: row.createdAt,
      readAt: row.readAt,
    }));
  }

  async sendChatMessage(actor: CommunityActor, source: CommunitySource, id: string, rawContent: unknown) {
    const peerKey = this.key(source, id);
    if (peerKey === actor.key) throw new BadRequestException('You cannot message yourself');
    const content = typeof rawContent === 'string' ? rawContent.trim() : '';
    if (!content || content.length > 4000) {
      throw new BadRequestException('Message must be between 1 and 4000 characters');
    }
    const profile = await this.resolveProfile(source, id);
    if (!profile) throw new NotFoundException('Chat member not found');
    const connected = await this.prisma.communityFollow.findFirst({
      where: {
        OR: [
          { followerKey: actor.key, followingKey: peerKey },
          { followerKey: peerKey, followingKey: actor.key },
        ],
      },
      select: { id: true },
    });
    if (!connected) throw new ForbiddenException('Follow this member before messaging');
    const rows = await this.prisma.querySchool<any[]>(
      `INSERT INTO "CommunityMessage" (id, "senderKey", "recipientKey", content, "createdAt")
       VALUES ($1, $2, $3, $4, NOW())
       RETURNING id, "senderKey", "recipientKey", content, "createdAt", "readAt"`,
      `cm_${randomUUID()}`,
      actor.key,
      peerKey,
      content,
    );
    const row = rows[0];
    return {
      id: row.id,
      senderId: row.senderKey,
      receiverId: row.recipientKey,
      content: row.content,
      createdAt: row.createdAt,
      readAt: row.readAt,
    };
  }

  async markChatRead(actor: CommunityActor, source: CommunitySource, id: string) {
    const peerKey = this.key(source, id);
    await this.prisma.executeSchool(
      `UPDATE "CommunityMessage" SET "readAt" = NOW()
       WHERE "senderKey" = $1 AND "recipientKey" = $2 AND "readAt" IS NULL`,
      peerKey,
      actor.key,
    );
    return { success: true };
  }

  private async resolveProfile(source: CommunitySource, id: string): Promise<any | null> {
    if (source === 'SCHOOL') {
      const user = await this.prisma.user.findUnique({
        where: { id },
        select: { id: true, name: true, email: true, phone: true, role: true, avatarUrl: true, bio: true, username: true, school: { select: { name: true, pincode: true } } },
      });
      return user ? { ...user, institutionName: user.school.name, pincode: user.school.pincode } : null;
    }
    const rows = await this.prisma.queryCollege<any[]>(
      `SELECT u.id, u.name, u.email, u.role::text AS role, u."avatarUrl",
              COALESCE(st.phone, sf.phone, '') AS phone, c.name AS "institutionName",
              COALESCE(c.pincode, '') AS pincode
       FROM "User" u
       LEFT JOIN "College" c ON c.id = u."collegeId"
       LEFT JOIN "Student" st ON st."userId" = u.id
       LEFT JOIN "Staff" sf ON sf."userId" = u.id
       WHERE u.id = $1
       UNION ALL
       SELECT a.id, a.name, a.email, a.role::text AS role, NULL::text AS "avatarUrl",
              ''::text AS phone, c.name AS "institutionName", COALESCE(c.pincode, '') AS pincode
       FROM "CollegeAdmin" a LEFT JOIN "College" c ON c.id = a."collegeId"
       WHERE a.id = $1
       LIMIT 1`,
      id,
    );
    return rows[0] ?? null;
  }
}
