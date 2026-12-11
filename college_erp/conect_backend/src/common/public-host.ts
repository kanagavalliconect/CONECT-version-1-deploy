import { PrismaService } from '../database/prisma.service';

/** Code of the hidden "host" college that owns all public (non-college) content. */
export const PUBLIC_COLLEGE_CODE = '__PUBLIC__';

/**
 * Resolve (creating once if needed) the host college id used to store content
 * and notifications for PUBLIC users, who themselves are not linked to any
 * college (User.collegeId = null). FeedPost.collegeId and Notification.collegeId
 * are required, so public content is anchored to this single shared college.
 */
export async function ensurePublicCollege(
  prisma: PrismaService,
): Promise<string> {
  // Upsert on the unique `code` so concurrent first-callers never race-create.
  const college = await prisma.college.upsert({
    where: { code: PUBLIC_COLLEGE_CODE },
    update: {},
    create: {
      code: PUBLIC_COLLEGE_CODE,
      name: 'Conect Public',
      type: 'Public',
      description: 'Public community space — posts and updates for everyone.',
    },
    select: { id: true },
  });
  return college.id;
}