import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';
import { AwardCreditsDto, CreditRequestDto, RejectCreditRequestDto, ReviewCreditRequestDto, RevokeCreditsDto, SaveCategoryDto, SaveCreditSettingsDto, SaveMilestoneDto } from './dto/credits.dto';

const DEFAULT_CATEGORIES = [
  ['Academic Excellence', 'Schoolwork, examinations and academic growth.', 'school'],
  ['Attendance', 'Attendance, punctuality and consistency.', 'event_available'],
  ['Sports', 'Sports participation, teamwork and achievement.', 'sports_soccer'],
  ['Discipline & Behaviour', 'Respect, responsibility and positive behaviour.', 'volunteer_activism'],
  ['Extracurricular', 'Arts, culture, clubs and competitions.', 'palette'],
  ['Leadership', 'Leadership, service and teamwork.', 'groups'],
  ['Special Achievement', 'Innovation, creativity and special recognition.', 'auto_awesome'],
] as const;
const DEFAULT_MILESTONES = [[50, 'Rising Star'], [100, 'Young Achiever'], [250, 'Excellence Award'], [500, 'Champion'], [1000, 'Outstanding Performer']] as const;

@Injectable()
export class CreditsService {
  constructor(private readonly db: PrismaService, private readonly notifications: NotificationsService) {}

  private admin(user: JwtUser) { if (user.role !== 'ADMIN') throw new ForbiddenException('Only school administrators can manage credits.'); }

  private async defaults(schoolId: string) {
    await Promise.all([
      this.db.achievementCategory.createMany({ data: DEFAULT_CATEGORIES.map(([name, description, icon]) => ({ schoolId, name, description, icon })), skipDuplicates: true }),
      this.db.creditMilestone.createMany({ data: DEFAULT_MILESTONES.map(([threshold, name]) => ({ schoolId, threshold, name })), skipDuplicates: true }),
      this.db.schoolCreditSettings.upsert({ where: { schoolId }, create: { schoolId }, update: {} }),
    ]);
  }

  private async studentProfile(user: JwtUser, childId?: string) {
    let userId = user.id;
    if (user.role === 'PARENT') {
      if (!childId) throw new BadRequestException('Select a linked child to view their credits.');
      const link = await this.db.parentChild.findFirst({ where: { parentId: user.id, childId, child: { schoolId: user.schoolId } }, select: { id: true } });
      if (!link) throw new ForbiddenException('This student is not linked to your account.');
      userId = childId;
    }
    const profile = await this.db.studentProfile.findFirst({ where: { userId, schoolId: user.schoolId, status: 'ACTIVE' }, include: { user: { select: { id: true, name: true, avatarUrl: true } }, classRoom: { select: { id: true, name: true, section: true, academicYear: true } } } });
    if (!profile) throw new ForbiddenException('An active student profile was not found.');
    return profile;
  }

  async children(user: JwtUser) {
    if (user.role !== 'PARENT') throw new ForbiddenException('Only parents can view linked children.');
    const rows = await this.db.parentChild.findMany({
      where: { parentId: user.id, child: { schoolId: user.schoolId, status: 'ACTIVE' } },
      select: { child: { select: {
        id: true, name: true, avatarUrl: true,
        studentProfile: { select: { id: true, classRoom: { select: { name: true, section: true } } } },
      } } },
    });
    return rows.map(row => row.child).filter(child => child.studentProfile);
  }

