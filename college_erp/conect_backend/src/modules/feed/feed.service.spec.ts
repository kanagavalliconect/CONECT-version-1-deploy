import { ForbiddenException } from '@nestjs/common';
import { FeedService } from './feed.service';

// Minimal stub of PrismaService recording the calls the service makes.
function makePrisma(overrides: Record<string, any> = {}) {
  const calls: any = { created: [], updated: [], deletedMany: [] };
  const prisma: any = {
    user: { findUnique: jest.fn(async () => ({ id: 'target' })) },
    collegeAdmin: { findUnique: jest.fn(async () => null) },
    college: { findUnique: jest.fn(async () => null) },
    feedPost: {
      findFirst: jest.fn(async () => ({ id: 'p1', authorId: 'u1', collegeId: 'c1' })),
      update: jest.fn(async ({ where, data }: any) => {
        calls.updated.push({ where, data });
        return { id: where.id };
      }),
      delete: jest.fn(),
    },
    follow: {
      create: jest.fn(async ({ data }: any) => {
        calls.created.push(data);
        return data;
      }),
      deleteMany: jest.fn(async ({ where }: any) => {
        calls.deletedMany.push(where);
        return { count: 1 };
      }),
      count: jest.fn(async () => 1),
    },
    feedClap: {
      findUnique: jest.fn(async () => null),
      create: jest.fn(async ({ data }: any) => data),
      deleteMany: jest.fn(async () => ({ count: 1 })),
      count: jest.fn(async () => 1),
    },
    ...overrides,
  };
  return { prisma, calls };
}

const user = (over: Partial<any> = {}) =>
  ({ id: 'u1', role: 'STUDENT', collegeId: 'c1', ...over } as any);

describe('FeedService (authorization + social graph)', () => {
  it('canModify: super admin can edit any post', () => {
    const { prisma } = makePrisma();
    const svc = new FeedService(prisma);
    expect(
      (svc as any).canModify(user({ role: 'SUPER_ADMIN', collegeId: null }), {
        authorId: 'someone',
        collegeId: 'other',
      }),
    ).toBe(true);
  });

  it('canModify: college admin only own college', () => {
    const { prisma } = makePrisma();
    const svc = new FeedService(prisma);
    const admin = user({ role: 'COLLEGE_ADMIN', collegeId: 'c1' });
    expect((svc as any).canModify(admin, { authorId: 'x', collegeId: 'c1' })).toBe(true);
    expect((svc as any).canModify(admin, { authorId: 'x', collegeId: 'c2' })).toBe(false);
  });

  it('canModify: normal user only own posts', () => {
    const { prisma } = makePrisma();
    const svc = new FeedService(prisma);
    expect((svc as any).canModify(user({ id: 'u1' }), { authorId: 'u1', collegeId: 'c1' })).toBe(true);
    expect((svc as any).canModify(user({ id: 'u1' }), { authorId: 'u2', collegeId: 'c1' })).toBe(false);
  });

  it('remove: soft-deletes (sets deletedAt) instead of hard delete', async () => {
    const { prisma, calls } = makePrisma();
    const svc = new FeedService(prisma);
    await svc.remove(user({ id: 'u1' }), 'p1');
    expect(prisma.feedPost.delete).not.toHaveBeenCalled();
    expect(calls.updated[0].data.deletedAt).toBeInstanceOf(Date);
  });

  it('remove: forbids deleting another user post', async () => {
    const { prisma } = makePrisma({
      feedPost: {
        findFirst: jest.fn(async () => ({ id: 'p1', authorId: 'other', collegeId: 'c1' })),
        update: jest.fn(),
        delete: jest.fn(),
      },
    });
    const svc = new FeedService(prisma);
    await expect(svc.remove(user({ id: 'u1' }), 'p1')).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('follow: creates on follow, returns follower count', async () => {
    const { prisma, calls } = makePrisma();
    const svc = new FeedService(prisma);
    const res = await svc.follow(user({ id: 'u1' }), 'target', true);
    expect(calls.created[0]).toEqual({ followerId: 'u1', followingId: 'target' });
    expect(res).toEqual({ following: true, followers: 1 });
  });

  it('follow: unfollow deletes the edge', async () => {
    const { prisma, calls } = makePrisma();
    const svc = new FeedService(prisma);
    const res = await svc.follow(user({ id: 'u1' }), 'target', false);
    expect(calls.deletedMany[0]).toEqual({
      followerId: 'u1',
      followingId: 'target',
    });
    expect(res.following).toBe(false);
  });

  it('follow: cannot follow yourself', async () => {
    const { prisma } = makePrisma();
    const svc = new FeedService(prisma);
    await expect(svc.follow(user({ id: 'u1' }), 'u1', true)).rejects.toThrow();
  });
});