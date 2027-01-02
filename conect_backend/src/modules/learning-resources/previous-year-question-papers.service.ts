import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { feedR2Storage } from '../feeds/r2-storage.service';

const ADMIN = 'ADMIN';
const PAPER_INCLUDE = {
  classRoom: { select: { id: true, name: true, section: true, academicYear: true } },
  subject: { select: { id: true, name: true } },
  createdBy: { select: { id: true, name: true, role: true } },
};
const safePaper = (paper: any) => {
  const metadata = { ...paper };
  delete metadata.fileKey;
  return metadata;
};

@Injectable()
export class PreviousYearQuestionPapersService {
  constructor(private readonly prisma: PrismaService) {}

  private async childProfile(user: JwtUser, childId?: string) {
    const targetUserId = user.role === 'PARENT' ? childId : user.id;
    if (!targetUserId) throw new BadRequestException('Choose a linked child.');
    if (user.role === 'PARENT') {
      const linked = await this.prisma.parentChild.findFirst({
        where: { parentId: user.id, childId: targetUserId, child: { schoolId: user.schoolId, status: 'ACTIVE' } },
        select: { childId: true },
      });
      if (!linked) throw new ForbiddenException('This student is not linked to your parent account.');
    }
    const profile = await this.prisma.studentProfile.findFirst({
      where: { userId: targetUserId, schoolId: user.schoolId, status: 'ACTIVE' },
      select: { id: true, classRoomId: true, user: { select: { id: true, name: true } }, classRoom: { select: { id: true, name: true, section: true, academicYear: true } } },
    });
    if (!profile?.classRoomId) throw new ForbiddenException('No active class is assigned to this student.');
    return profile;
  }