  async students(user: JwtUser, query: Record<string, string>) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException();
    let classIds: string[] | undefined;
    if (user.role === 'TEACHER') {
      const teacher = await this.db.teacherProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { id: true, classRoomIds: true } });
      if (!teacher) return { items: [], total: 0, page: 1, limit: Math.min(100, Math.max(1, Number(query.limit) || 100)), pages: 0 };
      const assigned = await this.db.classSubject.findMany({ where: { teacherProfileId: teacher.id, isActive: true }, select: { classRoomId: true } });
      classIds = [...new Set([...teacher.classRoomIds, ...assigned.map(row => row.classRoomId)])];
      if (query.classRoomId && !classIds.includes(query.classRoomId)) throw new ForbiddenException('This class is outside your assigned classes.');
    }
    const page = Math.max(1, Number(query.page) || 1); const limit = Math.min(100, Math.max(1, Number(query.limit) || 100));
    const where: Prisma.StudentProfileWhereInput = { schoolId: user.schoolId, status: 'ACTIVE', ...(classIds ? { classRoomId: { in: classIds } } : {}), ...(query.classRoomId ? { classRoomId: query.classRoomId } : {}), ...(query.search ? { OR: [{ user: { name: { contains: query.search, mode: 'insensitive' } } }, { admissionNo: { contains: query.search, mode: 'insensitive' } }] } : {}) };
    const [items, total] = await Promise.all([
      this.db.studentProfile.findMany({ where, include: { user: { select: { id: true, name: true, avatarUrl: true } }, classRoom: { select: { id: true, name: true, section: true } }, creditAccount: { select: { totalCredits: true } } }, orderBy: [{ classRoom: { name: 'asc' } }, { user: { name: 'asc' } }], skip: (page - 1) * limit, take: limit }),
      this.db.studentProfile.count({ where }),
    ]);
    return { items, total, page, limit, pages: Math.ceil(total / limit) };
  }

  async categories(user: JwtUser) {
    await this.defaults(user.schoolId);
    return this.db.achievementCategory.findMany({ where: { schoolId: user.schoolId, ...(user.role === 'STUDENT' || user.role === 'PARENT' ? { isActive: true } : {}) }, orderBy: { name: 'asc' } });
  }

  async saveCategory(user: JwtUser, dto: SaveCategoryDto, id?: string) {
    this.admin(user);
    const name = dto.name.trim();
    if (!name) throw new BadRequestException('Category name is required.');
    if (id) {
      const row = await this.db.achievementCategory.findFirst({ where: { id, schoolId: user.schoolId } });
      if (!row) throw new NotFoundException('Achievement category not found.');
      return this.db.achievementCategory.update({ where: { id }, data: { name, description: dto.description, icon: dto.icon, isActive: dto.isActive } });
    }
    return this.db.achievementCategory.create({ data: { schoolId: user.schoolId, name, description: dto.description, icon: dto.icon, isActive: dto.isActive ?? true } });
  }

  async milestones(user: JwtUser) {
    await this.defaults(user.schoolId);
    return this.db.creditMilestone.findMany({ where: { schoolId: user.schoolId, ...(user.role === 'STUDENT' || user.role === 'PARENT' ? { isActive: true } : {}) }, orderBy: { threshold: 'asc' } });
  }

  async saveMilestone(user: JwtUser, dto: SaveMilestoneDto, id?: string) {
    this.admin(user);
    const name = dto.name.trim();
    if (!name || !Number.isInteger(dto.threshold) || dto.threshold < 1) throw new BadRequestException('Enter a milestone name and a positive credit threshold.');
    if (id) {
      const row = await this.db.creditMilestone.findFirst({ where: { id, schoolId: user.schoolId } });
      if (!row) throw new NotFoundException('Credit milestone not found.');
      return this.db.creditMilestone.update({ where: { id }, data: { name, threshold: dto.threshold, icon: dto.icon, isActive: dto.isActive } });
    }
    return this.db.creditMilestone.create({ data: { schoolId: user.schoolId, name, threshold: dto.threshold, icon: dto.icon, isActive: dto.isActive ?? true } });
  }

  async settings(user: JwtUser) {
    await this.defaults(user.schoolId);
    return this.db.schoolCreditSettings.findUniqueOrThrow({ where: { schoolId: user.schoolId } });
  }

  async updateSettings(user: JwtUser, dto: SaveCreditSettingsDto) {
    this.admin(user);
    await this.defaults(user.schoolId);
    return this.db.schoolCreditSettings.update({ where: { schoolId: user.schoolId }, data: dto });
  }

  private async validateCategory(user: JwtUser, categoryId?: string) {
    if (!categoryId) return null;
    const row = await this.db.achievementCategory.findFirst({ where: { id: categoryId, schoolId: user.schoolId, isActive: true } });
    if (!row) throw new BadRequestException('Choose an active achievement category.');
    return row;
  }

  private async ensureBadges(tx: Prisma.TransactionClient, schoolId: string, studentProfileId: string, totalCredits: number) {
    const milestones = await tx.creditMilestone.findMany({ where: { schoolId, isActive: true, threshold: { lte: totalCredits } } });
    if (!milestones.length) return [];
    await tx.studentBadge.createMany({ data: milestones.map(item => ({ schoolId, studentProfileId, milestoneId: item.id, name: item.name, icon: item.icon })), skipDuplicates: true });
    return milestones;
  }

  private async recordAward(tx: Prisma.TransactionClient, user: JwtUser, student: { id: string; classRoomId: string | null }, details: { title: string; description?: string; reason: string; points: number; categoryId: string | null; categoryName: string; achievementDate: Date; evidenceUrl?: string; requestId?: string }) {
    const transaction = await tx.studentCreditTransaction.create({ data: { schoolId: user.schoolId, studentProfileId: student.id, classRoomId: student.classRoomId, categoryId: details.categoryId, actorId: user.id, requestId: details.requestId, title: details.title, description: details.description, reason: details.reason, points: details.points, type: 'AWARD', achievementDate: details.achievementDate } });
    await tx.studentAchievement.create({ data: { studentProfileId: student.id, transactionId: transaction.id, title: details.title, categoryName: details.categoryName, description: details.description, evidenceUrl: details.evidenceUrl, achievementDate: details.achievementDate } });
    const account = await tx.studentCreditAccount.upsert({ where: { studentProfileId: student.id }, create: { schoolId: user.schoolId, studentProfileId: student.id, totalCredits: details.points }, update: { totalCredits: { increment: details.points } } });
    await tx.creditAuditLog.create({ data: { schoolId: user.schoolId, transactionId: transaction.id, actorId: user.id, action: 'AWARD', reason: details.reason, details: { points: details.points } } });
    const badges = await this.ensureBadges(tx, user.schoolId, student.id, account.totalCredits);
    return { transaction, badges };
  }

  async award(user: JwtUser, dto: AwardCreditsDto) {
    const settings = await this.settings(user);
    if (user.role !== 'ADMIN' && !(user.role === 'TEACHER' && settings.teacherDirectAwards)) throw new ForbiddenException('Credit awards from teachers require administrator permission. Submit an achievement request instead.');
    const ids = [...new Set(dto.studentProfileIds)];
    if (!ids.length || ids.length > 300) throw new BadRequestException('Select between 1 and 300 students.');
    const students = await this.db.studentProfile.findMany({ where: { id: { in: ids }, schoolId: user.schoolId, status: 'ACTIVE' }, select: { id: true, userId: true, classRoomId: true } });
    if (students.length !== ids.length) throw new BadRequestException('One or more selected students are not active in this school.');
    if (user.role === 'TEACHER') await this.authorizeTeacherStudents(user, students);
    const category = await this.validateCategory(user, dto.categoryId);
    const date = dto.achievementDate ? new Date(dto.achievementDate) : new Date();
    const created = await this.db.$transaction(async tx => {
      const all: any[] = [];
      for (const student of students) all.push(await this.recordAward(tx, user, student, { ...dto, categoryId: category?.id ?? null, categoryName: category?.name ?? 'Special Achievement', achievementDate: date }));
      return all;
    });
    const studentUserIds = students.map(student => student.userId);
    await this.notifyParents(user, studentUserIds, dto.title, dto.points);
    await this.notifications.createNotifications(studentUserIds, { actorId: user.id, type: 'CREDIT_AWARDED', title: 'Achievement unlocked', message: `You received ${dto.points} credits for ${dto.title}.`, entityType: 'StudentAchievement', entityId: created[0]?.transaction.id });
    return { awarded: created.length, pointsEach: dto.points, transactions: created.map(item => item.transaction) };
  }

  private async authorizeTeacherStudents(user: JwtUser, students: { id: string; userId: string; classRoomId: string | null }[]) {
    const profile = await this.db.teacherProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { id: true, classRoomIds: true } });
    if (!profile) throw new ForbiddenException('An active teacher profile was not found.');
    const assigned = new Set(profile.classRoomIds);
    const additional = await this.db.classSubject.findMany({ where: { teacherProfileId: profile.id, isActive: true }, select: { classRoomId: true } });
    for (const row of additional) assigned.add(row.classRoomId);
    if (students.some(student => !student.classRoomId || !assigned.has(student.classRoomId))) throw new ForbiddenException('You can award or request credits only for students in your assigned classes.');
  }

  async createRequest(user: JwtUser, dto: CreditRequestDto) {
    if (user.role !== 'TEACHER') throw new ForbiddenException('Only teachers can submit credit requests.');
    const student = await this.db.studentProfile.findFirst({ where: { id: dto.studentProfileId, schoolId: user.schoolId, status: 'ACTIVE' }, select: { id: true, userId: true, classRoomId: true } });
    if (!student) throw new NotFoundException('Student not found.');
    await this.authorizeTeacherStudents(user, [student]);
    const category = await this.validateCategory(user, dto.categoryId);
    const request = await this.db.studentCreditRequest.create({ data: { schoolId: user.schoolId, studentProfileId: student.id, classRoomId: student.classRoomId, categoryId: category?.id, teacherId: user.id, title: dto.title.trim(), description: dto.description, reason: dto.reason.trim(), proposedPoints: dto.proposedPoints, evidenceUrl: dto.evidenceUrl, achievementDate: dto.achievementDate ? new Date(dto.achievementDate) : new Date() } });
    const admins = await this.db.user.findMany({ where: { schoolId: user.schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
    await this.notifications.createNotifications(admins.map(item => item.id), { actorId: user.id, type: 'CREDIT_REQUEST', title: 'Achievement needs review', message: `${dto.title} was submitted for ${dto.proposedPoints} credits.`, entityId: request.id, entityType: 'CreditRequest' });
    return request;
  }

  async requests(user: JwtUser, query: Record<string, string>) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException();
    const page = Math.max(1, Number(query.page) || 1); const limit = Math.min(100, Math.max(1, Number(query.limit) || 30));
    const where: Prisma.StudentCreditRequestWhereInput = { schoolId: user.schoolId, ...(user.role === 'TEACHER' ? { teacherId: user.id } : {}), ...(query.status && query.status !== 'ALL' ? { status: query.status.toUpperCase() } : {}) };
    const [items, total] = await Promise.all([
      this.db.studentCreditRequest.findMany({ where, include: { studentProfile: { include: { user: { select: { name: true, avatarUrl: true } }, classRoom: { select: { name: true, section: true } } } }, category: true, teacher: { select: { name: true } } }, orderBy: { createdAt: 'desc' }, skip: (page - 1) * limit, take: limit }),
      this.db.studentCreditRequest.count({ where }),
    ]);
    return { items, total, page, limit, pages: Math.ceil(total / limit) };
  }

  async approve(user: JwtUser, id: string, dto: ReviewCreditRequestDto) {
    this.admin(user);
    const request = await this.db.studentCreditRequest.findFirst({ where: { id, schoolId: user.schoolId }, include: { studentProfile: { select: { id: true, userId: true, classRoomId: true } }, category: true } });
    if (!request) throw new NotFoundException('Credit request not found.');
    const approvedPoints = dto.approvedPoints ?? request.proposedPoints;
    if (!Number.isInteger(approvedPoints) || approvedPoints < 1) throw new BadRequestException('Approved credits must be a positive whole number.');
    const result = await this.db.$transaction(async tx => {
      const claimed = await tx.studentCreditRequest.updateMany({ where: { id, schoolId: user.schoolId, status: 'PENDING' }, data: { status: 'APPROVED', approvedPoints, reviewReason: dto.reason ?? null, reviewedById: user.id, reviewedAt: new Date() } });
      if (claimed.count !== 1) throw new BadRequestException('This credit request has already been reviewed.');
      const award = await this.recordAward(tx, user, request.studentProfile, { title: request.title, description: request.description ?? undefined, reason: request.reason, points: approvedPoints, categoryId: request.categoryId, categoryName: request.category?.name ?? 'Special Achievement', achievementDate: request.achievementDate, evidenceUrl: request.evidenceUrl ?? undefined, requestId: request.id });
      return award;
    });
    await this.notifications.createNotification({ recipientId: request.teacherId, actorId: user.id, type: 'CREDIT_REQUEST_APPROVED', title: 'Credit request approved', message: `${request.title} was approved for ${approvedPoints} credits.`, entityId: request.id, entityType: 'CreditRequest' });
    await this.notifyParents(user, [request.studentProfile.userId], request.title, approvedPoints);
    await this.notifications.createNotification({ recipientId: request.studentProfile.userId, actorId: user.id, type: 'CREDIT_AWARDED', title: 'Achievement unlocked', message: `You received ${approvedPoints} credits for ${request.title}.`, entityId: result.transaction.id, entityType: 'StudentAchievement' });
    return { requestId: id, transaction: result.transaction, badges: result.badges };
  }

  async reject(user: JwtUser, id: string, dto: RejectCreditRequestDto) {
    this.admin(user);
    const request = await this.db.studentCreditRequest.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!request) throw new NotFoundException('Credit request not found.');
    const result = await this.db.studentCreditRequest.updateMany({ where: { id, schoolId: user.schoolId, status: 'PENDING' }, data: { status: 'REJECTED', reviewReason: dto.reason.trim(), reviewedById: user.id, reviewedAt: new Date() } });
    if (result.count !== 1) throw new BadRequestException('This credit request has already been reviewed.');
    await this.notifications.createNotification({ recipientId: request.teacherId, actorId: user.id, type: 'CREDIT_REQUEST_REJECTED', title: 'Credit request declined', message: `${request.title}: ${dto.reason.trim()}`, entityId: id, entityType: 'CreditRequest' });
    return { id, status: 'REJECTED' };
  }

  async revoke(user: JwtUser, id: string, dto: RevokeCreditsDto) {
    this.admin(user);
    const original = await this.db.studentCreditTransaction.findFirst({ where: { id, schoolId: user.schoolId, type: 'AWARD' }, include: { studentProfile: { select: { id: true } } } });
    if (!original) throw new NotFoundException('Credit award not found.');
    if (!dto.reason.trim()) throw new BadRequestException('A reason is required to revoke an award.');
    return this.db.$transaction(async tx => {
      const account = await tx.studentCreditAccount.findUnique({ where: { studentProfileId: original.studentProfileId } });
      if (!account || account.totalCredits < original.points) throw new BadRequestException('The available balance does not allow this award to be revoked.');
      try {
        const reversal = await tx.studentCreditTransaction.create({ data: { schoolId: user.schoolId, studentProfileId: original.studentProfileId, classRoomId: original.classRoomId, categoryId: original.categoryId, actorId: user.id, reversalOfId: original.id, title: `Reversal: ${original.title}`, description: original.description, reason: dto.reason.trim(), points: -original.points, type: 'REVERSAL', achievementDate: new Date() } });
        await tx.studentCreditAccount.update({ where: { studentProfileId: original.studentProfileId }, data: { totalCredits: { decrement: original.points } } });
        await tx.creditAuditLog.create({ data: { schoolId: user.schoolId, transactionId: reversal.id, actorId: user.id, action: 'REVOKE', reason: dto.reason.trim(), details: { originalTransactionId: original.id, points: original.points } } });
        return reversal;
      } catch (error) {
        if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') throw new BadRequestException('This award has already been revoked.');
        throw error;
      }
    });
  }

  async transactions(user: JwtUser, query: Record<string, string>) {
    const page = Math.max(1, Number(query.page) || 1); const limit = Math.min(100, Math.max(1, Number(query.limit) || 30));
    const where: Prisma.StudentCreditTransactionWhereInput = { schoolId: user.schoolId };
    if (user.role === 'STUDENT' || user.role === 'PARENT') where.studentProfileId = (await this.studentProfile(user, query.childId)).id;
    else {
      if (user.role === 'TEACHER') where.actorId = user.id;
      if (query.classRoomId) where.classRoomId = query.classRoomId;
      if (query.categoryId) where.categoryId = query.categoryId;
      if (query.studentProfileId) where.studentProfileId = query.studentProfileId;
      if (query.search) where.OR = [{ title: { contains: query.search, mode: 'insensitive' } }, { reason: { contains: query.search, mode: 'insensitive' } }, { studentProfile: { user: { name: { contains: query.search, mode: 'insensitive' } } } }];
    }
    if (query.from || query.to) {
      const from = query.from ? new Date(query.from) : null; const to = query.to ? new Date(query.to) : null;
      if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Enter valid date filters.');
      if (to) to.setHours(23, 59, 59, 999);
      where.achievementDate = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
    }
    const [items, total] = await Promise.all([
      this.db.studentCreditTransaction.findMany({ where, include: { category: true, actor: { select: { id: true, name: true } }, studentProfile: { include: { user: { select: { id: true, name: true, avatarUrl: true } }, classRoom: { select: { id: true, name: true, section: true } } } }, reversal: { select: { id: true, reason: true, points: true, createdAt: true } } }, orderBy: { achievementDate: 'desc' }, skip: (page - 1) * limit, take: limit }),
      this.db.studentCreditTransaction.count({ where }),
    ]);
    return { items, total, page, limit, pages: Math.ceil(total / limit) };
  }

  async dashboard(user: JwtUser, childId?: string) {
    await this.defaults(user.schoolId);
    const now = new Date(); const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    if (user.role === 'ADMIN') {
      const [students, creditAggregate, thisMonth, achievementCount, studentsWithAchievements, pendingRequests, categories, top] = await Promise.all([
        this.db.studentProfile.count({ where: { schoolId: user.schoolId, status: 'ACTIVE' } }),
        this.db.studentCreditAccount.aggregate({ where: { schoolId: user.schoolId }, _sum: { totalCredits: true } }),
        this.db.studentCreditTransaction.aggregate({ where: { schoolId: user.schoolId, type: 'AWARD', createdAt: { gte: monthStart } }, _sum: { points: true } }),
        this.db.studentAchievement.count({ where: { transaction: { schoolId: user.schoolId } } }),
        this.db.studentCreditAccount.count({ where: { schoolId: user.schoolId, totalCredits: { gt: 0 } } }),
        this.db.studentCreditRequest.count({ where: { schoolId: user.schoolId, status: 'PENDING' } }),
        this.db.achievementCategory.count({ where: { schoolId: user.schoolId, isActive: true } }),
        this.leaderboardRows(user.schoolId, { limit: '10' }),
      ]);
      return { role: 'ADMIN', totalStudents: students, totalCredits: creditAggregate._sum.totalCredits ?? 0, creditsThisMonth: thisMonth._sum.points ?? 0, totalAchievements: achievementCount, studentsWithAchievements, pendingRequests, activeCategories: categories, topStudents: top };
    }
    if (user.role === 'TEACHER') {
      const [awarded, students, pending, approved, rejected, recent] = await Promise.all([
        this.db.studentCreditTransaction.aggregate({ where: { schoolId: user.schoolId, actorId: user.id, type: 'AWARD' }, _sum: { points: true } }),
        this.db.studentCreditTransaction.findMany({ where: { schoolId: user.schoolId, actorId: user.id, type: 'AWARD' }, distinct: ['studentProfileId'], select: { studentProfileId: true } }),
        this.db.studentCreditRequest.count({ where: { schoolId: user.schoolId, teacherId: user.id, status: 'PENDING' } }),
        this.db.studentCreditRequest.count({ where: { schoolId: user.schoolId, teacherId: user.id, status: 'APPROVED' } }),
        this.db.studentCreditRequest.count({ where: { schoolId: user.schoolId, teacherId: user.id, status: 'REJECTED' } }),
        this.db.studentCreditRequest.findMany({ where: { schoolId: user.schoolId, teacherId: user.id }, include: { studentProfile: { include: { user: { select: { name: true } }, classRoom: { select: { name: true, section: true } } } } }, orderBy: { createdAt: 'desc' }, take: 8 }),
      ]);
      return { role: 'TEACHER', totalCreditsAwarded: awarded._sum.points ?? 0, studentsRewarded: students.length, pendingRequests: pending, approvedRequests: approved, rejectedRequests: rejected, recent };
    }
    const profile = await this.studentProfile(user, childId);
    const [account, month, totalAchievements, latest, badges, settings, rankRows] = await Promise.all([
      this.db.studentCreditAccount.findUnique({ where: { studentProfileId: profile.id } }),
      this.db.studentCreditTransaction.aggregate({ where: { studentProfileId: profile.id, type: 'AWARD', createdAt: { gte: monthStart } }, _sum: { points: true } }),
      this.db.studentAchievement.count({ where: { studentProfileId: profile.id } }),
      this.db.studentAchievement.findFirst({ where: { studentProfileId: profile.id }, include: { transaction: { include: { actor: { select: { name: true } } } } }, orderBy: { achievementDate: 'desc' } }),
      this.db.studentBadge.findMany({ where: { studentProfileId: profile.id }, orderBy: { awardedAt: 'desc' } }),
      this.db.schoolCreditSettings.findUnique({ where: { schoolId: user.schoolId } }),
      this.leaderboardRows(user.schoolId, { ...(profile.classRoomId ? { classRoomId: profile.classRoomId } : {}), limit: '10000' }),
    ]);
    const permitted = user.role === 'STUDENT' ? settings?.studentLeaderboard !== false : settings?.parentLeaderboard !== false;
    return { role: user.role, student: { id: profile.id, userId: profile.userId, name: profile.user.name, avatarUrl: profile.user.avatarUrl, classRoom: profile.classRoom }, totalCredits: account?.totalCredits ?? 0, creditsThisMonth: month._sum.points ?? 0, totalAchievements, latest, badges, rank: permitted ? rankRows.findIndex(row => row.studentProfileId === profile.id) + 1 || null : null, leaderboardVisible: permitted };
  }

  async leaderboard(user: JwtUser, query: Record<string, string>) {
    await this.defaults(user.schoolId);
    if (user.role === 'STUDENT' || user.role === 'PARENT') {
      const settings = await this.settings(user);
      if (user.role === 'STUDENT' && !settings.studentLeaderboard || user.role === 'PARENT' && !settings.parentLeaderboard) return { visible: false, items: [] };
    }
    const rows = await this.leaderboardRows(user.schoolId, query);
    return { visible: true, items: rows };
  }

  private async leaderboardRows(schoolId: string, query: Record<string, string>) {
    const period = query.period?.toLowerCase(); const now = new Date();
    const from = period === 'monthly' ? new Date(now.getFullYear(), now.getMonth(), 1) : period === 'annual' ? new Date(now.getFullYear(), 0, 1) : null;
    const txWhere: Prisma.StudentCreditTransactionWhereInput = { schoolId, type: 'AWARD', ...(from ? { createdAt: { gte: from } } : {}), ...(query.categoryId ? { categoryId: query.categoryId } : {}), ...(query.classRoomId ? { studentProfile: { classRoomId: query.classRoomId } } : {}) };
    const credits = await this.db.studentCreditTransaction.groupBy({ by: ['studentProfileId'], where: txWhere, _sum: { points: true }, _count: { id: true }, orderBy: { _sum: { points: 'desc' } }, take: Math.min(10000, Number(query.limit) || 10) });
    const ids = credits.map(row => row.studentProfileId);
    const profiles = await this.db.studentProfile.findMany({ where: { id: { in: ids }, schoolId, status: 'ACTIVE', ...(query.classRoomId ? { classRoomId: query.classRoomId } : {}) }, include: { user: { select: { id: true, name: true, avatarUrl: true } }, classRoom: { select: { id: true, name: true, section: true } }, creditAccount: { select: { totalCredits: true } } } });
    const byId = new Map(credits.map(row => [row.studentProfileId, row]));
    return profiles.map(profile => ({ studentProfileId: profile.id, studentId: profile.user.id, name: profile.user.name, avatarUrl: profile.user.avatarUrl, classRoom: profile.classRoom, totalCredits: from ? byId.get(profile.id)?._sum.points ?? 0 : profile.creditAccount?.totalCredits ?? 0, achievementCount: byId.get(profile.id)?._count.id ?? 0 })).sort((a, b) => b.totalCredits - a.totalCredits || a.name.localeCompare(b.name)).map((row, index) => ({ ...row, rank: index + 1 }));
  }

  private async notifyParents(user: JwtUser, studentUserIds: string[], title: string, points: number) {
    if (!studentUserIds.length) return;
    const links = await this.db.parentChild.findMany({ where: { childId: { in: studentUserIds } }, select: { parentId: true } });
    await this.notifications.createNotifications([...new Set(links.map(link => link.parentId))], { actorId: user.id, type: 'CHILD_ACHIEVEMENT', title: 'Your child earned credits', message: `${title}: ${points} credits added.`, entityType: 'StudentAchievement' });
  }
}
