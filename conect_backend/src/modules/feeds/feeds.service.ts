
import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

const SOCIAL_ROLES = [
  'PARENT',
  'TEACHER',
  'PUBLIC',
  'STUDENT',
  'ADMIN',
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'COLLEGE_STUDENT',
];

@Injectable()
export class FeedsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly schoolScope: SchoolScopeService,
  ) {}

  private ensureSocialRole(user: JwtUser) {
    if (!SOCIAL_ROLES.includes(user.role)) {
      throw new ForbiddenException(
        'Your role is not permitted to participate in Campus Feed',
      );
    }
  }

  private canManagePost(user: JwtUser, post: { schoolId: string }) {
    if (user.role === 'SUPER_ADMIN') return true;

    return (
      ['ADMIN', 'COLLEGE_ADMIN'].includes(user.role) &&
      user.schoolId === post.schoolId
    );
  }

  private canEditPost(
    user: JwtUser,
    post: { authorId: string; schoolId: string },
  ) {
    return (
      post.authorId === user.id ||
      this.canManagePost(user, post)
    );
  }

  // ---------------------------------------------------------
  // GLOBAL FEED
  // ---------------------------------------------------------

  async list(
    user: JwtUser,
    category?: string,
    cursor?: string,
    limit = 20,
  ) {
    this.ensureSocialRole(user);

    const where: any = {};

    if (category && category !== 'ALL') {
      where.category = category;
    }

    if (cursor) {
      const cursorDate = new Date(cursor);

      if (!Number.isNaN(cursorDate.getTime())) {
        where.createdAt = { lt: cursorDate };
      }
    }

    

    const posts = await this.prisma.post.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: limit + 1,
      include: {
        author: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            role: true,
          },
        },
        school: {
          select: {
            name: true,
            code: true,
          },
        },
        _count: {
          select: {
            reactions: true,
            comments: true,
          },
        },
        reactions: {
          where: { userId: user.id },
          select: { type: true },
        },
        savedBy: {
          where: { userId: user.id },
          select: { id: true },
        },
      },
    });

    const hasMore = posts.length > limit;
    const page = hasMore ? posts.slice(0, limit) : posts;

    const nextCursor =
      hasMore && page.length > 0
        ? page[page.length - 1].createdAt.toISOString()
        : null;

    return {
      posts: page.map((post) => ({
        id: post.id,

        author: {
          id: post.author.id,
          name: post.author.name,
          avatarUrl: post.author.avatarUrl,
          role: post.author.role,
        },

        authorName: post.author.name,
        authorAvatarUrl: post.author.avatarUrl,
        authorRole: post.author.role,

        school: post.school,
        schoolName: post.school?.name ?? '',
        schoolCode: post.school?.code ?? '',
        schoolId: post.schoolId,

        category: post.category,
        title: post.title,
        content: post.content,
        hashtags: post.hashtags,
        mediaUrl: post.mediaUrl,

        audience: post.audience,
        targetAudience: post.targetAudience,
        status: post.status,
        reportCount: post.reportCount,

        reactionsCount: post._count.reactions,
        commentsCount: post._count.comments,

        myReaction: post.reactions[0]?.type ?? null,
        isSaved: post.savedBy.length > 0,

        // Actual author ownership.
        isOwned: post.authorId === user.id,

        // Separate management permission.
        canManage: this.canManagePost(user, post),

        createdAt: post.createdAt.toISOString(),
      })),
      nextCursor,
      hasMore,
    };
  }

  async getById(user: JwtUser, id: string) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id },
      include: {
        author: { select: { id: true, name: true, avatarUrl: true, role: true } },
        school: { select: { name: true, code: true } },
        _count: { select: { reactions: true, comments: true } },
        reactions: { where: { userId: user.id }, select: { type: true } },
        savedBy: { where: { userId: user.id }, select: { id: true } },
      },
    });

    if (!post || post.status !== 'PUBLISHED') {
      throw new NotFoundException('Post not found');
    }

    return {
      id: post.id,
      author: {
        id: post.author.id,
        name: post.author.name,
        avatarUrl: post.author.avatarUrl,
        role: post.author.role,
      },
      authorName: post.author.name,
      authorAvatarUrl: post.author.avatarUrl,
      authorRole: post.author.role,
      school: post.school,
      schoolName: post.school?.name ?? '',
      schoolCode: post.school?.code ?? '',
      schoolId: post.schoolId,
      category: post.category,
      title: post.title,
      content: post.content,
      hashtags: post.hashtags,
      mediaUrl: post.mediaUrl,
      audience: post.audience,
      targetAudience: post.targetAudience,
      status: post.status,
      reportCount: post.reportCount,
      reactionsCount: post._count.reactions,
      commentsCount: post._count.comments,
      myReaction: post.reactions[0]?.type ?? null,
      isSaved: post.savedBy.length > 0,
      isOwned: post.authorId === user.id,
      canManage: this.canManagePost(user, post),
      createdAt: post.createdAt.toISOString(),
    };
  }

  // ---------------------------------------------------------
  // CREATE POST
  // ---------------------------------------------------------

  async createPost(
    user: JwtUser,
    content: string,
    title?: string,
    category?: string,
    hashtags?: string,
    mediaUrl?: string,
  ) {
    this.ensureSocialRole(user);

    if (!content || !content.trim()) {
      throw new BadRequestException('Post content is required');
    }

    if (content.trim().length > 2000) {
      throw new BadRequestException(
        'Post content cannot exceed 2000 characters',
      );
    }

    // Post.schoolId is required in the existing Prisma schema.
    // Derive the school from the authenticated session.
    const { schoolId } = this.schoolScope.scope(user);

    const post = await this.prisma.post.create({
      data: {
        schoolId,
        authorId: user.id,
        content: content.trim(),
        title: title?.trim() || null,
        category: category || 'ALL',
        hashtags: hashtags?.trim() || null,
        mediaUrl: mediaUrl || null,
      },
      include: {
        author: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            role: true,
          },
        },
        school: {
          select: {
            name: true,
            code: true,
          },
        },
      },
    });

    return {
      id: post.id,

      author: post.author,
      authorName: post.author.name,
      authorAvatarUrl: post.author.avatarUrl,
      authorRole: post.author.role,

      school: post.school,
      schoolName: post.school?.name ?? '',
      schoolCode: post.school?.code ?? '',
      schoolId: post.schoolId,

      category: post.category,
      title: post.title,
      content: post.content,
      hashtags: post.hashtags,
      mediaUrl: post.mediaUrl,

      audience: post.audience,
      targetAudience: post.targetAudience,
      status: post.status,
      reportCount: post.reportCount,

      reactionsCount: 0,
      commentsCount: 0,
      myReaction: null,
      isSaved: false,

      isOwned: true,
      canManage: this.canManagePost(user, post),

      createdAt: post.createdAt.toISOString(),
    };
  }

  // ---------------------------------------------------------
  // UPDATE POST
  // ---------------------------------------------------------

  async updatePost(
    user: JwtUser,
    postId: string,
    data: {
      content?: string;
      title?: string;
      category?: string;
      hashtags?: string;
    },
  ) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    if (!this.canEditPost(user, post)) {
      throw new ForbiddenException(
        'You can only edit your own posts',
      );
    }

    if (data.content !== undefined && !data.content.trim()) {
      throw new BadRequestException('Post content cannot be empty');
    }

    if (data.content && data.content.length > 2000) {
      throw new BadRequestException(
        'Post content cannot exceed 2000 characters',
      );
    }

    return this.prisma.post.update({
      where: { id: postId },
      data: {
        ...(data.content !== undefined && {
          content: data.content.trim(),
        }),
        ...(data.title !== undefined && {
          title: data.title.trim() || null,
        }),
        ...(data.category !== undefined && {
          category: data.category,
        }),
        ...(data.hashtags !== undefined && {
          hashtags: data.hashtags.trim() || null,
        }),
      },
      include: {
        author: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            role: true,
          },
        },
        school: {
          select: {
            name: true,
            code: true,
          },
        },
      },
    });
  }

  // ---------------------------------------------------------
  // DELETE POST
  // ---------------------------------------------------------

  async deletePost(user: JwtUser, postId: string) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    if (!this.canEditPost(user, post)) {
      throw new ForbiddenException(
        'You can only delete your own posts',
      );
    }

    await this.prisma.post.delete({
      where: { id: postId },
    });

    return {
      success: true,
      message: 'Post deleted successfully',
    };
  }

  // ---------------------------------------------------------
  // REACT / UNREACT
  // ---------------------------------------------------------

  async react(user: JwtUser, postId: string, type: string) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    const allowedReactions = [
      'LIKE',
      'CLAP',
      'CELEBRATE',
      'INSIGHTFUL',
    ];

    if (!allowedReactions.includes(type)) {
      throw new BadRequestException('Invalid reaction type');
    }

    await this.prisma.reaction.upsert({
      where: {
        postId_userId: {
          postId,
          userId: user.id,
        },
      },
      create: {
        postId,
        userId: user.id,
        type,
      },
      update: { type },
    });

    const count = await this.prisma.reaction.count({
      where: { postId },
    });

    return {
      postId,
      reactionsCount: count,
      myReaction: type,
    };
  }

  async unreact(user: JwtUser, postId: string) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    await this.prisma.reaction.deleteMany({
      where: {
        postId,
        userId: user.id,
      },
    });

    const count = await this.prisma.reaction.count({
      where: { postId },
    });

    return {
      postId,
      reactionsCount: count,
      myReaction: null,
    };
  }

  // ---------------------------------------------------------
  // COMMENTS
  // ---------------------------------------------------------

  async addComment(
    user: JwtUser,
    postId: string,
    content: string,
    parentId?: string,
  ) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    if (!content || !content.trim()) {
      throw new BadRequestException('Comment cannot be empty');
    }

    if (content.trim().length > 1000) {
      throw new BadRequestException(
        'Comment cannot exceed 1000 characters',
      );
    }

    if (parentId) {
      const parentComment = await this.prisma.comment.findFirst({
        where: {
          id: parentId,
          postId,
        },
        select: { id: true },
      });

      if (!parentComment) {
        throw new BadRequestException(
          'Parent comment does not belong to this post',
        );
      }
    }

    const comment = await this.prisma.comment.create({
      data: {
        postId,
        authorId: user.id,
        content: content.trim(),
        parentId: parentId || null,
      },
      include: {
        author: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            role: true,
          },
        },
      },
    });

    return {
      id: comment.id,
      content: comment.content,
      author: comment.author,
      createdAt: comment.createdAt.toISOString(),
      replies: [],
    };
  }

  async listComments(user: JwtUser, postId: string) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    const comments = await this.prisma.comment.findMany({
      where: {
        postId,
        parentId: null,
      },
      orderBy: {
        createdAt: 'asc',
      },
      include: {
        author: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            role: true,
          },
        },
        replies: {
          orderBy: {
            createdAt: 'asc',
          },
          include: {
            author: {
              select: {
                id: true,
                name: true,
                avatarUrl: true,
                role: true,
              },
            },
          },
        },
      },
    });

    return comments.map((comment) => ({
      id: comment.id,
      content: comment.content,
      author: comment.author,
      createdAt: comment.createdAt.toISOString(),
      replies: comment.replies.map((reply) => ({
        id: reply.id,
        content: reply.content,
        author: reply.author,
        createdAt: reply.createdAt.toISOString(),
      })),
    }));
  }

  // ---------------------------------------------------------
  // SAVE / UNSAVE
  // ---------------------------------------------------------

  async toggleSave(user: JwtUser, postId: string) {
    this.ensureSocialRole(user);

    const post = await this.prisma.post.findUnique({
      where: { id: postId },
      select: { id: true },
    });

    if (!post) {
      throw new NotFoundException('Post not found');
    }

    const existing = await this.prisma.savedPost.findUnique({
      where: {
        postId_userId: {
          postId,
          userId: user.id,
        },
      },
    });

    if (existing) {
      await this.prisma.savedPost.delete({
        where: { id: existing.id },
      });

      return {
        postId,
        saved: false,
      };
    }

    await this.prisma.savedPost.create({
      data: {
        postId,
        userId: user.id,
      },
    });

    return {
      postId,
      saved: true,
    };
  }

  async getSavedPosts(user: JwtUser) {
    this.ensureSocialRole(user);

    const saved = await this.prisma.savedPost.findMany({
      where: {
        userId: user.id,
      },
      include: {
        post: {
          include: {
            author: {
              select: {
                id: true,
                name: true,
                avatarUrl: true,
                role: true,
              },
            },
            school: {
              select: {
                name: true,
                code: true,
              },
            },
            _count: {
              select: {
                reactions: true,
                comments: true,
              },
            },
            reactions: {
              where: {
                userId: user.id,
              },
              select: {
                type: true,
              },
            },
          },
        },
      },
      orderBy: {
        createdAt: 'desc',
      },
    });

    return saved.map((item) => ({
      id: item.post.id,

      author: item.post.author,
      authorName: item.post.author.name,
      authorAvatarUrl: item.post.author.avatarUrl,
      authorRole: item.post.author.role,

      school: item.post.school,
      schoolName: item.post.school?.name ?? '',
      schoolCode: item.post.school?.code ?? '',
      schoolId: item.post.schoolId,

      category: item.post.category,
      title: item.post.title,
      content: item.post.content,
      hashtags: item.post.hashtags,
      mediaUrl: item.post.mediaUrl,

      audience: item.post.audience,
      status: item.post.status,
      reportCount: item.post.reportCount,

      reactionsCount: item.post._count.reactions,
      commentsCount: item.post._count.comments,

      myReaction: item.post.reactions[0]?.type ?? null,
      isSaved: true,
      isOwned: item.post.authorId === user.id,
      canManage: this.canManagePost(user, item.post),

      createdAt: item.post.createdAt.toISOString(),
    }));
  }
}
