import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { feedR2Storage } from '../feeds/r2-storage.service';

const CATEGORIES = ['Books', 'Notebooks', 'School Bags', 'Water Bottles', 'Lunch Boxes', 'ID Cards', 'Stationery', 'Clothing', 'Electronics', 'Sports Equipment', 'Accessories', 'Other'];
const ACTIVE_CLAIMS = ['PENDING', 'APPROVED', 'READY_FOR_COLLECTION', 'RETURNED'];

@Injectable()
export class SchoolLostFoundService {
  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}

  categories() { return CATEGORIES; }
  private admin(user: JwtUser) { return user.role === 'ADMIN' || user.role === 'SUPER_ADMIN'; }
  private staff(user: JwtUser) { return ['ADMIN', 'TEACHER'].includes(user.role); }
  private async linkedChildren(user: JwtUser) {
    const links = await this.prisma.parentChild.findMany({
      where: { parentId: user.id, child: { schoolId: user.schoolId, studentProfile: { is: { schoolId: user.schoolId, status: 'ACTIVE' } } } },
      select: { childId: true },
    });
    return links.map(link => link.childId);
  }
  private async allowedOwners(user: JwtUser) {
    if (user.role === 'PARENT') return this.linkedChildren(user);
    return [user.id];
  }
  private async linkedParents(studentIds: string[]) {
    if (!studentIds.length) return [];
    const links = await this.prisma.parentChild.findMany({ where: { childId: { in: studentIds } }, select: { parentId: true } });
    return [...new Set(links.map(link => link.parentId))];
  }
  private async ownerFor(user: JwtUser, requested?: string) {
    if (user.role === 'PARENT') {
      if (!requested) throw new BadRequestException('Select your linked child.');
      const links = await this.prisma.parentChild.findMany({
        where: {
          parentId: user.id,
          child: {
            schoolId: user.schoolId,
            studentProfile: { is: { schoolId: user.schoolId, status: 'ACTIVE' } },
          },
        },
        select: { childId: true, child: { select: { studentProfile: { select: { id: true } } } } },
      });
      const selected = links.find(link => link.childId === requested || link.child.studentProfile?.id === requested);
      if (!selected) throw new ForbiddenException('This student is not linked to your parent account.');
      return selected.childId;
    }
    if (requested && requested !== user.id) throw new ForbiddenException('You can report only for your own account.');
    return user.id;
  }
  private async audit(itemId: string, user: JwtUser, action: string, details?: string, claimId?: string) {
    return this.prisma.schoolItemAudit.create({ data: { schoolId: user.schoolId, itemId, claimId: claimId ?? null, actorId: user.id, action, details: details?.slice(0, 1000) ?? null } });
  }
  private validatePhoto(file?: Express.Multer.File) {
    if (!file) return;
    if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.mimetype)) throw new BadRequestException('Upload a JPG, PNG, or WebP photo.');
  }
  private async privateImageUrl(key?: string | null) { return key ? feedR2Storage.signedReadUrl(key) : null; }

  async report(user: JwtUser, body: any, file?: Express.Multer.File) {
    if (!['ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('This account cannot report campus belongings.');
    const reportType = String(body.reportType ?? '').toUpperCase();
    const itemName = String(body.itemName ?? '').trim();
    const category = String(body.category ?? '').trim();
    const description = String(body.description ?? '').trim();
    const location = String(body.location ?? '').trim();
    const eventDate = new Date(body.eventDate);
    if (!['LOST', 'FOUND'].includes(reportType)) throw new BadRequestException('Choose Lost or Found.');
    if (!itemName || itemName.length > 120) throw new BadRequestException('Enter an item name up to 120 characters.');
    if (!CATEGORIES.includes(category)) throw new BadRequestException('Choose a valid item category.');
    if (!description || description.length > 3000) throw new BadRequestException('Enter a description up to 3000 characters.');
    if (!location || location.length > 180) throw new BadRequestException('Enter where the item was lost or found.');
    if (Number.isNaN(eventDate.getTime()) || eventDate.getTime() > Date.now() + 86400000) throw new BadRequestException('Choose a valid date no later than tomorrow.');
    this.validatePhoto(file);
    const ownerId = await this.ownerFor(user, body.ownerId?.toString());
    let photoKey: string | null = null;
    if (file) photoKey = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'school-lost-found' });
    try {
      const item = await this.prisma.schoolLostFoundItem.create({ data: {
        schoolId: user.schoolId, reportType, itemName, category, description, eventDate,
        approximateTime: String(body.approximateTime ?? '').trim().slice(0, 20) || null,
        location, identifyingInfo: String(body.identifyingInfo ?? '').trim().slice(0, 1000) || null,
        photoKey, reporterId: user.id, ownerId,
        status: this.admin(user) ? 'PENDING_VERIFICATION' : 'PENDING_VERIFICATION',
      } });
      await this.audit(item.id, user, 'REPORTED', `${reportType}: ${itemName}`);
      const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
      await this.notifications.createNotifications(admins.map(admin => admin.id), { actorId: user.id, type: 'LOST_FOUND_REPORT', title: `New ${reportType.toLowerCase()} item report`, message: `${itemName} was reported at ${location}.`, entityId: item.id, entityType: 'SchoolLostFoundItem' });
      return { ...item, photoUrl: await this.privateImageUrl(photoKey) };
    } catch (error) {
      if (photoKey) await feedR2Storage.deleteObject(photoKey).catch(() => undefined);
      throw error;
    }
  }

  private async notifyMatches(found: { id: string; schoolId: string; itemName: string; category: string; description: string; location: string; eventDate: Date }) {
    const lostItems = await this.prisma.schoolLostFoundItem.findMany({ where: { schoolId: found.schoolId, reportType: 'LOST', status: 'VERIFIED', deletedAt: null, category: found.category, eventDate: { gte: new Date(found.eventDate.getTime() - 30 * 86400000), lte: new Date(found.eventDate.getTime() + 30 * 86400000) } }, select: { id: true, ownerId: true, itemName: true, description: true, location: true } });
    const words = `${found.itemName} ${found.description}`.toLowerCase().split(/\W+/).filter(word => word.length > 3);
    for (const lost of lostItems) {
      const haystack = `${lost.itemName} ${lost.description} ${lost.location}`.toLowerCase();
      const score = words.filter(word => haystack.includes(word)).length + (lost.location.toLowerCase() === found.location.toLowerCase() ? 2 : 0);
      if (score < 1) continue;
      await this.notifications.createNotifications([...new Set([lost.ownerId, ...(await this.linkedParents([lost.ownerId]))])], { type: 'LOST_FOUND_MATCH', title: 'A possible item match was found', message: `A verified ${found.category.toLowerCase()} item may match your ${lost.itemName} report. Review it in Lost & Found.`, entityId: found.id, entityType: 'SchoolLostFoundItem' });
    }
  }

  private async notifyFoundMatchesForLost(lost: { id: string; schoolId: string; ownerId: string; itemName: string; category: string; description: string; identifyingInfo: string | null; location: string; eventDate: Date }) {
    const foundItems = await this.prisma.schoolLostFoundItem.findMany({ where: { schoolId: lost.schoolId, reportType: 'FOUND', status: { in: ['PUBLISHED', 'READY_FOR_COLLECTION'] }, deletedAt: null, category: lost.category, eventDate: { gte: new Date(lost.eventDate.getTime() - 30 * 86400000), lte: new Date(lost.eventDate.getTime() + 30 * 86400000) } }, select: { id: true, itemName: true, description: true, identifyingInfo: true, location: true } });
    const words = `${lost.itemName} ${lost.description} ${lost.identifyingInfo ?? ''}`.toLowerCase().split(/\W+/).filter(word => word.length > 3);
    for (const found of foundItems) {
      const haystack = `${found.itemName} ${found.description} ${found.identifyingInfo ?? ''} ${found.location}`.toLowerCase();
      const score = words.filter(word => haystack.includes(word)).length + (lost.location.toLowerCase() === found.location.toLowerCase() ? 2 : 0);
      if (score < 1) continue;
      await this.notifications.createNotifications([...new Set([lost.ownerId, ...(await this.linkedParents([lost.ownerId]))])], { type: 'LOST_FOUND_MATCH', title: 'A possible found item match', message: `A verified ${lost.category.toLowerCase()} report may match your ${lost.itemName}. Review the possible match in Lost & Found.`, entityId: found.id, entityType: 'SchoolLostFoundItem' });
    }
  }

  private itemVisibility(user: JwtUser, childIds: string[] = []) {
    if (this.admin(user)) return {};
    if (user.role === 'TEACHER') return { OR: [{ reportType: 'FOUND', status: { in: ['PUBLISHED', 'READY_FOR_COLLECTION'] } }, { reporterId: user.id }, { ownerId: user.id }] };
    if (user.role === 'PARENT') return { OR: [{ reportType: 'FOUND', status: { in: ['PUBLISHED', 'READY_FOR_COLLECTION'] } }, { ownerId: { in: childIds } }, { reporterId: user.id }] };
    return { OR: [{ reportType: 'FOUND', status: { in: ['PUBLISHED', 'READY_FOR_COLLECTION'] } }, { ownerId: user.id }, { reporterId: user.id }] };
  }

  async list(user: JwtUser, query: any) {
    const page = Math.max(1, Number.parseInt(query.page, 10) || 1);
    const pageSize = Math.min(60, Math.max(1, Number.parseInt(query.pageSize, 10) || 24));
    const visibility = this.itemVisibility(user, user.role === 'PARENT' ? await this.linkedChildren(user) : []);
    const where: any = { schoolId: user.schoolId, deletedAt: null };
    const conditions: any[] = [];
    if (visibility.OR) conditions.push({ OR: visibility.OR });
    if (query.reportType && ['LOST', 'FOUND'].includes(String(query.reportType).toUpperCase())) where.reportType = String(query.reportType).toUpperCase();
    if (query.status && this.admin(user)) where.status = String(query.status).toUpperCase();
    if (query.category && query.category !== 'ALL') where.category = String(query.category);
    if (query.location) where.location = { contains: String(query.location), mode: 'insensitive' };
    if (query.search) conditions.push({ OR: [
      { itemName: { contains: String(query.search), mode: 'insensitive' } },
      { description: { contains: String(query.search), mode: 'insensitive' } },
      { identifyingInfo: { contains: String(query.search), mode: 'insensitive' } },
    ] });
    const from = query.from ? new Date(query.from) : undefined;
    const to = query.to ? new Date(query.to) : undefined;
    if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Invalid date filter.');
    if (from || to) where.eventDate = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
    if (conditions.length) where.AND = conditions;
    const [total, rows] = await Promise.all([
      this.prisma.schoolLostFoundItem.count({ where }),
      this.prisma.schoolLostFoundItem.findMany({ where, include: { reporter: { select: { id: true, name: true, role: true } }, owner: { select: { id: true, name: true, role: true } }, handovers: { orderBy: { collectedAt: 'desc' }, take: 1 } }, orderBy: { createdAt: 'desc' }, skip: (page - 1) * pageSize, take: pageSize }),
    ]);
    const items = await Promise.all(rows.map(async row => {
      const result: any = { ...row, photoUrl: await this.privateImageUrl(row.photoKey), canClaim: row.reportType === 'FOUND' && ['PUBLISHED', 'READY_FOR_COLLECTION'].includes(row.status) };
      if (!this.admin(user)) {
        result.reporter = { name: 'School member', role: 'SCHOOL' };
        delete result.reporterId;
        delete result.ownerId;
        delete result.verifiedById;
        delete result.rejectionReason;
        if (row.reportType === 'FOUND') delete result.identifyingInfo;
      }
      return result;
    }));
    return { items, total, page, pageSize, hasMore: page * pageSize < total };
  }

  async dashboard(user: JwtUser) {
    const ownerIds = user.role === 'PARENT' ? await this.linkedChildren(user) : [user.id];
    const school = await this.prisma.school.findUnique({ where: { id: user.schoolId }, select: { lostFoundRetentionDays: true } });
    const retentionDays = Math.max(1, school?.lostFoundRetentionDays ?? 30);
    const where: any = { schoolId: user.schoolId, deletedAt: null };
    if (!this.admin(user) && user.role !== 'TEACHER') where.ownerId = { in: ownerIds };
    const [lost, found, pendingVerification, pendingClaims, returned, unclaimed, mineLost, mineFound, ownClaims] = await Promise.all([
      this.prisma.schoolLostFoundItem.count({ where: { ...where, reportType: 'LOST' } }),
      this.prisma.schoolLostFoundItem.count({ where: { ...where, reportType: 'FOUND' } }),
      this.prisma.schoolLostFoundItem.count({ where: { ...where, status: 'PENDING_VERIFICATION' } }),
      this.prisma.schoolItemClaim.count({ where: { schoolId: user.schoolId, status: 'PENDING', ...(this.admin(user) || user.role === 'TEACHER' ? {} : user.role === 'PARENT' ? { OR: [{ claimantId: user.id }, { claimedForId: { in: ownerIds } }] } : { claimantId: user.id }) } }),
      this.prisma.schoolLostFoundItem.count({ where: { ...where, status: 'RETURNED' } }),
      this.prisma.schoolLostFoundItem.count({ where: { ...where, reportType: 'FOUND', status: { in: ['PUBLISHED', 'READY_FOR_COLLECTION'] }, claims: { none: { status: { in: ACTIVE_CLAIMS } } }, createdAt: { lte: new Date(Date.now() - retentionDays * 86400000) } } }),
      this.prisma.schoolLostFoundItem.count({ where: { schoolId: user.schoolId, reportType: 'LOST', ownerId: { in: ownerIds }, deletedAt: null } }),
      this.prisma.schoolLostFoundItem.count({ where: { schoolId: user.schoolId, reportType: 'FOUND', ownerId: { in: ownerIds }, deletedAt: null } }),
      this.prisma.schoolItemClaim.count({ where: { schoolId: user.schoolId, claimantId: user.id } }),
    ]);
    return this.admin(user) ? { totalLost: lost, totalFound: found, pendingVerification, pendingClaims, returned, unclaimed } : { myLost: mineLost, myFound: mineFound, pendingVerification, pendingClaims: ownClaims, returned, unclaimed, totalLost: lost, totalFound: found };
  }

  async verify(user: JwtUser, id: string, body: any) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators verify item reports.');
    const item = await this.prisma.schoolLostFoundItem.findFirst({ where: { id, schoolId: user.schoolId, deletedAt: null } });
    if (!item) throw new NotFoundException('Item report not found.');
    if (item.status !== 'PENDING_VERIFICATION') throw new BadRequestException('This report is no longer awaiting verification.');
    const decision = String(body.decision ?? '').toUpperCase();
    if (!['APPROVE', 'REJECT'].includes(decision)) throw new BadRequestException('Choose approve or reject.');
    const storageLocation = String(body.storageLocation ?? '').trim();
    if (decision === 'APPROVE' && item.reportType === 'FOUND' && !storageLocation) throw new BadRequestException('Add the secure storage location before publishing a found item.');
    const status = decision === 'REJECT' ? 'REJECTED' : item.reportType === 'FOUND' ? (body.publish === false ? 'STORED' : 'PUBLISHED') : 'VERIFIED';
    const updated = await this.prisma.schoolLostFoundItem.update({ where: { id }, data: { status, storageLocation: storageLocation || null, verifiedById: user.id, verifiedAt: new Date(), rejectionReason: decision === 'REJECT' ? String(body.reason ?? '').trim().slice(0, 800) || 'Not approved' : null } });
    await this.audit(id, user, decision === 'APPROVE' ? status : 'REJECTED', storageLocation);
    await this.notifications.createNotifications([...new Set([item.ownerId, item.reporterId])], { actorId: user.id, type: 'LOST_FOUND_VERIFICATION', title: decision === 'APPROVE' ? 'Item report verified' : 'Item report not approved', message: decision === 'APPROVE' ? `${item.itemName} was verified.` : `The ${item.itemName} report was not approved. ${String(body.reason ?? '').trim()}`, entityId: id, entityType: 'SchoolLostFoundItem' });
    if (status === 'PUBLISHED') await this.notifyMatches(updated);
    if (status === 'VERIFIED' && updated.reportType === 'LOST') await this.notifyFoundMatchesForLost(updated);
    return updated;
  }

  async createClaim(user: JwtUser, itemId: string, body: any, file?: Express.Multer.File) {
    if (!['STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('Only students or parents can claim belongings.');
    const item = await this.prisma.schoolLostFoundItem.findFirst({ where: { id: itemId, schoolId: user.schoolId, reportType: 'FOUND', status: 'PUBLISHED', deletedAt: null } });
    if (!item) throw new NotFoundException('This found item is not available to claim.');
    const ownershipEvidence = String(body.ownershipEvidence ?? '').trim();
    if (ownershipEvidence.length < 8 || ownershipEvidence.length > 2000) throw new BadRequestException('Describe an identifying detail between 8 and 2000 characters.');
    const claimedForId = await this.ownerFor(user, body.claimedForId?.toString());
    if (claimedForId === item.ownerId) throw new BadRequestException('You cannot claim an item reported as your own.');
    const existing = await this.prisma.schoolItemClaim.findFirst({ where: { schoolId: user.schoolId, itemId, claimantId: user.id, status: { in: ACTIVE_CLAIMS } }, select: { id: true } });
    if (existing) throw new BadRequestException('You already have an active claim for this item.');
    this.validatePhoto(file);
    let evidenceKey: string | null = null;
    if (file) evidenceKey = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'school-lost-found-evidence' });
    try {
      const claim = await this.prisma.schoolItemClaim.create({ data: { schoolId: user.schoolId, itemId, claimantId: user.id, claimedForId, ownershipEvidence, evidenceKey } });
      await this.audit(itemId, user, 'CLAIM_SUBMITTED', ownershipEvidence, claim.id);
      const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
      await this.notifications.createNotifications(admins.map(admin => admin.id), { actorId: user.id, type: 'LOST_FOUND_CLAIM', title: 'New item claim', message: `A claim was submitted for ${item.itemName}.`, entityId: claim.id, entityType: 'SchoolItemClaim' });
      return claim;
    } catch (error) {
      if (evidenceKey) await feedR2Storage.deleteObject(evidenceKey).catch(() => undefined);
      throw error;
    }
  }

  private async canAccessClaim(user: JwtUser, claim: { claimantId: string; claimedForId: string }) {
    if (this.admin(user) || claim.claimantId === user.id) return true;
    if (user.role === 'PARENT') return (await this.linkedChildren(user)).includes(claim.claimedForId);
    return false;
  }

  async claims(user: JwtUser) {
    const where: any = { schoolId: user.schoolId };
    if (!this.admin(user)) {
      if (user.role === 'PARENT') where.OR = [{ claimantId: user.id }, { claimedForId: { in: await this.linkedChildren(user) } }];
      else where.claimantId = user.id;
    }
    const rows = await this.prisma.schoolItemClaim.findMany({ where, include: { item: { select: { id: true, itemName: true, category: true, location: true, eventDate: true, status: true, storageLocation: true, ownerId: true } }, claimant: { select: { id: true, name: true, role: true } }, claimedFor: { select: { id: true, name: true, role: true, studentProfile: { select: { rollNo: true, classRoom: { select: { name: true, section: true } } } } } } }, orderBy: { createdAt: 'desc' }, take: 200 });
    return Promise.all(rows.map(async row => ({ ...row, evidenceUrl: this.admin(user) || row.claimantId === user.id ? await this.privateImageUrl(row.evidenceKey) : null })));
  }

  async reviewClaim(user: JwtUser, id: string, body: any) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can decide ownership claims.');
    const claim = await this.prisma.schoolItemClaim.findFirst({ where: { id, schoolId: user.schoolId }, include: { item: true } });
    if (!claim) throw new NotFoundException('Claim not found.');
    if (claim.status !== 'PENDING') throw new BadRequestException('This claim has already been reviewed.');
    const decision = String(body.decision ?? '').toUpperCase();
    if (!['APPROVE', 'REJECT'].includes(decision)) throw new BadRequestException('Choose approve or reject.');
    const remarks = String(body.remarks ?? '').trim();
    if (decision === 'REJECT' && !remarks) throw new BadRequestException('A rejection reason is required.');
    try {
      const updated = await this.prisma.$transaction(async tx => {
        if (decision === 'APPROVE') {
          const winner = await tx.schoolItemClaim.findFirst({ where: { itemId: claim.itemId, status: { in: ['APPROVED', 'READY_FOR_COLLECTION', 'RETURNED'] }, id: { not: id } } });
          if (winner) throw new BadRequestException('Another claim has already been approved for this item.');
        }
        const result = await tx.schoolItemClaim.updateMany({ where: { id, schoolId: user.schoolId, status: 'PENDING' }, data: { status: decision === 'APPROVE' ? 'READY_FOR_COLLECTION' : 'REJECTED', reviewedById: user.id, reviewedAt: new Date(), remarks: remarks || null } });
        if (!result.count) throw new BadRequestException('This claim has already been decided. Refresh and try again.');
        if (decision === 'APPROVE') await tx.schoolLostFoundItem.update({ where: { id: claim.itemId }, data: { status: 'READY_FOR_COLLECTION' } });
        await tx.schoolItemAudit.create({ data: { schoolId: user.schoolId, itemId: claim.itemId, claimId: id, actorId: user.id, action: decision === 'APPROVE' ? 'CLAIM_READY_FOR_COLLECTION' : 'CLAIM_REJECTED', details: remarks || null } });
        return tx.schoolItemClaim.findUnique({ where: { id } });
      });
      await this.notifications.createNotifications([...new Set([claim.claimantId, claim.claimedForId])], { actorId: user.id, type: 'LOST_FOUND_CLAIM', title: decision === 'APPROVE' ? 'Claim approved for collection' : 'Claim declined', message: decision === 'APPROVE' ? `${claim.item.itemName} is ready for collection from ${claim.item.storageLocation ?? 'the school office'}.` : remarks, entityId: id, entityType: 'SchoolItemClaim' });
      await this.notifications.createNotification({ recipientId: claim.item.ownerId, actorId: user.id, type: 'LOST_FOUND_CLAIM', title: decision === 'APPROVE' ? 'Found item claim approved' : 'Claim declined', message: `${claim.item.itemName}: ${decision === 'APPROVE' ? 'ownership was verified' : 'the claim was declined'}.`, entityId: id, entityType: 'SchoolItemClaim' });
      return updated;
    } catch (error: any) {
      if (error?.code === 'P2002') throw new BadRequestException('Another claim has already been approved for this item.');
      throw error;
    }
  }

  async handover(user: JwtUser, claimId: string, body: any) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can record item handovers.');
    const claim = await this.prisma.schoolItemClaim.findFirst({ where: { id: claimId, schoolId: user.schoolId }, include: { item: true } });
    if (!claim) throw new NotFoundException('Claim not found.');
    if (claim.status !== 'READY_FOR_COLLECTION') throw new BadRequestException('Only an approved claim awaiting collection can be handed over.');
    const receiverName = String(body.receiverName ?? '').trim();
    const receiverRole = String(body.receiverRole ?? '').trim().toUpperCase();
    if (!receiverName || receiverName.length > 120) throw new BadRequestException('Enter the receiver’s name.');
    if (!['STUDENT', 'PARENT', 'TEACHER', 'OTHER'].includes(receiverRole)) throw new BadRequestException('Choose the receiver role.');
    const receiverId = String(body.receiverId ?? '');
    if (![claim.claimedForId, claim.claimantId].includes(receiverId)) throw new BadRequestException('Select the claimant or linked student who is collecting the item.');
    const receiver = await this.prisma.user.findFirst({ where: { id: receiverId, schoolId: user.schoolId }, select: { name: true, role: true } });
    if (!receiver || receiver.name !== receiverName || receiver.role !== receiverRole) throw new BadRequestException('Receiver details do not match the approved claim.');
    const result = await this.prisma.$transaction(async tx => {
      const updated = await tx.schoolItemClaim.updateMany({ where: { id: claimId, status: 'READY_FOR_COLLECTION' }, data: { status: 'RETURNED', reviewedAt: new Date() } });
      if (!updated.count) throw new BadRequestException('This item has already been handed over.');
      const handover = await tx.schoolItemHandover.create({ data: { schoolId: user.schoolId, itemId: claim.itemId, claimId, receiverName, receiverRole, verifiedById: user.id, notes: String(body.notes ?? '').trim().slice(0, 1000) || null } });
      await tx.schoolLostFoundItem.update({ where: { id: claim.itemId }, data: { status: 'RETURNED' } });
      await tx.schoolItemAudit.create({ data: { schoolId: user.schoolId, itemId: claim.itemId, claimId, actorId: user.id, action: 'HANDED_OVER', details: `${receiverName} (${receiverRole})` } });
      return handover;
    });
    const parents = await this.linkedParents([claim.claimedForId, claim.item.ownerId]);
    await this.notifications.createNotifications([...new Set([claim.claimantId, claim.claimedForId, claim.item.ownerId, ...parents])], { actorId: user.id, type: 'LOST_FOUND_HANDOVER', title: 'Belonging returned', message: `${claim.item.itemName} was handed over to ${receiverName}.`, entityId: claim.itemId, entityType: 'SchoolLostFoundItem' });
    return result;
  }

  async handovers(user: JwtUser) {
    const where: any = { schoolId: user.schoolId };
    if (!this.admin(user)) where.claim = user.role === 'PARENT' ? { OR: [{ claimantId: user.id }, { claimedForId: { in: await this.linkedChildren(user) } }] } : { claimantId: user.id };
    return this.prisma.schoolItemHandover.findMany({ where, include: { item: { select: { id: true, itemName: true, category: true } }, claim: { select: { claimantId: true, claimedForId: true } } }, orderBy: { collectedAt: 'desc' }, take: 200 });
  }

  async matches(user: JwtUser) {
    const ownerIds = await this.allowedOwners(user);
    const lost = await this.prisma.schoolLostFoundItem.findMany({ where: { schoolId: user.schoolId, ...(this.admin(user) ? {} : { ownerId: { in: ownerIds } }), reportType: 'LOST', status: { in: ['VERIFIED', 'PENDING_VERIFICATION'] }, deletedAt: null }, orderBy: { createdAt: 'desc' }, take: 100 });
    const result: any[] = [];
    for (const item of lost) {
      const candidates = await this.prisma.schoolLostFoundItem.findMany({ where: { schoolId: user.schoolId, reportType: 'FOUND', status: { in: ['PUBLISHED', 'READY_FOR_COLLECTION'] }, deletedAt: null, category: item.category, eventDate: { gte: new Date(item.eventDate.getTime() - 30 * 86400000), lte: new Date(item.eventDate.getTime() + 30 * 86400000) } }, orderBy: { eventDate: 'desc' }, take: 30 });
      const words = `${item.itemName} ${item.description} ${item.identifyingInfo ?? ''}`.toLowerCase().split(/\W+/).filter(word => word.length > 3);
      for (const found of candidates) {
        const haystack = `${found.itemName} ${found.description} ${found.identifyingInfo ?? ''} ${found.location}`.toLowerCase();
        const score = words.filter(word => haystack.includes(word)).length + (item.location.toLowerCase() === found.location.toLowerCase() ? 2 : 0);
        if (score < 1) continue;
        const safeFound: any = { ...found, photoUrl: await this.privateImageUrl(found.photoKey) };
        delete safeFound.reporterId;
        delete safeFound.ownerId;
        delete safeFound.verifiedById;
        delete safeFound.identifyingInfo;
        result.push({ lostItemId: item.id, score, foundItem: safeFound });
      }
    }
    return result.sort((a, b) => b.score - a.score).slice(0, 40);
  }

  async archive(user: JwtUser, id: string) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can archive unclaimed items.');
    const item = await this.prisma.schoolLostFoundItem.findFirst({ where: { id, schoolId: user.schoolId, reportType: 'FOUND', deletedAt: null } });
    if (!item) throw new NotFoundException('Found item not found.');
    const activeClaim = await this.prisma.schoolItemClaim.findFirst({ where: { itemId: id, status: { in: ACTIVE_CLAIMS } } });
    if (activeClaim) throw new BadRequestException('This item has an active claim and cannot be archived.');
    const school = await this.prisma.school.findUnique({ where: { id: user.schoolId }, select: { lostFoundRetentionDays: true } });
    const retentionDays = Math.max(1, school?.lostFoundRetentionDays ?? 30);
    if (Date.now() - item.createdAt.getTime() < retentionDays * 86400000) throw new BadRequestException(`Keep an item in storage for at least ${retentionDays} days before archiving.`);
    const updated = await this.prisma.schoolLostFoundItem.update({ where: { id }, data: { status: 'ARCHIVED', archivedAt: new Date(), deletedAt: new Date() } });
    await this.audit(id, user, 'ARCHIVED', `Unclaimed after the ${retentionDays} day storage period.`);
    return updated;
  }

  async remind(user: JwtUser, id: string) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can send claim reminders.');
    const item = await this.prisma.schoolLostFoundItem.findFirst({ where: { id, schoolId: user.schoolId, reportType: 'FOUND', deletedAt: null } });
    if (!item) throw new NotFoundException('Found item not found.');
    const recipientIds = [item.ownerId, ...(await this.prisma.schoolItemClaim.findMany({ where: { itemId: id, status: 'PENDING' }, select: { claimantId: true } })).map(row => row.claimantId)];
    await this.notifications.createNotifications(recipientIds, { actorId: user.id, type: 'LOST_FOUND_REMINDER', title: 'Lost & Found reminder', message: `${item.itemName} is still waiting at the school office.`, entityId: id, entityType: 'SchoolLostFoundItem' });
    return { sent: [...new Set(recipientIds)].length };
  }
}
