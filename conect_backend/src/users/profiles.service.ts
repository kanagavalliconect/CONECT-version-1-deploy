
import {
  Injectable,
  NotFoundException,
  BadRequestException,
} from '@nestjs/common';

import { PrismaService } from '../database/prisma.service';
import { InstitutionContextService } from '../database/institution-context.service';
import { JwtUser } from '../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../modules/notifications/notifications.service';

@Injectable()
export class ProfilesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly institutionContext: InstitutionContextService,
    private readonly notifications: NotificationsService,
  ) {}

  private communityKey(source: 'SCHOOL' | 'COLLEGE', id: string) {
    return `${source}:${id}`;
  }

  private currentSource(): 'SCHOOL' | 'COLLEGE' {
    return this.institutionContext.current();
  }

  private async importLegacySchoolFollows(userId: string) {
    // Keep existing School/Public follows visible in the shared follow graph.
    // College and School identities are namespaced so their IDs cannot collide.
    const legacyFollows = await this.institutionContext.run('SCHOOL', () =>
      this.prisma.follow.findMany({
        where: { OR: [{ followerId: userId }, { followingId: userId }] },
        select: { followerId: true, followingId: true },
      }),
    );
    if (!legacyFollows.length) return;

    await this.prisma.communityFollow.createMany({
      data: legacyFollows.map((follow) => ({
        followerKey: this.communityKey('SCHOOL', follow.followerId),
        followingKey: this.communityKey('SCHOOL', follow.followingId),
      })),
      skipDuplicates: true,
    });
  }

  private getRoleAudience(role: string): string[] {
    const audiences: Record<string, string[]> = {
      STUDENT: ['ALL', 'STUDENTS'],
      COLLEGE_STUDENT: ['ALL', 'STUDENTS'],
      TEACHER: ['ALL', 'TEACHERS'],
      COLLEGE_FACULTY: ['ALL', 'TEACHERS'],
      PARENT: ['ALL', 'PARENTS'],
      ADMIN: ['ALL', 'ADMINS'],
      COLLEGE_ADMIN: ['ALL', 'ADMINS'],
      SUPER_ADMIN: ['ALL', 'ADMINS'],
      PUBLIC: ['ALL', 'PUBLIC'],
      STAFF: ['ALL', 'STAFF'],
    };

    return audiences[role] ?? ['ALL'];
  }

  // Common post visibility rules
  private getPostVisibilityFilter(viewer: JwtUser) {
    return [
      {
        audience: 'INSTITUTION',
        schoolId: viewer.schoolId,
      },
      {
        audience: { in: ['PUBLIC', 'PLATFORM'] },
        OR: [
          { targetAudience: null },
          {
            targetAudience: {
              in: this.getRoleAudience(viewer.role),
            },
          },
        ],
      },
    ];
  }


