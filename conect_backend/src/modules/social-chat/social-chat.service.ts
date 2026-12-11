
import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';

@Injectable()
export class SocialChatService {
  constructor(private readonly prisma: PrismaService) {}

  // Always store the conversation with user IDs in a consistent order.
  private getCanonicalPair(userId: string, partnerId: string) {
    return userId < partnerId
      ? { userOneId: userId, userTwoId: partnerId }
      : { userOneId: partnerId, userTwoId: userId };
  }

  // A social chat is allowed only when both users follow each other.
  private async assertMutualFollow(userId: string, partnerId: string) {
    if (!partnerId || userId === partnerId) {
      throw new BadRequestException('Invalid chat partner');
    }

    const partner = await this.prisma.user.findFirst({
      where: {
        id: partnerId,
        status: 'ACTIVE',
      },
      select: {
        id: true,
        name: true,
        username: true,
        role: true,
        avatarUrl: true,
      },
    });

    if (!partner) {
      throw new NotFoundException('User not found');
    }

    const [youFollowPartner, partnerFollowsYou] = await Promise.all([
      this.prisma.follow.findFirst({
        where: {
          followerId: userId,
          followingId: partnerId,
        },
        select: { id: true },
      }),
      this.prisma.follow.findFirst({
        where: {
          followerId: partnerId,
          followingId: userId,
        },
        select: { id: true },
      }),
    ]);

    if (!youFollowPartner || !partnerFollowsYou) {
      throw new ForbiddenException(
        'You can chat only with users who follow you back',
      );
    }

    return partner;
  }

  // Find an existing conversation or create a new one.
  async getOrCreateConversation(userId: string, partnerId: string) {
    const partner = await this.assertMutualFollow(userId, partnerId);
    const pair = this.getCanonicalPair(userId, partnerId);

    const conversation = await this.prisma.conversation.upsert({
      where: {
        userOneId_userTwoId: pair,
      },
      create: pair,
      update: {},
    });

    return {
      conversation,
      partner,
    };
  }


async getThreads(userId: string) {
  const conversations = await this.prisma.conversation.findMany({
    where: {
      OR: [
        { userOneId: userId },
        { userTwoId: userId },
      ],
    },
    include: {
      userOne: {
        select: {
          id: true,
          name: true,
          username: true,
          role: true,
          avatarUrl: true,
        },
      },
      userTwo: {
        select: {
          id: true,
          name: true,
          username: true,
          role: true,
          avatarUrl: true,
        },
      },
      messages: {
        orderBy: {
          createdAt: 'desc',
        },
        take: 1,
        select: {
          id: true,
          senderId: true,
          receiverId: true,
          content: true,
          readAt: true,
          createdAt: true,
        },
      },
    },
    orderBy: {
      lastMessageAt: 'desc',
    },
  });

  if (conversations.length === 0) {
    return [];
  }

  const partnerIds = conversations.map((conversation) =>
    conversation.userOneId === userId
      ? conversation.userTwoId
      : conversation.userOneId,
  );

  const [following, followers, activePartners] = await Promise.all([
    this.prisma.follow.findMany({
      where: {
        followerId: userId,
        followingId: { in: partnerIds },
      },
      select: { followingId: true },
    }),
    this.prisma.follow.findMany({
      where: {
        followerId: { in: partnerIds },
        followingId: userId,
      },
      select: { followerId: true },
    }),
    this.prisma.user.findMany({
      where: {
        id: { in: partnerIds },
        status: 'ACTIVE',
      },
      select: { id: true },
    }),
  ]);

  const followingIds = new Set(
    following.map((item) => item.followingId),
  );

  const followerIds = new Set(
    followers.map((item) => item.followerId),
  );

  const activeIds = new Set(
    activePartners.map((item) => item.id),
  );

  // Only return conversations where both users still follow each other.
  const mutualConversations = conversations.filter((conversation) => {
    const partnerId =
      conversation.userOneId === userId
        ? conversation.userTwoId
        : conversation.userOneId;

    return (
      followingIds.has(partnerId) &&
      followerIds.has(partnerId) &&
      activeIds.has(partnerId)
    );
  });

  if (mutualConversations.length === 0) {
    return [];
  }

  const conversationIds = mutualConversations.map(
    (conversation) => conversation.id,
  );

  const unreadGroups = await this.prisma.message.groupBy({
    by: ['conversationId'],
    where: {
      conversationId: {
        in: conversationIds,
      },
      receiverId: userId,
      readAt: null,
    },
    _count: {
      _all: true,
    },
  });

  const unreadCounts = new Map(
    unreadGroups.map((item) => [
      item.conversationId,
      item._count._all,
    ]),
  );

  return mutualConversations.map((conversation) => {
    const partner =
      conversation.userOneId === userId
        ? conversation.userTwo
        : conversation.userOne;

    return {
      id: conversation.id,
      partner,
      lastMessage: conversation.messages[0] ?? null,
      lastMessageAt: conversation.lastMessageAt,
      unreadCount: unreadCounts.get(conversation.id) ?? 0,
    };
  });
}


  
  // Get message history. Reading history also marks received messages as read.
  async getMessages(userId: string, partnerId: string) {
    await this.assertMutualFollow(userId, partnerId);

    const pair = this.getCanonicalPair(userId, partnerId);

    const conversation = await this.prisma.conversation.findUnique({
      where: {
        userOneId_userTwoId: pair,
      },
      select: {
        id: true,
      },
    });

    // Do not create an empty conversation just because history was opened.
    if (!conversation) {
      return [];
    }

    await this.prisma.message.updateMany({
      where: {
        conversationId: conversation.id,
        receiverId: userId,
        readAt: null,
      },
      data: {
        readAt: new Date(),
      },
    });

    return this.prisma.message.findMany({
      where: {
        conversationId: conversation.id,
      },
      orderBy: {
        createdAt: 'asc',
      },
      take: 200,
      select: {
        id: true,
        senderId: true,
        receiverId: true,
        content: true,
        readAt: true,
        createdAt: true,
        sender: {
          select: {
            id: true,
            name: true,
            username: true,
            avatarUrl: true,
          },
        },
      },
    });
  }