  private async teacherPairs(user: JwtUser) {
    const profile = await this.prisma.teacherProfile.findFirst({
      where: { userId: user.id, schoolId: user.schoolId, status: 'ACTIVE' },
      select: { id: true },
    });
    if (!profile) throw new ForbiddenException('An active teacher profile is required.');
    return this.prisma.classSubject.findMany({
      where: { teacherProfileId: profile.id, isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true } },
      select: { classRoomId: true, subjectId: true, classRoom: { select: { id: true, name: true, section: true, academicYear: true } }, subject: { select: { id: true, name: true } } },
      orderBy: [{ classRoom: { name: 'asc' } }, { subject: { name: 'asc' } }],
    });
  }

  async options(user: JwtUser, childId?: string) {
    let pairs: any[] = [];
    let children: any[] = [];
    if (user.role === ADMIN) {
      pairs = await this.prisma.classSubject.findMany({
        where: { isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true } },
        select: { classRoomId: true, subjectId: true, classRoom: { select: { id: true, name: true, section: true, academicYear: true } }, subject: { select: { id: true, name: true } } },
        orderBy: [{ classRoom: { name: 'asc' } }, { subject: { name: 'asc' } }],
      });
    } else if (user.role === 'TEACHER') {
      pairs = await this.teacherPairs(user);
    } else if (user.role === 'STUDENT') {
      const profile = await this.childProfile(user);
      pairs = await this.prisma.classSubject.findMany({
        where: { classRoomId: profile.classRoomId!, isActive: true, subject: { schoolId: user.schoolId, isActive: true } },
        select: { classRoomId: true, subjectId: true, classRoom: { select: { id: true, name: true, section: true, academicYear: true } }, subject: { select: { id: true, name: true } } },
        orderBy: { subject: { name: 'asc' } },
      });
    } else {
      children = await this.prisma.parentChild.findMany({
        where: { parentId: user.id, child: { schoolId: user.schoolId, status: 'ACTIVE', studentProfile: { is: { status: 'ACTIVE', classRoomId: { not: null } } } } },
        select: { child: { select: { id: true, name: true, studentProfile: { select: { id: true, classRoomId: true, classRoom: { select: { id: true, name: true, section: true, academicYear: true } } } } } } },
      });
      if (!children.length) return { classSubjects: [], children: [] };
      const profile = await this.childProfile(user, childId ?? children[0]?.child?.id);
      pairs = await this.prisma.classSubject.findMany({
        where: { classRoomId: profile.classRoomId!, isActive: true, subject: { schoolId: user.schoolId, isActive: true } },
        select: { classRoomId: true, subjectId: true, classRoom: { select: { id: true, name: true, section: true, academicYear: true } }, subject: { select: { id: true, name: true } } },
        orderBy: { subject: { name: 'asc' } },
      });
    }
    return {
      classSubjects: pairs,
      children: children.map((row) => ({ ...row.child, studentProfile: row.child.studentProfile })),
    };
  }

  private async scopeWhere(user: JwtUser, childId?: string): Promise<any> {
    const where: any = { schoolId: user.schoolId };
    if (user.role === ADMIN) return where;
    if (user.role === 'TEACHER') {
      const pairs = await this.teacherPairs(user);
      const assigned = pairs.map((pair) => ({ classRoomId: pair.classRoomId, subjectId: pair.subjectId }));
      where.OR = [
        { createdById: user.id },
        ...(assigned.length ? [{ isPublished: true, OR: assigned }] : []),
      ];
      return where;
    }
    if (user.role === 'PARENT' && !childId) {
      const children = await this.prisma.parentChild.count({ where: { parentId: user.id, child: { schoolId: user.schoolId, status: 'ACTIVE' } } });
      if (!children) return { schoolId: user.schoolId, id: { in: [] } };
      const first = await this.prisma.parentChild.findFirst({ where: { parentId: user.id, child: { schoolId: user.schoolId, status: 'ACTIVE' } }, select: { childId: true } });
      childId = first?.childId;
    }
    const profile = await this.childProfile(user, childId);
    where.classRoomId = profile.classRoomId;
    where.isPublished = true;
    return where;
  }

  async dashboard(user: JwtUser, childId?: string) {
    const where = await this.scopeWhere(user, childId);
    const [papers, recentUploads] = await Promise.all([
      this.prisma.previousYearQuestionPaper.findMany({ where, select: { subjectId: true, classRoomId: true, academicYear: true, createdById: true, createdBy: { select: { role: true } } } }),
      this.prisma.previousYearQuestionPaper.findMany({ where, include: PAPER_INCLUDE, orderBy: { createdAt: 'desc' }, take: 8 }),
    ]);
    return {
      totalPapers: papers.length,
      totalSubjects: new Set(papers.map((paper) => paper.subjectId)).size,
      totalClasses: new Set(papers.map((paper) => paper.classRoomId)).size,
      totalAcademicYears: new Set(papers.map((paper) => paper.academicYear)).size,
      totalTeacherUploads: papers.filter((paper) => paper.createdBy.role === 'TEACHER').length,
      recentUploads: recentUploads.map(safePaper),
    };
  }

  async list(user: JwtUser, query: Record<string, string | undefined>) {
    const where: any = await this.scopeWhere(user, query.childId);
    if (query.classRoomId) where.classRoomId = query.classRoomId;
    if (query.subjectId) where.subjectId = query.subjectId;
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.examYear) {
      const examYear = Number(query.examYear);
      if (!Number.isInteger(examYear)) throw new BadRequestException('Choose a valid examination year.');
      where.examYear = examYear;
    }
    if (query.examType) where.examType = query.examType;
    if (query.status && ['ADMIN', 'TEACHER'].includes(user.role)) {
      if (query.status === 'PUBLISHED') where.isPublished = true;
      if (query.status === 'DRAFT') where.isPublished = false;
    }
    if (query.search?.trim()) {
      const search = query.search.trim();
      where.AND = [...(where.AND ?? []), { OR: [
        { title: { contains: search, mode: 'insensitive' } },
        { description: { contains: search, mode: 'insensitive' } },
        { fileName: { contains: search, mode: 'insensitive' } },
        { term: { contains: search, mode: 'insensitive' } },
      ] }];
    }
    const rows = await this.prisma.previousYearQuestionPaper.findMany({ where, include: PAPER_INCLUDE, orderBy: [{ examYear: 'desc' }, { createdAt: 'desc' }], take: 500 });
    return rows.map(safePaper);
  }

  private async assertFolder(user: JwtUser, classRoomId: string, subjectId: string) {
    const pair = await this.prisma.classSubject.findFirst({
      where: { classRoomId, subjectId, isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true },
        ...(user.role === 'TEACHER' ? { teacherProfile: { userId: user.id, schoolId: user.schoolId, status: 'ACTIVE' } } : {}) },
      select: { classRoom: { select: { academicYear: true } } },
    });
    if (!pair) throw new ForbiddenException('This class and subject folder is not available to your account.');
    return pair.classRoom.academicYear;
  }

  async upload(user: JwtUser, body: any, files: Express.Multer.File[]) {
    if (!files?.length) throw new BadRequestException('Choose one or more question paper files.');
    if (files.length > 10 || files.reduce((total, file) => total + file.size, 0) > 120 * 1024 * 1024) throw new BadRequestException('Upload up to 10 files with a combined size of 120 MB or less.');
    const classRoomId = String(body.classRoomId ?? '');
    const subjectId = String(body.subjectId ?? '');
    const academicYear = String(body.academicYear ?? '').trim() || await this.assertFolder(user, classRoomId, subjectId);
    await this.assertFolder(user, classRoomId, subjectId);
    const examYear = Number(body.examYear);
    const maximumMarks = body.maximumMarks === '' || body.maximumMarks == null ? null : Number(body.maximumMarks);
    const examType = String(body.examType ?? '').trim();
    if (!classRoomId || !subjectId || !Number.isInteger(examYear) || examYear < 1950 || examYear > new Date().getFullYear() + 1) throw new BadRequestException('Select a valid class, subject and examination year.');
    if (!examType || examType.length > 80) throw new BadRequestException('Choose an examination type.');
    if (maximumMarks != null && (!Number.isFinite(maximumMarks) || maximumMarks <= 0 || maximumMarks > 10000)) throw new BadRequestException('Maximum marks must be a positive number.');
    const rows: any[] = [];
    const requestedTitle = String(body.title ?? '').trim();
    for (const file of files) {
      const fileKey = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype || 'application/octet-stream', folder: 'previous-year-question-papers' });
      const fallbackTitle = file.originalname.replace(/\.[^.]+$/, '').trim();
      const title = requestedTitle && files.length > 1 ? `${requestedTitle} — ${fallbackTitle}` : requestedTitle || fallbackTitle;
      rows.push(await this.prisma.previousYearQuestionPaper.create({
        data: { schoolId: user.schoolId, classRoomId, subjectId, createdById: user.id, academicYear, examYear, term: String(body.term ?? '').trim() || null, examType, title, description: String(body.description ?? '').trim() || null, maximumMarks, fileKey, fileName: file.originalname, mimeType: file.mimetype || 'application/octet-stream', fileSize: file.size, isPublished: body.publish === 'true' || body.publish === true },
        include: PAPER_INCLUDE,
      }));
    }
    return { items: rows.map(safePaper), count: rows.length };
  }

  private async editable(user: JwtUser, id: string) {
    const row = await this.prisma.previousYearQuestionPaper.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Question paper not found.');
    if (user.role !== ADMIN) {
      if (user.role !== 'TEACHER' || row.createdById !== user.id) throw new ForbiddenException('You can manage only papers you uploaded.');
      await this.assertFolder(user, row.classRoomId, row.subjectId);
    }
    return row;
  }

  async update(user: JwtUser, id: string, body: any) {
    const row = await this.editable(user, id);
    const classRoomId = String(body.classRoomId ?? row.classRoomId);
    const subjectId = String(body.subjectId ?? row.subjectId);
    const academicYear = String(body.academicYear ?? row.academicYear).trim();
    if (classRoomId !== row.classRoomId || subjectId !== row.subjectId) await this.assertFolder(user, classRoomId, subjectId);
    const examYear = body.examYear == null ? row.examYear : Number(body.examYear);
    if (!Number.isInteger(examYear) || examYear < 1950 || examYear > new Date().getFullYear() + 1) throw new BadRequestException('Enter a valid examination year.');
    const title = String(body.title ?? row.title).trim();
    const examType = String(body.examType ?? row.examType).trim();
    if (!title || !examType) throw new BadRequestException('Enter a paper title and examination type.');
    const maximumMarks = body.maximumMarks === undefined
      ? row.maximumMarks
      : body.maximumMarks === null || body.maximumMarks === ''
          ? null
          : Number(body.maximumMarks);
    if (maximumMarks != null && (!Number.isFinite(maximumMarks) || maximumMarks <= 0 || maximumMarks > 10000)) throw new BadRequestException('Maximum marks must be a positive number.');
    return this.prisma.previousYearQuestionPaper.update({ where: { id }, data: { classRoomId, subjectId, academicYear, examYear, term: body.term == null ? row.term : String(body.term).trim() || null, examType, title, description: body.description == null ? row.description : String(body.description).trim() || null, maximumMarks } });
  }

  async replace(user: JwtUser, id: string, file: Express.Multer.File) {
    if (!file?.buffer) throw new BadRequestException('Choose a replacement file.');
    const row = await this.editable(user, id);
    const fileKey = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype || 'application/octet-stream', folder: 'previous-year-question-papers' });
    await this.prisma.previousYearQuestionPaper.update({ where: { id }, data: { fileKey, fileName: file.originalname, mimeType: file.mimetype || 'application/octet-stream', fileSize: file.size } });
    await feedR2Storage.deleteObject(row.fileKey);
    return { success: true };
  }

  async publish(user: JwtUser, id: string, isPublished: boolean) {
    await this.editable(user, id);
    return this.prisma.previousYearQuestionPaper.update({ where: { id }, data: { isPublished } });
  }

  async remove(user: JwtUser, id: string) {
    const row = await this.editable(user, id);
    await this.prisma.previousYearQuestionPaper.delete({ where: { id } });
    await feedR2Storage.deleteObject(row.fileKey);
    return { success: true };
  }

  async fileUrl(user: JwtUser, id: string, childId?: string) {
    const where: any = await this.scopeWhere(user, childId);
    where.id = id;
    const row = await this.prisma.previousYearQuestionPaper.findFirst({ where, select: { fileKey: true, fileName: true, mimeType: true } });
    if (!row) throw new NotFoundException('Published question paper not found.');
    return { url: await feedR2Storage.signedReadUrl(row.fileKey, 600), fileName: row.fileName, mimeType: row.mimeType };
  }
}
