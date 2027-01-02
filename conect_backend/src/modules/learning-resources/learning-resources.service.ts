import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PracticeDto, ReviewQuestionDto, SaveQuestionDto, SaveResourceDto } from './dto/learning-resources.dto';

@Injectable()
export class LearningResourcesService {
  constructor(private readonly prisma: PrismaService) {}

  private async studentClass(user: JwtUser, childId?: string) {
    let studentId = user.id;
    if (user.role === 'PARENT') {
      if (!childId) throw new BadRequestException('Choose a linked child');
      const linked = await this.prisma.parentChild.findFirst({ where: { parentId: user.id, childId } });
      if (!linked) throw new ForbiddenException('This student is not linked to your account');
      studentId = childId;
    }
    const profile = await this.prisma.studentProfile.findFirst({ where: { userId: studentId, schoolId: user.schoolId, status: 'ACTIVE' }, select: { classRoomId: true } });
    if (!profile?.classRoomId) throw new ForbiddenException('No active class is assigned to this student');
    return profile.classRoomId;
  }

  private async assertClassSubject(user: JwtUser, classRoomId: string, subjectId: string) {
    if (user.role === 'ADMIN') {
      const [classRoom, subject] = await Promise.all([
        this.prisma.classRoom.findFirst({ where: { id: classRoomId, schoolId: user.schoolId }, select: { id: true } }),
        this.prisma.subject.findFirst({ where: { id: subjectId, schoolId: user.schoolId, isActive: true }, select: { id: true } }),
      ]);
      if (!classRoom || !subject) throw new BadRequestException('Select a class and subject from your school');
      return;
    }
    const match = await this.prisma.classSubject.findFirst({ where: { classRoomId, subjectId, isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true } }, select: { id: true } });
    if (!match) throw new BadRequestException('Select a class and subject from your school');
  }

  async options(user: JwtUser, childId?: string) {
    if (user.role === 'STUDENT' || user.role === 'PARENT') {
      const classRoomId = await this.studentClass(user, childId);
      return this.prisma.classSubject.findMany({ where: { classRoomId, isActive: true, subject: { isActive: true } }, select: { classRoom: { select: { id: true, name: true, section: true } }, subject: { select: { id: true, name: true } } }, orderBy: { subject: { name: 'asc' } } });
    }
    if (user.role === 'ADMIN') {
      const [classes, subjects] = await Promise.all([
        this.prisma.classRoom.findMany({ where: { schoolId: user.schoolId }, select: { id: true, name: true, section: true }, orderBy: [{ name: 'asc' }, { section: 'asc' }] }),
        this.prisma.subject.findMany({ where: { schoolId: user.schoolId, isActive: true }, select: { id: true, name: true }, orderBy: { name: 'asc' } }),
      ]);
      return classes.flatMap((classRoom) => subjects.map((subject) => ({ classRoom, subject })));
    }
    return this.prisma.classSubject.findMany({ where: { isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true }, teacherProfile: { userId: user.id, status: 'ACTIVE' } }, select: { classRoom: { select: { id: true, name: true, section: true } }, subject: { select: { id: true, name: true } } }, orderBy: [{ classRoom: { name: 'asc' } }, { subject: { name: 'asc' } }] });
  }

  async children(user: JwtUser) {
    if (user.role !== 'PARENT') throw new ForbiddenException();
    return this.prisma.parentChild.findMany({ where: { parentId: user.id, child: { schoolId: user.schoolId, status: 'ACTIVE' } }, select: { child: { select: { id: true, name: true, studentProfile: { select: { classRoom: { select: { name: true, section: true } } } } } } } });
  }

  private async teacherCanTeach(user: JwtUser, classRoomId: string, subjectId: string) {
    const assigned = await this.prisma.classSubject.findFirst({ where: { classRoomId, subjectId, isActive: true, teacherProfile: { userId: user.id, schoolId: user.schoolId, status: 'ACTIVE' } }, select: { id: true } });
    if (!assigned) throw new ForbiddenException('This class and subject are not assigned to you');
  }

  private questionWhere(user: JwtUser, query: Record<string, string>, classRoomId?: string) {
    const where: any = { schoolId: user.schoolId };
    if (user.role === 'STUDENT' || user.role === 'PARENT') Object.assign(where, { classRoomId, status: 'APPROVED', isPublished: true });
    if (user.role === 'TEACHER') where.OR = [{ createdById: user.id }, { status: 'APPROVED', isPublished: true }];
    if (query.classRoomId) where.classRoomId = query.classRoomId;
    if (query.subjectId) where.subjectId = query.subjectId;
    if (query.chapter) where.chapter = { contains: query.chapter, mode: 'insensitive' };
    if (query.difficulty) where.difficulty = query.difficulty;
    if (query.type) where.type = query.type;
    if (query.status && user.role === 'ADMIN') where.status = query.status;
    if (query.search) where.AND = [{ OR: [{ title: { contains: query.search, mode: 'insensitive' } }, { content: { contains: query.search, mode: 'insensitive' } }, { chapter: { contains: query.search, mode: 'insensitive' } }] }];
    return where;
  }

  async questions(user: JwtUser, query: Record<string, string>) {
    const classRoomId = ['STUDENT', 'PARENT'].includes(user.role) ? await this.studentClass(user, query.childId) : undefined;
    const take = Math.min(100, Math.max(1, Number(query.limit) || 30));
    const skip = Math.max(0, Number(query.offset) || 0);
    const [items, total] = await this.prisma.$transaction([
      this.prisma.learningQuestion.findMany({ where: this.questionWhere(user, query, classRoomId), include: { subject: { select: { id: true, name: true } }, classRoom: { select: { id: true, name: true, section: true } }, createdBy: { select: { id: true, name: true } }, bookmarks: { where: { userId: user.id }, select: { id: true } }, _count: { select: { practiceAnswers: true } } }, orderBy: { createdAt: query.sort === 'oldest' ? 'asc' : 'desc' }, take, skip }),
      this.prisma.learningQuestion.count({ where: this.questionWhere(user, query, classRoomId) }),
    ]);
    const safeItems = items.map((item: any) => (user.role === 'STUDENT' || user.role === 'PARENT') ? (({ correctAnswer, explanation, ...safe }) => safe)(item) : item);
    return { items: safeItems, total, limit: take, offset: skip };
  }

  async createQuestion(user: JwtUser, dto: SaveQuestionDto) {
    await this.assertClassSubject(user, dto.classRoomId, dto.subjectId);
    if (user.role === 'TEACHER') await this.teacherCanTeach(user, dto.classRoomId, dto.subjectId);
    const isAdmin = user.role === 'ADMIN';
    return this.prisma.learningQuestion.create({ data: { ...dto, options: dto.options as any, schoolId: user.schoolId, createdById: user.id, status: isAdmin ? 'APPROVED' : 'PENDING', isPublished: false } });
  }

  async updateQuestion(user: JwtUser, id: string, dto: SaveQuestionDto) {
    const row = await this.prisma.learningQuestion.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Question not found');
    if (user.role !== 'ADMIN' && (row.createdById !== user.id || row.isPublished)) throw new ForbiddenException('You can edit your own unpublished questions');
    await this.assertClassSubject(user, dto.classRoomId, dto.subjectId);
    if (user.role === 'TEACHER') await this.teacherCanTeach(user, dto.classRoomId, dto.subjectId);
    return this.prisma.learningQuestion.update({ where: { id }, data: { ...dto, options: dto.options as any, ...(user.role === 'TEACHER' ? { status: 'PENDING', isPublished: false } : {}) } });
  }

  async deleteQuestion(user: JwtUser, id: string) {
    const row = await this.prisma.learningQuestion.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Question not found');
    if (user.role !== 'ADMIN' && row.createdById !== user.id) throw new ForbiddenException('You can delete only your own questions');
    await this.prisma.learningQuestion.delete({ where: { id } });
    return { success: true };
  }

  async reviewQuestion(user: JwtUser, id: string, dto: ReviewQuestionDto) {
    const row = await this.prisma.learningQuestion.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Question not found');
    return this.prisma.learningQuestion.update({ where: { id }, data: { status: dto.decision, isPublished: dto.decision === 'APPROVED' } });
  }

  async publishQuestion(user: JwtUser, id: string, publish: boolean) {
    const row = await this.prisma.learningQuestion.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Question not found');
    if (publish && row.status !== 'APPROVED') throw new BadRequestException('Approve the question before publishing');
    return this.prisma.learningQuestion.update({ where: { id }, data: { isPublished: publish } });
  }

  async toggleBookmark(user: JwtUser, id: string) {
    const question = await this.prisma.learningQuestion.findFirst({ where: { id, schoolId: user.schoolId, status: 'APPROVED', isPublished: true } });
    if (!question) throw new NotFoundException('Published question not found');
    const existing = await this.prisma.learningQuestionBookmark.findUnique({ where: { questionId_userId: { questionId: id, userId: user.id } } });
    if (existing) { await this.prisma.learningQuestionBookmark.delete({ where: { id: existing.id } }); return { bookmarked: false }; }
    await this.prisma.learningQuestionBookmark.create({ data: { questionId: id, userId: user.id } });
    return { bookmarked: true };
  }

  async resources(user: JwtUser, query: Record<string, string>) {
    const classRoomId = ['STUDENT', 'PARENT'].includes(user.role) ? await this.studentClass(user, query.childId) : undefined;
    const where: any = { schoolId: user.schoolId };
    if (classRoomId) Object.assign(where, { classRoomId, status: 'PUBLISHED', AND: [{ OR: [{ availableFrom: null }, { availableFrom: { lte: new Date() } }] }, { OR: [{ availableUntil: null }, { availableUntil: { gte: new Date() } }] }] });
    if (user.role === 'TEACHER') where.OR = [{ createdById: user.id }, { status: 'PUBLISHED' }];
    if (query.subjectId) where.subjectId = query.subjectId;
    if (query.category) where.category = query.category;
    if (query.search) where.title = { contains: query.search, mode: 'insensitive' };
    const items = await this.prisma.learningResource.findMany({ where, include: { subject: { select: { id: true, name: true } }, classRoom: { select: { id: true, name: true, section: true } }, createdBy: { select: { id: true, name: true } }, _count: { select: { accesses: true } } }, orderBy: { createdAt: 'desc' }, take: Math.min(100, Number(query.limit) || 30), skip: Number(query.offset) || 0 });
    return { items };
  }

  async createResource(user: JwtUser, dto: SaveResourceDto) {
    if (!dto.fileUrl && !dto.externalUrl) throw new BadRequestException('Attach a file or provide an educational URL');
    await this.assertClassSubject(user, dto.classRoomId, dto.subjectId);
    if (user.role === 'TEACHER') await this.teacherCanTeach(user, dto.classRoomId, dto.subjectId);
    return this.prisma.learningResource.create({ data: { ...dto, schoolId: user.schoolId, createdById: user.id, status: user.role === 'ADMIN' ? 'PUBLISHED' : 'PENDING' } });
  }

  async updateResource(user: JwtUser, id: string, dto: SaveResourceDto) {
    const row = await this.prisma.learningResource.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Resource not found');
    if (user.role !== 'ADMIN' && row.createdById !== user.id) throw new ForbiddenException('You can edit only your own resources');
    await this.assertClassSubject(user, dto.classRoomId, dto.subjectId);
    if (user.role === 'TEACHER') await this.teacherCanTeach(user, dto.classRoomId, dto.subjectId);
    return this.prisma.learningResource.update({ where: { id }, data: { ...dto, status: user.role === 'ADMIN' ? row.status : 'PENDING' } });
  }

  async removeResource(user: JwtUser, id: string) {
    const row = await this.prisma.learningResource.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Resource not found');
    if (user.role !== 'ADMIN' && row.createdById !== user.id) throw new ForbiddenException('You can remove only your own resources');
    await this.prisma.learningResource.delete({ where: { id } });
    return { success: true };
  }

  async publishResource(user: JwtUser, id: string, publish: boolean) {
    const row = await this.prisma.learningResource.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Resource not found');
    return this.prisma.learningResource.update({ where: { id }, data: { status: publish ? 'PUBLISHED' : 'UNPUBLISHED' } });
  }

  async access(user: JwtUser, id: string, action: 'VIEW' | 'DOWNLOAD', childId?: string) {
    const resource = await this.prisma.learningResource.findFirst({ where: { id, schoolId: user.schoolId, status: 'PUBLISHED' } });
    if (!resource) throw new NotFoundException('Published resource not found');
    if (['STUDENT','PARENT'].includes(user.role)) {
      const classRoomId = await this.studentClass(user, childId);
      if (classRoomId !== resource.classRoomId || (resource.availableFrom && resource.availableFrom > new Date()) || (resource.availableUntil && resource.availableUntil < new Date())) throw new ForbiddenException('This resource is not available to this student');
    }
    if (action === 'DOWNLOAD' && !resource.allowDownload) throw new ForbiddenException('This resource is view only');
    await this.prisma.learningResourceAccess.create({ data: { resourceId: id, userId: user.id, action } });
    return { url: resource.fileUrl ?? resource.externalUrl, allowDownload: resource.allowDownload };
  }

  async practice(user: JwtUser, dto: PracticeDto) {
    const ids = Object.keys(dto.answers);
    if (!ids.length || ids.length > 100) throw new BadRequestException('Submit between 1 and 100 answers');
    const classRoomId = user.role === 'STUDENT' ? await this.studentClass(user) : undefined;
    const questions = await this.prisma.learningQuestion.findMany({ where: { id: { in: ids }, schoolId: user.schoolId, status: 'APPROVED', isPublished: true, ...(classRoomId ? { classRoomId } : {}) }, select: { id: true, correctAnswer: true, explanation: true } });
    if (questions.length !== ids.length) throw new BadRequestException('One or more questions are unavailable');
    const graded = questions.map((q) => ({ questionId: q.id, answer: String(dto.answers[q.id] ?? ''), isCorrect: String(dto.answers[q.id] ?? '').trim().toLowerCase() === String(q.correctAnswer ?? '').trim().toLowerCase(), explanation: q.explanation }));
    const score = graded.filter((a) => a.isCorrect).length;
    const session = await this.prisma.learningPracticeSession.create({ data: { userId: user.id, questionIds: ids, answers: dto.answers, score, total: ids.length } });
    for (const answer of graded) await this.prisma.learningPracticeAnswer.create({ data: { ...answer, userId: user.id, sessionId: session.id } });
    return { sessionId: session.id, score, total: ids.length, accuracy: Math.round(score * 100 / ids.length), answers: graded };
  }

  async summary(user: JwtUser, childId?: string) {
    const base = { schoolId: user.schoolId };
    const studentUserId = ['STUDENT', 'PARENT'].includes(user.role) ? (user.role === 'PARENT' ? childId : user.id) : undefined;
    const studentClassRoomId = studentUserId ? await this.studentClass(user, childId) : undefined;
    const questionScope: any = user.role === 'ADMIN' ? base : user.role === 'TEACHER' ? { ...base, createdById: user.id } : { ...base, classRoomId: studentClassRoomId, status: 'APPROVED', isPublished: true };
    const resourceScope: any = user.role === 'ADMIN' ? base : user.role === 'TEACHER' ? { ...base, createdById: user.id } : { ...base, classRoomId: studentClassRoomId, status: 'PUBLISHED' };
    const [questions, resources, pending, published, drafts, sessions] = await Promise.all([
      this.prisma.learningQuestion.count({ where: questionScope }), this.prisma.learningResource.count({ where: resourceScope }),
      this.prisma.learningQuestion.count({ where: { ...questionScope, status: 'PENDING' } }), this.prisma.learningQuestion.count({ where: { ...questionScope, status: 'APPROVED', isPublished: true } }),
      this.prisma.learningQuestion.count({ where: { ...questionScope, createdById: user.id, status: 'PENDING' } }),
      this.prisma.learningPracticeSession.findMany({ where: { userId: studentUserId ?? user.id }, select: { score: true, total: true } }),
    ]);
    return { questions, resources, pending, published, drafts, practiceCount: sessions.length, accuracy: sessions.length ? Math.round(sessions.reduce((n, s) => n + (s.total ? s.score / s.total : 0), 0) * 100 / sessions.length) : 0 };
  }
}