  // Send a message only when the mutual-follow relationship still exists.
  async sendMessage(
    userId: string,
    partnerId: string,
    content: string,
  ) {
    await this.assertMutualFollow(userId, partnerId);

    const trimmedContent = (content ?? '').trim();

    if (!trimmedContent) {
      throw new BadRequestException('Message cannot be empty');
    }

    if (trimmedContent.length > 2000) {
      throw new BadRequestException(
        'Message cannot exceed 2000 characters',
      );
    }

    const pair = this.getCanonicalPair(userId, partnerId);

    const conversation = await this.prisma.conversation.upsert({
      where: {
        userOneId_userTwoId: pair,
      },
      create: pair,
      update: {},
    });

    const message = await this.prisma.message.create({
      data: {
        conversationId: conversation.id,
        senderId: userId,
        receiverId: partnerId,
        content: trimmedContent,
      },
      select: {
        id: true,
        conversationId: true,
        senderId: true,
        receiverId: true,
        content: true,
        readAt: true,
        createdAt: true,
        sender: {
          select: {
            id: true,
            name: true,
            username: true,
            avatarUrl: true,
          },
        },
      },
    });

    await this.prisma.conversation.update({
      where: {
        id: conversation.id,
      },
      data: {
        lastMessageAt: message.createdAt,
      },
    });

    return message;
  }

  // Explicitly mark incoming messages as read.
  async markRead(userId: string, partnerId: string) {
    await this.assertMutualFollow(userId, partnerId);

    const pair = this.getCanonicalPair(userId, partnerId);

    const conversation = await this.prisma.conversation.findUnique({
      where: {
        userOneId_userTwoId: pair,
      },
      select: {
        id: true,
      },
    });

    if (!conversation) {
      return { updated: 0 };
    }

    const result = await this.prisma.message.updateMany({
      where: {
        conversationId: conversation.id,
        receiverId: userId,
        readAt: null,
      },
      data: {
        readAt: new Date(),
      },
    });

    return {
      updated: result.count,
    };
  }

  // Count unread messages belonging only to social conversations.
  async getUnreadCount(userId: string) {
    return this.prisma.message.count({
      where: {
        receiverId: userId,
        conversationId: {
          not: null,
        },
        readAt: null,
      },
    });
  }
}
