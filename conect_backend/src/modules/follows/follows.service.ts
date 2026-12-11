
import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class FollowsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notificationsService: NotificationsService,
  ) {}

  // FOLLOW USER
  async follow(
    currentUser: JwtUser,
    targetUserId: string,
  ) {
    if (!currentUser?.id) {
      throw new BadRequestException('Invalid user');
    }

    if (!targetUserId?.trim()) {
      throw new BadRequestException('Target user ID is required');
    }

    if (currentUser.id === targetUserId) {
      throw new BadRequestException('You cannot follow yourself');
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { id: true },
    });

    if (!targetUser) {
      throw new NotFoundException('User not found');
    }

    // Check whether the follow already exists
    const existingFollow = await this.prisma.follow.findUnique({
      where: {
        followerId_followingId: {
          followerId: currentUser.id,
          followingId: targetUserId,
        },
      },
    });

    // Create the follow only if it does not already exist
    if (!existingFollow) {
      await this.prisma.follow.create({
        data: {
          followerId: currentUser.id,
          followingId: targetUserId,
        },
      });

      // Get follower details for the notification
      const follower = await this.prisma.user.findUnique({
        where: { id: currentUser.id },
        select: {
          id: true,
          name: true,
          username: true,
        },
      });

      if (follower) {
        const username = follower.username
          ? `@${follower.username}`
          : '';

        await this.notificationsService.createNotification({
          recipientId: targetUserId,
          actorId: currentUser.id,
          type: 'FOLLOW',
          title: 'New follower',
          message: `${follower.name} ${username} started following you.`,
          entityId: currentUser.id,
          entityType: 'USER',
        });
      }
    }

    return {
      success: true,
      isFollowing: true,
      message: 'User followed successfully',
    };
  }

  // UNFOLLOW USER
  async unfollow(
    currentUser: JwtUser,
    targetUserId: string,
  ) {
    if (!currentUser?.id || !targetUserId?.trim()) {
      throw new BadRequestException(
        'Invalid user or target user ID',
      );
    }

    if (currentUser.id === targetUserId) {
      throw new BadRequestException('Invalid follow request');
    }

    await this.prisma.follow.deleteMany({
      where: {
        followerId: currentUser.id,
        followingId: targetUserId,
      },
    });

    return {
      success: true,
      isFollowing: false,
      message: 'User unfollowed successfully',
    };
  }

  // FOLLOWER AND FOLLOWING COUNTS
  async getFollowStats(
    currentUserId: string,
    targetUserId: string,
  ) {
    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { id: true },
    });

    if (!targetUser) {
      throw new NotFoundException('User not found');
    }

    const [
      followersCount,
      followingCount,
      isFollowing,
    ] = await Promise.all([
      this.prisma.follow.count({
        where: { followingId: targetUserId },
      }),

      this.prisma.follow.count({
        where: { followerId: targetUserId },
      }),

      this.prisma.follow.findUnique({
        where: {
          followerId_followingId: {
            followerId: currentUserId,
            followingId: targetUserId,
          },
        },
        select: { id: true },
      }),
    ]);

    return {
      userId: targetUserId,
      followersCount,
      followingCount,
      isFollowing: Boolean(isFollowing),
    };
  }

  // GET FOLLOWERS
  async getFollowers(userId: string) {
    const targetUser = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true },
    });

    if (!targetUser) {
      throw new NotFoundException('User not found');
    }

    const followers = await this.prisma.follow.findMany({
      where: { followingId: userId },
      orderBy: { createdAt: 'desc' },
      include: {
        follower: {
          select: {
            id: true,
            name: true,
            username: true,
            role: true,
            avatarUrl: true,
          },
        },
      },
    });

    return followers.map((follow) => ({
      user: follow.follower,
      followedAt: follow.createdAt,
    }));
  }

  // GET FOLLOWING
  async getFollowing(userId: string) {
    const targetUser = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true },
    });

    if (!targetUser) {
      throw new NotFoundException('User not found');
    }

    const following = await this.prisma.follow.findMany({
      where: { followerId: userId },
      orderBy: { createdAt: 'desc' },
      include: {
        following: {
          select: {
            id: true,
            name: true,
            username: true,
            role: true,
            avatarUrl: true,
          },
        },
      },
    });

    return following.map((follow) => ({
      user: follow.following,
      followedAt: follow.createdAt,
    }));
  }
}