async searchUsers(search: string, viewer: JwtUser) {
  const searchTerm = (search ?? '')
    .trim()
    .replace(/^@/, '');

  if (searchTerm.length < 2) {
    throw new BadRequestException(
      'Enter at least 2 characters to search',
    );
  }

  const users = await this.prisma.user.findMany({
    where: {
      id: { not: viewer.id },
      status: 'ACTIVE',
      OR: [
        {
          username: {
            contains: searchTerm,
            mode: 'insensitive',
          },
        },
        {
          name: {
            contains: searchTerm,
            mode: 'insensitive',
          },
        },
      ],
    },
    select: {
      id: true,
      name: true,
      username: true,
      role: true,
      avatarUrl: true,
    },
    orderBy: {
      name: 'asc',
    },
    take: 25,
  });

  const userIds = users.map((user) => user.id);

  if (userIds.length === 0) {
    return [];
  }

  const [following, followers] = await Promise.all([
    this.prisma.follow.findMany({
      where: {
        followerId: viewer.id,
        followingId: { in: userIds },
      },
      select: { followingId: true },
    }),

    this.prisma.follow.findMany({
      where: {
        followingId: viewer.id,
        followerId: { in: userIds },
      },
      select: { followerId: true },
    }),
  ]);

  const followingIds = new Set(
    following.map((item) => item.followingId),
  );

  const followerIds = new Set(
    followers.map((item) => item.followerId),
  );

  return users.map((user) => {
    const isFollowing = followingIds.has(user.id);
    const followsYou = followerIds.has(user.id);

    return {
      ...user,
      isFollowing,
      followsYou,
      isMutual: isFollowing && followsYou,
    };
  });
}





  // Get user profile
  async getProfile(viewer: JwtUser, userId: string) {
    const source = this.currentSource();
    if (source === 'SCHOOL') {
      await this.importLegacySchoolFollows(userId);
    }

    const profile = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        name: true,
        username: true,
        role: true,
        avatarUrl: true,
        coverImageUrl: true,
        bio: true,
        schoolId: true,
        status: true,
      },
    });

    if (!profile || profile.status !== 'ACTIVE') {
      throw new NotFoundException('Profile not found');
    }

    const [
      postsCount,
      followersCount,
      followingCount,
      follow,
    ] = await Promise.all([
      this.prisma.post.count({
        where: {
          authorId: userId,
          status: 'PUBLISHED',
          author: { status: 'ACTIVE' },
          OR: this.getPostVisibilityFilter(viewer),
        },
      }),

      this.prisma.communityFollow.count({
        where: { followingKey: this.communityKey(source, userId) },
      }),

      this.prisma.communityFollow.count({
        where: { followerKey: this.communityKey(source, userId) },
      }),

      this.prisma.communityFollow.findUnique({
        where: {
          followerKey_followingKey: {
            followerKey: this.communityKey(this.currentSource(), viewer.id),
            followingKey: this.communityKey(source, userId),
          },
        },
        select: { id: true },
      }),
    ]);

    return {
      id: profile.id,
      name: profile.name,
      username: profile.username,
      role: profile.role,
      avatarUrl: profile.avatarUrl,
      coverImageUrl: profile.coverImageUrl,
      bio: profile.bio,

      isOwnProfile: viewer.id === userId,
      isFollowing: Boolean(follow),

      postsCount,
      followersCount,
      followingCount,
    };
  }

  // Update logged-in user's profile
  async updateMyProfile(
    viewer: JwtUser,
    body: {
      name?: string;
      username?: string;
      bio?: string;
      avatarUrl?: string;
      coverImageUrl?: string;
    },
  ) {
    const data: {
      name?: string;
      username?: string;
      bio?: string;
      avatarUrl?: string | null;
      coverImageUrl?: string | null;
    } = {};

    if (body.name !== undefined) {
      const name = body.name.trim();

      if (!name) {
        throw new BadRequestException('Name cannot be empty');
      }

      if (name.length > 100) {
        throw new BadRequestException('Name cannot exceed 100 characters');
      }

      data.name = name;
    }

    if (body.username !== undefined) {
      const username = body.username.trim().toLowerCase();

      if (!/^[a-z0-9_]{3,30}$/.test(username)) {
        throw new BadRequestException(
          'Username must be 3-30 characters and contain only letters, numbers, and underscores',
        );
      }

      const existing = await this.prisma.user.findFirst({
        where: {
          username,
          NOT: { id: viewer.id },
        },
        select: { id: true },
      });

      if (existing) {
        throw new BadRequestException('Username is already taken');
      }

      data.username = username;
    }

    if (body.bio !== undefined) {
      const bio = body.bio.trim();

      if (bio.length > 300) {
        throw new BadRequestException('Bio cannot exceed 300 characters');
      }

      data.bio = bio;
    }

    if (body.avatarUrl !== undefined) {
      data.avatarUrl = body.avatarUrl;
    }

    if (body.coverImageUrl !== undefined) {
      data.coverImageUrl = body.coverImageUrl;
    }

    if (Object.keys(data).length === 0) {
      throw new BadRequestException('No profile fields provided');
    }

    try {
      return await this.prisma.user.update({
        where: { id: viewer.id },
        data,
        select: {
          id: true,
          name: true,
          username: true,
          role: true,
          avatarUrl: true,
          coverImageUrl: true,
          bio: true,
        },
      });
    } catch (error: any) {
      if (error?.code === 'P2002') {
        throw new BadRequestException('Username is already taken');
      }

      throw error;
    }
  }


  // Follow a user
  async followUser(viewer: JwtUser, userId: string) {
    if (viewer.id === userId) {
      throw new BadRequestException('You cannot follow yourself');
    }

    const target = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, status: true },
    });

    if (!target || target.status !== 'ACTIVE') {
      throw new NotFoundException('User not found');
    }

    const source = this.currentSource();
    const followerKey = this.communityKey(source, viewer.id);
    const followingKey = this.communityKey(source, userId);
    const created = await this.prisma.communityFollow.createMany({
      data: [{ followerKey, followingKey }],
      skipDuplicates: true,
    });

    if (created.count > 0) {
      const follower = await this.prisma.user.findUnique({
        where: { id: viewer.id },
        select: { id: true, name: true, username: true },
      });
      if (follower) {
        await this.notifications.createNotification({
          recipientId: userId,
          actorId: viewer.id,
          type: 'FOLLOW',
          title: 'New follower',
          message: `${follower.name}${follower.username ? ` (@${follower.username})` : ''} started following you.`,
          entityId: followerKey,
          entityType: 'USER',
        });
      }
    }

    return {
      success: true,
      isFollowing: true,
    };
  }

  // Unfollow a user
  async unfollowUser(viewer: JwtUser, userId: string) {
    const source = this.currentSource();
    await this.prisma.communityFollow.deleteMany({
      where: {
        followerKey: this.communityKey(source, viewer.id),
        followingKey: this.communityKey(source, userId),
      },
    });

    if (source === 'SCHOOL') {
      await this.institutionContext.run('SCHOOL', () =>
        this.prisma.follow.deleteMany({
          where: { followerId: viewer.id, followingId: userId },
        }),
      );
    }

    return {
      success: true,
      isFollowing: false,
    };
  }

  // Get a user's followers
  async getFollowers(userId: string) {
    const profile = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, status: true },
    });

    if (!profile || profile.status !== 'ACTIVE') {
      throw new NotFoundException('Profile not found');
    }

    const follows = await this.prisma.follow.findMany({
      where: {
        followingId: userId,
        follower: { status: 'ACTIVE' },
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
      select: {
        follower: {
          select: {
            id: true,
            name: true,
            username: true,
            role: true,
            avatarUrl: true,
            bio: true,
          },
        },
      },
    });

    return follows.map((item) => item.follower);
  }

  // Get users followed by a profile
  async getFollowing(userId: string) {
    const profile = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, status: true },
    });

    if (!profile || profile.status !== 'ACTIVE') {
      throw new NotFoundException('Profile not found');
    }

    const follows = await this.prisma.follow.findMany({
      where: {
        followerId: userId,
        following: { status: 'ACTIVE' },
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
      select: {
        following: {
          select: {
            id: true,
            name: true,
            username: true,
            role: true,
            avatarUrl: true,
            bio: true,
          },
        },
      },
    });

    return follows.map((item) => item.following);
  }


  // Get posts belonging to a profile
  async getProfilePosts(
    viewer: JwtUser,
    userId: string,
    cursor?: string,
  ) {
    const profile = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        status: true,
      },
    });

    if (!profile || profile.status !== 'ACTIVE') {
      throw new NotFoundException('Profile not found');
    }

    const posts = await this.prisma.post.findMany({
      where: {
        authorId: userId,
        status: 'PUBLISHED',
        author: { status: 'ACTIVE' },
        OR: this.getPostVisibilityFilter(viewer),
        ...(cursor ? { id: { lt: cursor } } : {}),
      },

      orderBy: [
        { createdAt: 'desc' },
        { id: 'desc' },
      ],

      take: 20,

      select: {
        id: true,
        title: true,
        content: true,
        mediaUrl: true,
        audience: true,
        category: true,
        createdAt: true,

        author: {
          select: {
            id: true,
            name: true,
            username: true,
            avatarUrl: true,
            role: true,
          },
        },
      },
    });

    return {
      posts,
      nextCursor:
        posts.length === 20
          ? posts[posts.length - 1].id
          : null,
      hasMore: posts.length === 20,
    };
  }
}
