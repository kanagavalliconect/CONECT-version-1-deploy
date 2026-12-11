import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class ExamsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  async list(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const items = await this.prisma.exam.findMany({
      where: { schoolId },
      orderBy: { startDate: 'desc' },
      include: { classRoom: { select: { name: true, section: true } } },
    });
    return items.map((e) => ({
      id: e.id,
      name: e.name,
      category: e.category,
      classRoomId: e.classRoomId,
      classLabel: `${e.classRoom.name}-${e.classRoom.section}`,
      startDate: e.startDate.toISOString(),
      endDate: e.endDate.toISOString(),
      maxMarks: e.maxMarks,
      passMarks: e.passMarks,
      published: e.published,
    }));
  }

  async create(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const created = await this.prisma.exam.create({
      data: {
        schoolId,
        name: body.name,
        category: body.category ?? 'MID_TERM',
        classRoomId: body.classRoomId,
        startDate: new Date(body.startDate),
        endDate: new Date(body.endDate),
        maxMarks: body.maxMarks ?? 100,
        passMarks: body.passMarks ?? 33,
      },
    });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.created',
        targetType: 'Exam',
        targetId: created.id,
        metadata: { name: created.name },
      },
    });
    return { id: created.id };
  }

  async update(user: JwtUser, id: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({ where: { id, schoolId } });
    if (!exam) throw new NotFoundException('Exam not found');
    return this.prisma.exam.update({
      where: { id },
      data: {
        ...(body.name && { name: body.name }),
        ...(body.category && { category: body.category }),
        ...(body.startDate && { startDate: new Date(body.startDate) }),
        ...(body.endDate && { endDate: new Date(body.endDate) }),
        ...(body.maxMarks !== undefined && { maxMarks: body.maxMarks }),
        ...(body.passMarks !== undefined && { passMarks: body.passMarks }),
      },
    });
  }

  async detail(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({
      where: { id, schoolId },
      include: { classRoom: true },
    });
    if (!exam) throw new NotFoundException('Exam not found');

    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId, classRoomId: exam.classRoomId, status: 'ACTIVE' },
      include: { user: true },
      orderBy: { rollNo: 'asc' },
    });

    const marks = await this.prisma.examMark.findMany({
      where: { examId: id },
    });

    // group marks by studentProfileId → subject
    const byStudent = new Map<string, Record<string, number>>();
    for (const m of marks) {
      const rec = byStudent.get(m.studentId) ?? {};
      rec[m.subject] = m.marksObtained;
      byStudent.set(m.studentId, rec);
    }

    // collect unique subjects from existing marks
    const subjects = Array.from(new Set(marks.map((m) => m.subject))).sort();

    return {
      id: exam.id,
      name: exam.name,
      category: exam.category,
      classRoomId: exam.classRoomId,
      classLabel: `${exam.classRoom.name}-${exam.classRoom.section}`,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      maxMarks: exam.maxMarks,
      passMarks: exam.passMarks,
      published: exam.published,
      subjects,
      students: students.map((s) => ({
        studentProfileId: s.id,
        name: s.user.name,
        rollNo: s.rollNo,
        admissionNo: s.admissionNo,
        marks: byStudent.get(s.id) ?? {},
      })),
    };
  }

  async enterMarks(user: JwtUser, examId: string, body: { marks: any[] }) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({ where: { id: examId, schoolId } });
    if (!exam) throw new NotFoundException('Exam not found');

    let count = 0;
    await this.prisma.$transaction(async (tx) => {
      for (const m of body.marks) {
        await tx.examMark.upsert({
          where: {
            examId_studentId_subject: {
              examId,
              studentId: m.studentProfileId,
              subject: m.subject,
            },
          },
          create: {
            examId,
            studentId: m.studentProfileId,
            subject: m.subject,
            marksObtained: Number(m.marksObtained),
            maxMarks: m.maxMarks ?? exam.maxMarks,
            grade: m.grade ?? null,
            remarks: m.remarks ?? null,
          },
          update: {
            marksObtained: Number(m.marksObtained),
            maxMarks: m.maxMarks ?? exam.maxMarks,
            grade: m.grade ?? null,
            remarks: m.remarks ?? null,
          },
        });
        count++;
      }
      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.marks_entered',
          targetType: 'Exam',
          targetId: examId,
          metadata: { count },
        },
      });
    });
    return { success: true, count };
  }

  async publish(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({ where: { id, schoolId } });
    if (!exam) throw new NotFoundException('Exam not found');
    await this.prisma.exam.update({ where: { id }, data: { published: true } });
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.published',
        targetType: 'Exam',
        targetId: id,
      },
    });
    return { success: true };
  }

  async unpublish(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({ where: { id, schoolId } });
    if (!exam) throw new NotFoundException('Exam not found');
    await this.prisma.exam.update({ where: { id }, data: { published: false } });
    return { success: true };
  }

  async analytics(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({
      where: { id, schoolId },
      include: { classRoom: true },
    });
    if (!exam) throw new NotFoundException('Exam not found');

    const marks = await this.prisma.examMark.findMany({ where: { examId: id } });
    if (marks.length === 0) {
      return {
        exam: {
          id: exam.id,
          name: exam.name,
          classLabel: `${exam.classRoom.name}-${exam.classRoom.section}`,
        },
        totalStudents: 0,
        averagePercent: 0,
        passPercent: 0,
        gradeDistribution: {},
        subjectAverages: [],
      };
    }

    const totalMarks = marks.reduce((s, m) => s + m.marksObtained, 0);
    const totalMax = marks.reduce((s, m) => s + m.maxMarks, 0);
    const averagePercent =
      totalMax > 0 ? Math.round((totalMarks / totalMax) * 100) : 0;

    // per-student pass/fail
    const byStudent = new Map<string, { total: number; max: number }>();
    for (const m of marks) {
      const cur = byStudent.get(m.studentId) ?? { total: 0, max: 0 };
      cur.total += m.marksObtained;
      cur.max += m.maxMarks;
      byStudent.set(m.studentId, cur);
    }
    let passed = 0;
    const gradeDist: Record<string, number> = { A: 0, B: 0, C: 0, D: 0, F: 0 };
    for (const [, v] of byStudent) {
      const pct = v.max > 0 ? (v.total / v.max) * 100 : 0;
      if (pct >= exam.passMarks) passed++;
      if (pct >= 90) gradeDist.A++;
      else if (pct >= 75) gradeDist.B++;
      else if (pct >= 60) gradeDist.C++;
      else if (pct >= exam.passMarks) gradeDist.D++;
      else gradeDist.F++;
    }
    const passPercent =
      byStudent.size > 0 ? Math.round((passed / byStudent.size) * 100) : 0;

    // subject averages
    const bySubject = new Map<string, { total: number; max: number; count: number }>();
    for (const m of marks) {
      const cur = bySubject.get(m.subject) ?? { total: 0, max: 0, count: 0 };
      cur.total += m.marksObtained;
      cur.max += m.maxMarks;
      cur.count++;
      bySubject.set(m.subject, cur);
    }
    const subjectAverages = Array.from(bySubject.entries())
      .map(([subject, v]) => ({
        subject,
        averagePercent: v.max > 0 ? Math.round((v.total / v.max) * 100) : 0,
      }))
      .sort((a, b) => b.averagePercent - a.averagePercent);

    return {
      exam: {
        id: exam.id,
        name: exam.name,
        classLabel: `${exam.classRoom.name}-${exam.classRoom.section}`,
      },
      totalStudents: byStudent.size,
      averagePercent,
      passPercent,
      gradeDistribution: gradeDist,
      subjectAverages,
    };
  }

  async reportCard(user: JwtUser, examId: string, studentProfileId: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.prisma.exam.findFirst({
      where: { id: examId, schoolId },
      include: { classRoom: true },
    });
    if (!exam) throw new NotFoundException('Exam not found');

    const student = await this.prisma.studentProfile.findFirst({
      where: { id: studentProfileId, schoolId },
      include: { user: true, classRoom: true },
    });
    if (!student) throw new NotFoundException('Student not found');

    const marks = await this.prisma.examMark.findMany({
      where: { examId, studentId: studentProfileId },
      orderBy: { subject: 'asc' },
    });

    const totalObtained = marks.reduce((s, m) => s + m.marksObtained, 0);
    const totalMax = marks.reduce((s, m) => s + m.maxMarks, 0);
    const percent =
      totalMax > 0 ? Math.round((totalObtained / totalMax) * 100) : 0;

    const grade =
      percent >= 90 ? 'A+' :
      percent >= 80 ? 'A' :
      percent >= 70 ? 'B+' :
      percent >= 60 ? 'B' :
      percent >= exam.passMarks ? 'C' : 'F';

    return {
      exam: {
        id: exam.id,
        name: exam.name,
        category: exam.category,
        classLabel: `${exam.classRoom.name}-${exam.classRoom.section}`,
        startDate: exam.startDate.toISOString(),
        endDate: exam.endDate.toISOString(),
        passMarks: exam.passMarks,
      },
      student: {
        id: student.id,
        name: student.user.name,
        rollNo: student.rollNo,
        admissionNo: student.admissionNo,
        classLabel: student.classRoom
            ? `${student.classRoom.name}-${student.classRoom.section}`
            : '',
      },
      subjects: marks.map((m) => ({
        subject: m.subject,
        marksObtained: m.marksObtained,
        maxMarks: m.maxMarks,
        grade: m.grade,
        percent: m.maxMarks > 0 ? Math.round((m.marksObtained / m.maxMarks) * 100) : 0,
      })),
      totalObtained,
      totalMax,
      percent,
      grade,
      result: percent >= exam.passMarks ? 'PASS' : 'FAIL',
    };
  }
}