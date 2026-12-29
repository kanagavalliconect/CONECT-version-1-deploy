import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { feedR2Storage } from '../feeds/r2-storage.service';

const CATEGORIES = [
  'School Events', 'Cultural Celebrations', 'Sports Activities', 'Annual Day',
  'Independence Day', 'Republic Day', 'Classroom Activities',
  'Student Achievements', 'Educational Trips', 'Competitions', 'Other',
];
const IMAGE_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp', 'image/gif']);
const VIDEO_TYPES = new Set(['video/mp4', 'video/quicktime', 'video/webm']);

@Injectable()
export class GalleryService {
  constructor(private readonly prisma: PrismaService) {}

  categories() { return CATEGORIES; }
  async stats(user: JwtUser) {
    if (!this.admin(user)) throw new ForbiddenException('Gallery analytics are available to administrators only.');
    const schoolId = user.schoolId;
    const [totalAlbums, pendingApprovals, publishedAlbums, totalPhotos, totalVideos] = await Promise.all([
      this.prisma.galleryAlbum.count({ where: { schoolId } }),
      this.prisma.galleryAlbum.count({ where: { schoolId, approvalStatus: 'PENDING' } }),
      this.prisma.galleryAlbum.count({ where: { schoolId, isPublished: true } }),
      this.prisma.galleryMedia.count({ where: { schoolId, mediaType: 'IMAGE' } }),
      this.prisma.galleryMedia.count({ where: { schoolId, mediaType: 'VIDEO' } }),
    ]);
    return { totalAlbums, pendingApprovals, publishedAlbums, totalPhotos, totalVideos };
  }
  async uploaders(user: JwtUser) {
    if (!this.admin(user)) throw new ForbiddenException('Uploader filters are available to administrators only.');
    return this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: { in: ['ADMIN', 'TEACHER'] }, galleryAlbumsCreated: { some: {} } }, select: { id: true, name: true, role: true }, orderBy: { name: 'asc' } });
  }
  private admin(user: JwtUser) { return user.role === 'ADMIN'; }
  private canManage(user: JwtUser, album: { createdById: string; approvalStatus: string }) {
    return this.admin(user) || (user.role === 'TEACHER' && album.createdById === user.id);
  }

  private readable(user: JwtUser, album: { createdById: string; isPublished: boolean; visibility: string }) {
    if (this.admin(user)) return true;
    if (user.role === 'TEACHER' && album.createdById === user.id) return true;
    if (!album.isPublished) return false;
    if (album.visibility === 'PRIVATE') return false;
    if (user.role === 'PARENT') return ['SCHOOL', 'PARENTS'].includes(album.visibility);
    return album.visibility === 'SCHOOL';
  }

  private async viewAlbum(album: any, includeMedia = false) {
    const coverImageUrl = album.coverObjectKey ? await feedR2Storage.signedReadUrl(album.coverObjectKey) : null;
    const coverVideo = !album.coverObjectKey ? album.media?.find((item: any) => item.mediaType === 'VIDEO') : null;
    const coverVideoUrl = coverVideo?.storageKey ? await feedR2Storage.signedReadUrl(coverVideo.storageKey) : null;
    const media = includeMedia ? await Promise.all((album.media ?? []).map(async (item: any) => ({
      id: item.id, mediaType: item.mediaType, mediaUrl: await feedR2Storage.signedReadUrl(item.storageKey),
      thumbnailUrl: item.thumbnailKey ? await feedR2Storage.signedReadUrl(item.thumbnailKey) : null,
      caption: item.caption, contentType: item.contentType, sizeBytes: item.sizeBytes, createdAt: item.createdAt,
      uploadedBy: item.uploadedBy,
    }))) : undefined;
    return {
      id: album.id, title: album.title, description: album.description, category: album.category,
      eventDate: album.eventDate, coverImageUrl, coverVideoUrl, visibility: album.visibility,
      approvalStatus: album.approvalStatus, isPublished: album.isPublished,
      createdAt: album.createdAt, updatedAt: album.updatedAt, createdBy: album.createdBy,
      mediaCount: album._count?.media ?? album.media?.length ?? 0,
      photoCount: album._count?.media ? album.mediaCountPhotos ?? 0 : (album.media ?? []).filter((m: any) => m.mediaType === 'IMAGE').length,
      videoCount: album._count?.media ? album.mediaCountVideos ?? 0 : (album.media ?? []).filter((m: any) => m.mediaType === 'VIDEO').length,
      ...(includeMedia ? { media } : {}),
    };
  }

  async list(user: JwtUser, query: any) {
    const page = Math.max(1, Number.parseInt(query.page, 10) || 1);
    const pageSize = Math.min(40, Math.max(1, Number.parseInt(query.pageSize, 10) || 20));
    const where: any = { schoolId: user.schoolId };
    if (this.admin(user)) {
      // Administrators can review all school albums, including drafts.
    } else if (user.role === 'TEACHER') {
      where.OR = [
        { isPublished: true, visibility: { in: ['SCHOOL', 'PARENTS'] } },
        { createdById: user.id },
      ];
    } else if (user.role === 'PARENT') {
      where.isPublished = true;
      where.visibility = { in: ['SCHOOL', 'PARENTS'] };
    } else {
      where.isPublished = true;
      where.visibility = 'SCHOOL';
    }
    const search = String(query.search ?? '').trim();
    if (search) where.AND = [...(where.AND ?? []), { OR: [
      { title: { contains: search, mode: 'insensitive' } },
      { description: { contains: search, mode: 'insensitive' } },
      { category: { contains: search, mode: 'insensitive' } },
    ] }];
    if (query.category && query.category !== 'All') where.category = String(query.category);
    if (query.approvalStatus && this.admin(user) && ['PENDING', 'APPROVED', 'REJECTED'].includes(query.approvalStatus)) where.approvalStatus = query.approvalStatus;
    if (query.uploadedBy && this.admin(user)) where.AND = [...(where.AND ?? []), { OR: [
      { createdById: String(query.uploadedBy) },
      { media: { some: { uploadedById: String(query.uploadedBy) } } },
    ] }];
    const from = query.from ? new Date(query.from) : undefined;
    const to = query.to ? new Date(query.to) : undefined;
    if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Invalid date filter.');
    if (from || to) where.eventDate = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
    if (query.mediaType === 'IMAGE' || query.mediaType === 'VIDEO') where.media = { some: { mediaType: query.mediaType } };

    const [total, albums] = await Promise.all([
      this.prisma.galleryAlbum.count({ where }),
      this.prisma.galleryAlbum.findMany({ where, include: { createdBy: { select: { id: true, name: true, avatarUrl: true } }, media: { where: { mediaType: 'VIDEO' }, orderBy: { createdAt: 'asc' }, take: 1, select: { storageKey: true, mediaType: true } }, _count: { select: { media: true } } }, orderBy: [{ eventDate: 'desc' }, { createdAt: 'desc' }], skip: (page - 1) * pageSize, take: pageSize }),
    ]);
    const groupedCounts = albums.length ? await this.prisma.galleryMedia.groupBy({
      by: ['albumId', 'mediaType'],
      where: { schoolId: user.schoolId, albumId: { in: albums.map((a: any) => a.id) } },
      _count: { _all: true },
    }) : [];
    const countMap = new Map<string, { photos: number; videos: number }>();
    for (const row of groupedCounts) {
      const current = countMap.get(row.albumId) ?? { photos: 0, videos: 0 };
      if (row.mediaType === 'IMAGE') current.photos = row._count._all;
      if (row.mediaType === 'VIDEO') current.videos = row._count._all;
      countMap.set(row.albumId, current);
    }
    const items = await Promise.all(albums.map((album: any) => {
      const counts = countMap.get(album.id) ?? { photos: 0, videos: 0 };
      return this.viewAlbum({ ...album, mediaCountPhotos: counts.photos, mediaCountVideos: counts.videos });
    }));
    return { items, page, pageSize, total, hasMore: page * pageSize < total };
  }

  private async findAlbum(user: JwtUser, id: string) {
    const album = await this.prisma.galleryAlbum.findFirst({ where: { id, schoolId: user.schoolId }, include: {
      createdBy: { select: { id: true, name: true, avatarUrl: true } },
      media: { orderBy: { createdAt: 'asc' }, take: 200, include: { uploadedBy: { select: { id: true, name: true } } } },
      _count: { select: { media: true } },
    } });
    if (!album) throw new NotFoundException('Gallery album not found.');
    if (!this.readable(user, album)) throw new ForbiddenException('This gallery is not available to your account.');
    return album;
  }

  async get(user: JwtUser, id: string) {
    const album = await this.findAlbum(user, id);
    const [photoCount, videoCount] = await Promise.all([
      this.prisma.galleryMedia.count({ where: { albumId: id, mediaType: 'IMAGE' } }),
      this.prisma.galleryMedia.count({ where: { albumId: id, mediaType: 'VIDEO' } }),
    ]);
    return this.viewAlbum({ ...album, mediaCountPhotos: photoCount, mediaCountVideos: videoCount }, true);
  }

  async create(user: JwtUser, body: any) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException('Only school staff can create gallery albums.');
    const title = String(body.title ?? '').trim();
    const category = String(body.category ?? '').trim();
    const eventDate = body.eventDate ? new Date(body.eventDate) : new Date();
    const visibility = String(body.visibility ?? 'SCHOOL').toUpperCase();
    if (!title) throw new BadRequestException('Album title is required.');
    if (title.length > 120) throw new BadRequestException('Album title must be 120 characters or fewer.');
    if (!CATEGORIES.includes(category)) throw new BadRequestException('Choose a valid gallery category.');
    if (Number.isNaN(eventDate.getTime())) throw new BadRequestException('Choose a valid event date.');
    if (!['SCHOOL', 'PARENTS', 'PRIVATE'].includes(visibility)) throw new BadRequestException('Invalid album visibility.');
    const publish = user.role === 'ADMIN' && body.publish !== false;
    return this.prisma.galleryAlbum.create({ data: {
      schoolId: user.schoolId, title, category, eventDate, createdById: user.id,
      description: String(body.description ?? '').trim().slice(0, 4000) || null,
      visibility: user.role === 'TEACHER' && visibility === 'PRIVATE' ? 'PRIVATE' : visibility,
      approvalStatus: publish ? 'APPROVED' : 'PENDING', isPublished: publish,
    } });
  }

  async update(user: JwtUser, id: string, body: any) {
    const album = await this.prisma.galleryAlbum.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!album) throw new NotFoundException('Gallery album not found.');
    if (!this.canManage(user, album)) throw new ForbiddenException('You can edit only your own album before approval.');
    const data: any = {};
    if (body.title !== undefined) {
      const title = String(body.title).trim();
      if (!title || title.length > 120) throw new BadRequestException('Enter an album title up to 120 characters.');
      data.title = title;
    }
    if (body.description !== undefined) data.description = String(body.description).trim().slice(0, 4000) || null;
    if (body.category !== undefined) {
      if (!CATEGORIES.includes(body.category)) throw new BadRequestException('Choose a valid gallery category.');
      data.category = body.category;
    }
    if (body.eventDate !== undefined) {
      const eventDate = new Date(body.eventDate);
      if (Number.isNaN(eventDate.getTime())) throw new BadRequestException('Choose a valid event date.');
      data.eventDate = eventDate;
    }
    if (body.visibility !== undefined) {
      if (!['SCHOOL', 'PARENTS', 'PRIVATE'].includes(body.visibility)) throw new BadRequestException('Invalid album visibility.');
      data.visibility = body.visibility;
    }
    if (this.admin(user) && body.publish !== undefined) {
      data.isPublished = Boolean(body.publish);
      data.approvalStatus = data.isPublished ? 'APPROVED' : 'PENDING';
    } else if (user.role === 'TEACHER' && album.isPublished) {
      data.isPublished = false;
      data.approvalStatus = 'PENDING';
    }
    return this.prisma.galleryAlbum.update({ where: { id }, data });
  }

  async approve(user: JwtUser, id: string, body: any) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can review gallery albums.');
    const album = await this.prisma.galleryAlbum.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!album) throw new NotFoundException('Gallery album not found.');
    if (!['APPROVED', 'REJECTED'].includes(body.status)) throw new BadRequestException('Choose approved or rejected.');
    return this.prisma.galleryAlbum.update({ where: { id }, data: { approvalStatus: body.status, isPublished: body.status === 'APPROVED' } });
  }

  async upload(user: JwtUser, albumId: string, file: Express.Multer.File, body: any) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException('Students and parents cannot upload gallery media.');
    const album = await this.prisma.galleryAlbum.findFirst({ where: { id: albumId, schoolId: user.schoolId } });
    if (!album) throw new NotFoundException('Gallery album not found.');
    if (!this.canManage(user, album)) throw new ForbiddenException('You can add media only to your own unapproved album.');
    const contentType = String(file.mimetype ?? '').toLowerCase();
    const mediaType = IMAGE_TYPES.has(contentType) ? 'IMAGE' : VIDEO_TYPES.has(contentType) ? 'VIDEO' : null;
    if (!mediaType) throw new BadRequestException('Use a JPG, PNG, WebP, GIF, MP4, MOV or WebM file.');
    if (mediaType === 'IMAGE' && file.size > 15 * 1024 * 1024) throw new BadRequestException('Photos must be 15 MB or smaller.');
    const storageKey = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType, folder: 'school-gallery' });
    try {
      const media = await this.prisma.galleryMedia.create({ data: {
        schoolId: user.schoolId, albumId, mediaType, storageKey, contentType, sizeBytes: file.size,
        caption: String(body.caption ?? '').trim().slice(0, 500) || null, uploadedById: user.id,
      } });
      if (!album.coverObjectKey && mediaType === 'IMAGE') await this.prisma.galleryAlbum.update({ where: { id: albumId }, data: { coverObjectKey: storageKey } });
      return { ...media, mediaUrl: await feedR2Storage.signedReadUrl(storageKey) };
    } catch (error) {
      await feedR2Storage.deleteObject(storageKey);
      throw error;
    }
  }

  async media(user: JwtUser, id: string) {
    const item = await this.prisma.galleryMedia.findFirst({ where: { id, schoolId: user.schoolId }, include: { album: true, uploadedBy: { select: { id: true, name: true } } } });
    if (!item) throw new NotFoundException('Gallery media not found.');
    if (!this.readable(user, item.album)) throw new ForbiddenException('This media is not available to your account.');
    return { id: item.id, mediaType: item.mediaType, caption: item.caption, contentType: item.contentType, sizeBytes: item.sizeBytes, createdAt: item.createdAt, uploadedBy: item.uploadedBy, mediaUrl: await feedR2Storage.signedReadUrl(item.storageKey), thumbnailUrl: item.thumbnailKey ? await feedR2Storage.signedReadUrl(item.thumbnailKey) : null };
  }

  async recentMedia(user: JwtUser, type?: string) {
    if (type && !['IMAGE', 'VIDEO'].includes(type)) throw new BadRequestException('Choose photos or videos.');
    const albumWhere: any = { schoolId: user.schoolId };
    if (this.admin(user)) {
      // Admins can see all review and published media for their school.
    } else if (user.role === 'TEACHER') {
      albumWhere.OR = [
        { isPublished: true, visibility: { in: ['SCHOOL', 'PARENTS'] } },
        { createdById: user.id },
      ];
    } else if (user.role === 'PARENT') {
      albumWhere.isPublished = true;
      albumWhere.visibility = { in: ['SCHOOL', 'PARENTS'] };
    } else {
      albumWhere.isPublished = true;
      albumWhere.visibility = 'SCHOOL';
    }
    const rows = await this.prisma.galleryMedia.findMany({
      where: { schoolId: user.schoolId, ...(type ? { mediaType: type } : {}), album: albumWhere },
      include: { album: { select: { id: true, title: true, category: true, eventDate: true, coverObjectKey: true } } },
      orderBy: { createdAt: 'desc' }, take: 20,
    });
    return Promise.all(rows.map(async (item) => ({
      id: item.id, mediaType: item.mediaType, caption: item.caption,
      mediaUrl: await feedR2Storage.signedReadUrl(item.storageKey),
      thumbnailUrl: item.thumbnailKey
        ? await feedR2Storage.signedReadUrl(item.thumbnailKey)
        : item.album.coverObjectKey && item.mediaType === 'VIDEO'
          ? await feedR2Storage.signedReadUrl(item.album.coverObjectKey)
          : null,
      createdAt: item.createdAt,
      album: { id: item.album.id, title: item.album.title, category: item.album.category, eventDate: item.album.eventDate },
    })));
  }

  async removeMedia(user: JwtUser, id: string) {
    const media = await this.prisma.galleryMedia.findFirst({ where: { id, schoolId: user.schoolId }, include: { album: true } });
    if (!media) throw new NotFoundException('Gallery media not found.');
    if (!this.canManage(user, media.album)) throw new ForbiddenException('You can remove media only from your own unapproved album.');
    await feedR2Storage.deleteObject(media.storageKey);
    if (media.thumbnailKey) await feedR2Storage.deleteObject(media.thumbnailKey);
    await this.prisma.galleryMedia.delete({ where: { id } });
    if (media.album.coverObjectKey === media.storageKey) {
      const nextCover = await this.prisma.galleryMedia.findFirst({ where: { albumId: media.albumId, mediaType: 'IMAGE' }, orderBy: { createdAt: 'asc' }, select: { storageKey: true } });
      await this.prisma.galleryAlbum.update({ where: { id: media.albumId }, data: { coverObjectKey: nextCover?.storageKey ?? null } });
    }
    if (user.role === 'TEACHER' && media.album.isPublished) {
      await this.prisma.galleryAlbum.update({ where: { id: media.albumId }, data: { isPublished: false, approvalStatus: 'PENDING' } });
    }
    return { success: true };
  }

  async remove(user: JwtUser, id: string) {
    const album = await this.prisma.galleryAlbum.findFirst({ where: { id, schoolId: user.schoolId }, include: { media: true } });
    if (!album) throw new NotFoundException('Gallery album not found.');
    if (!this.admin(user) && !(user.role === 'TEACHER' && album.createdById === user.id)) {
      throw new ForbiddenException('You can delete only your own gallery album.');
    }
    for (const item of album.media) {
      await feedR2Storage.deleteObject(item.storageKey);
      if (item.thumbnailKey) await feedR2Storage.deleteObject(item.thumbnailKey);
    }
    await this.prisma.galleryAlbum.delete({ where: { id } });
    return { success: true };
  }
}
