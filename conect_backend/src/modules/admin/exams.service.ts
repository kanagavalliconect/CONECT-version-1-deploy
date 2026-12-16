import {
  Injectable,
  NotFoundException,
  BadRequestException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class ExamsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  // --------------------------------------------------
  // HELPERS
  // --------------------------------------------------

  private async getExam(user: JwtUser, examId: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const exam = await this.prisma.exam.findFirst({
      where: { id: examId, schoolId },
    });

    if (!exam) {
      throw new NotFoundException('Exam not found');
    }

    return exam;
  }

  private async getExamClass(
    user: JwtUser,
    examId: string,
    classRoomId: string,
  ) {
    const exam = await this.getExam(user, examId);

    const examClass = await this.prisma.examClass.findFirst({
      where: {
        examId,
        classRoomId,
        classRoom: {
          schoolId: exam.schoolId,
        },
      },
      include: {
        classRoom: true,
      },
    });

    if (!examClass) {
      throw new NotFoundException(
        'This class is not associated with the exam',
      );
    }

    return { exam, examClass };
  }

  private calculateStudentResult(
    studentMarks: Record<string, number>,
    subjects: Array<{
      subjectName: string;
      maxMarks: number;
      passMarks: number;
    }>,
  ) {
    if (!subjects.length) {
      return 'PENDING';
    }

    for (const subject of subjects) {
      const mark = studentMarks[subject.subjectName];

      if (mark === undefined || mark === null) {
        return 'PENDING';
      }
    }

    const failed = subjects.some(
      (subject) =>
        studentMarks[subject.subjectName] < subject.passMarks,
    );

    return failed ? 'FAIL' : 'PASS';
  }

  private async getClassStatistics(
    examId: string,
    classRoomId: string,
    subjects: Array<{
      subjectName: string;
      maxMarks: number;
      passMarks: number;
    }>,
  ) {
    const students = await this.prisma.studentProfile.findMany({
      where: {
        classRoomId,
        status: 'ACTIVE',
      },
      select: { id: true },
    });

    const subjectNames = subjects.map(
      (subject) => subject.subjectName,
    );

    const marks = subjects.length
      ? await this.prisma.examMark.findMany({
          where: {
            examId,
            student: {
              classRoomId,
              status: 'ACTIVE',
            },
            subject: {
              in: subjectNames,
            },
          },
        })
      : [];

    let passed = 0;
    let failed = 0;
    let pending = 0;

    for (const student of students) {
      const studentMarks: Record<string, number> = {};

      for (const mark of marks) {
        if (mark.studentId === student.id) {
          studentMarks[mark.subject] = mark.marksObtained;
        }
      }

      const isAbsent = marks.some(
        (mark) => mark.studentId === student.id && mark.remarks?.trim().toUpperCase() === 'ABSENT',
      );
      const result = isAbsent
        ? 'ABSENT'
        : this.calculateStudentResult(studentMarks, subjects);

      if (result === 'PASS') passed++;
      else if (result === 'FAIL') failed++;
      else pending++;
    }

    const totalStudents = students.length;

    return {
      totalStudents,
      passedStudents: passed,
      failedStudents: failed,
      pendingStudents: pending,
      passPercentage:
        totalStudents > 0
          ? Math.round((passed / totalStudents) * 100)
          : 0,
    };
  }

  private async getClassMarkCompletion(
    examId: string,
    classRoomId: string,
    subjects: Array<{ subjectName: string }>,
    totalStudents: number,
  ) {
    const expectedMarks = totalStudents * subjects.length;

    if (!subjects.length || totalStudents === 0) {
      return {
        marksCompleted: 0,
        expectedMarks,
        allMarksCompleted: false,
      };
    }

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        student: {
          classRoomId,
          status: 'ACTIVE',
        },
        subject: {
          in: subjects.map((subject) => subject.subjectName),
        },
      },
      select: {
        studentId: true,
        subject: true,
      },
    });

    const uniqueMarks = new Set(
      marks.map((mark) => `${mark.studentId}|${mark.subject}`),
    );

    const marksCompleted = uniqueMarks.size;

    return {
      marksCompleted,
      expectedMarks,
      allMarksCompleted:
        expectedMarks > 0 && marksCompleted === expectedMarks,
    };
  }

  // --------------------------------------------------
  // LIST EXAMS
  // --------------------------------------------------

  async list(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const exams = await this.prisma.exam.findMany({
      where: { schoolId },
      orderBy: { startDate: 'desc' },
      include: {
        classRoom: true,
        examClasses: {
          include: {
            classRoom: true,
          },
        },
        examSubjects: true,
      },
    });

    return exams.map((exam) => {
      const classes = exam.examClasses;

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

        published: classes.length
          ? classes.every((item) => item.published)
          : exam.published,

        workflowStatus:
          classes.length > 0 &&
          classes.every((item) => item.published)
            ? 'PUBLISHED'
            : exam.workflowStatus,

        totalClasses: classes.length || 1,

        classes: classes.map((item) => {
          const classSubjects = exam.examSubjects.filter(
            (subject) =>
              subject.classRoomId === item.classRoomId,
          );

          return {
            classRoomId: item.classRoomId,
            classLabel: `${item.classRoom.name}-${item.classRoom.section}`,
            published: item.published,
            publishedAt: item.publishedAt,
            totalSubjects: classSubjects.length,
            verifiedSubjects: classSubjects.filter(
              (subject) => subject.status === 'VERIFIED',
            ).length,
          };
        }),

        totalSubjects: exam.examSubjects.length,

        verifiedSubjects: exam.examSubjects.filter(
          (subject) => subject.status === 'VERIFIED',
        ).length,
      };
    });
  }

  // --------------------------------------------------
  // CREATE EXAM - MULTIPLE CLASSES
  // --------------------------------------------------

  async create(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    if (
      !body.name?.trim() ||
      (!body.classRoomId &&
        (!Array.isArray(body.classRoomIds) ||
          body.classRoomIds.length === 0)) ||
      !body.startDate ||
      !body.endDate
    ) {
      throw new BadRequestException(
        'Required exam details are missing',
      );
    }

    const startDate = new Date(body.startDate);
    const endDate = new Date(body.endDate);

    if (
      Number.isNaN(startDate.getTime()) ||
      Number.isNaN(endDate.getTime()) ||
      endDate < startDate
    ) {
      throw new BadRequestException('Invalid exam dates');
    }

    const examMaxMarks = body.maxMarks ?? 100;
    const examPassMarks = body.passMarks ?? 33;

    if (
      !Number.isInteger(examMaxMarks) ||
      examMaxMarks <= 0 ||
      !Number.isInteger(examPassMarks) ||
      examPassMarks < 0 ||
      examPassMarks > examMaxMarks
    ) {
      throw new BadRequestException(
        'Invalid exam marks configuration',
      );
    }

    const requestedClassIds: string[] = Array.from(
      new Set(
        body.classRoomIds?.length
          ? body.classRoomIds
          : [body.classRoomId],
      ),
    );

    if (
      requestedClassIds.some(
        (id) => typeof id !== 'string' || !id.trim(),
      )
    ) {
      throw new BadRequestException('Invalid class selection');
    }

    const classrooms = await this.prisma.classRoom.findMany({
      where: {
        id: { in: requestedClassIds },
        schoolId,
      },
    });

    if (classrooms.length !== requestedClassIds.length) {
      throw new BadRequestException(
        'One or more selected classes are invalid',
      );
    }

    const subjectConfigurations: Array<{
      classRoomId: string;
      subjectName: string;
      maxMarks: number;
      passMarks: number;
      teacherId: string | null;
      examDate: Date;
      startTime: string | null;
      endTime: string | null;
    }> = [];

    if (body.subjects !== undefined) {
      if (
        !Array.isArray(body.subjects) ||
        body.subjects.length === 0
      ) {
        throw new BadRequestException(
          'Select at least one subject',
        );
      }

      const subjectIds = body.subjects.map(
        (item: any) => item.subjectId,
      );

      if (
        subjectIds.some(
          (id: any) => typeof id !== 'string' || !id.trim(),
        ) ||
        new Set(subjectIds).size !== subjectIds.length
      ) {
        throw new BadRequestException(
          'Subject selections must be valid and unique',
        );
      }

      for (const classroom of classrooms) {
        const mappings = await this.prisma.classSubject.findMany({
          where: {
            classRoomId: classroom.id,
            subjectId: { in: subjectIds },
            isActive: true,
            subject: {
              schoolId,
              isActive: true,
            },
          },
          include: {
            subject: true,
            teacherProfile: {
              include: {
                user: true,
              },
            },
          },
        });

        if (mappings.length !== subjectIds.length) {
          throw new BadRequestException(
            `One or more selected subjects are not assigned to ${classroom.name}-${classroom.section}`,
          );
        }

        for (const item of body.subjects) {
          const mapping = mappings.find(
            (entry) => entry.subjectId === item.subjectId,
          );

          if (!mapping) {
            throw new BadRequestException(
              'Invalid class subject assignment',
            );
          }

          const maxMarks = item.maxMarks ?? examMaxMarks;
          const passMarks = item.passMarks ?? examPassMarks;
          const subjectExamDate = item.examDate
            ? new Date(item.examDate)
            : startDate;
          const startTime = item.startTime ?? null;
          const endTime = item.endTime ?? null;

          if (
            Number.isNaN(subjectExamDate.getTime()) ||
            subjectExamDate < new Date(startDate.toISOString().slice(0, 10)) ||
            subjectExamDate > new Date(endDate.toISOString().slice(0, 10))
          ) {
            throw new BadRequestException(
              `Invalid exam date for ${mapping.subject.name}`,
            );
          }

          const validTime = (value: unknown) =>
            typeof value === 'string' &&
            /^([01]\d|2[0-3]):[0-5]\d$/.test(value);
          if (
            (startTime !== null || endTime !== null) &&
            (!validTime(startTime) ||
              !validTime(endTime) ||
              startTime >= endTime)
          ) {
            throw new BadRequestException(
              `Invalid exam time for ${mapping.subject.name}`,
            );
          }

          if (
            !Number.isInteger(maxMarks) ||
            maxMarks <= 0 ||
            !Number.isInteger(passMarks) ||
            passMarks < 0 ||
            passMarks > maxMarks
          ) {
            throw new BadRequestException(
              `Invalid marks configuration for ${mapping.subject.name}`,
            );
          }

          const teacherProfile = mapping.teacherProfile;

          if (
            teacherProfile &&
            (teacherProfile.status !== 'ACTIVE' ||
              teacherProfile.user.status !== 'ACTIVE' ||
              teacherProfile.user.role !== 'TEACHER' ||
              teacherProfile.user.schoolId !== schoolId)
          ) {
            throw new BadRequestException(
              `Assigned teacher for ${mapping.subject.name} is inactive or invalid`,
            );
          }

          subjectConfigurations.push({
            classRoomId: classroom.id,
            subjectName: mapping.subject.name,
            maxMarks,
            passMarks,
            teacherId: teacherProfile?.userId ?? null,
            examDate: subjectExamDate,
            startTime,
            endTime,
          });
        }
      }
    }

    const created = await this.prisma.$transaction(async (tx) => {
      const exam = await tx.exam.create({
        data: {
          schoolId,
          name: body.name.trim(),
          category: body.category ?? 'MID_TERM',
          classRoomId: classrooms[0].id,
          startDate,
          endDate,
          maxMarks: examMaxMarks,
          passMarks: examPassMarks,
          workflowStatus: 'DRAFT',
        },
      });

      await tx.examClass.createMany({
        data: classrooms.map((classroom) => ({
          examId: exam.id,
          classRoomId: classroom.id,
          published: false,
        })),
        skipDuplicates: true,
      });

      if (subjectConfigurations.length > 0) {
        await tx.examSubject.createMany({
          data: subjectConfigurations.map((subject) => ({
            examId: exam.id,
            classRoomId: subject.classRoomId,
            subjectName: subject.subjectName,
            maxMarks: subject.maxMarks,
            passMarks: subject.passMarks,
            teacherId: subject.teacherId,
            examDate: subject.examDate,
            startTime: subject.startTime,
            endTime: subject.endTime,
            status: 'DRAFT',
          })),
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.created',
          targetType: 'Exam',
          targetId: exam.id,
          metadata: {
            name: exam.name,
            classRoomIds: classrooms.map((item) => item.id),
            subjectsConfigured: subjectConfigurations.length,
          },
        },
      });

      return exam;
    });

    return {
      id: created.id,
      message: 'Exam created successfully',
      totalClasses: classrooms.length,
      subjectsConfigured: subjectConfigurations.length,
    };
  }

  // --------------------------------------------------
  // GET EXAM CLASSES
  // --------------------------------------------------

  async listClasses(user: JwtUser, examId: string) {
    const exam = await this.getExam(user, examId);

    const examClasses = await this.prisma.examClass.findMany({
      where: { examId },
      include: {
        classRoom: true,
      },
      orderBy: {
        classRoom: {
          name: 'asc',
        },
      },
    });

    const results: Array<Record<string, any>> = [];

    for (const item of examClasses) {
      const subjects = await this.prisma.examSubject.findMany({
        where: {
          examId,
          classRoomId: item.classRoomId,
        },
        select: {
          subjectName: true,
          maxMarks: true,
          passMarks: true,
          status: true,
        },
      });

      const statistics = await this.getClassStatistics(
        examId,
        item.classRoomId,
        subjects,
      );

      const completion = await this.getClassMarkCompletion(
        examId,
        item.classRoomId,
        subjects,
        statistics.totalStudents,
      );

      results.push({
        classRoomId: item.classRoomId,
        className: item.classRoom.name,
        section: item.classRoom.section,
        classLabel: `${item.classRoom.name}-${item.classRoom.section}`,
        published: item.published,
        publishedAt: item.publishedAt,

        totalSubjects: subjects.length,
        verifiedSubjects: subjects.filter(
          (subject) => subject.status === 'VERIFIED',
        ).length,

        submittedSubjects: subjects.filter(
          (subject) => subject.status === 'SUBMITTED',
        ).length,

        draftSubjects: subjects.filter(
          (subject) => subject.status === 'DRAFT',
        ).length,

        returnedSubjects: subjects.filter(
          (subject) => subject.status === 'RETURNED',
        ).length,

        ...completion,
        ...statistics,
      });
    }

    return {
      exam: {
        id: exam.id,
        name: exam.name,
        category: exam.category,
        startDate: exam.startDate.toISOString(),
        endDate: exam.endDate.toISOString(),
        maxMarks: exam.maxMarks,
        passMarks: exam.passMarks,
      },
      totalClasses: results.length,
      classes: results,
    };
  }

  // --------------------------------------------------
  // CLASS-WISE EXAM DETAIL
  // --------------------------------------------------

  async classDetail(
    user: JwtUser,
    examId: string,
    classRoomId: string,
  ) {
    const { exam, examClass } = await this.getExamClass(
      user,
      examId,
      classRoomId,
    );

    const [subjects, students, marks] = await Promise.all([
      this.prisma.examSubject.findMany({
        where: {
          examId,
          classRoomId,
        },
        include: {
          teacher: {
            select: {
              id: true,
              name: true,
              email: true,
            },
          },
          verifier: {
            select: {
              id: true,
              name: true,
            },
          },
        },
        orderBy: {
          subjectName: 'asc',
        },
      }),

      this.prisma.studentProfile.findMany({
        where: {
          schoolId: exam.schoolId,
          classRoomId,
          status: 'ACTIVE',
        },
        include: {
          user: {
            select: {
              id: true,
              name: true,
            },
          },
        },
        orderBy: {
          user: {
            name: 'asc',
          },
        },
      }),

      this.prisma.examMark.findMany({
        where: {
          examId,
          student: {
            classRoomId,
            status: 'ACTIVE',
          },
        },
      }),
    ]);

    const subjectNames = subjects.map(
      (subject) => subject.subjectName,
    );

    const subjectConfigs = subjects.map((subject) => ({
      subjectName: subject.subjectName,
      maxMarks: subject.maxMarks,
      passMarks: subject.passMarks,
    }));

    const studentsWithMarks = students.map((student) => {
      const studentMarks: Record<string, number> = {};
      const absentSubjects: string[] = [];

      for (const mark of marks) {
        if (
          mark.studentId === student.id &&
          subjectNames.includes(mark.subject)
        ) {
          studentMarks[mark.subject] = mark.marksObtained;
          if (mark.remarks?.trim().toUpperCase() === 'ABSENT') {
            absentSubjects.push(mark.subject);
          }
        }
      }

      const result = absentSubjects.length > 0
        ? 'ABSENT'
        : this.calculateStudentResult(studentMarks, subjectConfigs);

      const totalObtained = subjects.reduce(
        (sum, subject) =>
          sum + (studentMarks[subject.subjectName] ?? 0),
        0,
      );

      const totalMax = subjects.reduce(
        (sum, subject) => sum + subject.maxMarks,
        0,
      );

      return {
        studentProfileId: student.id,
        name: student.user.name,
        admissionNo: student.admissionNo,
        rollNo: student.rollNo,
        marks: studentMarks,
        absentSubjects,
        totalObtained,
        totalMax,
        percentage:
          totalMax > 0
            ? Math.round((totalObtained / totalMax) * 100)
            : 0,
        result,
      };
    });

    const statistics = await this.getClassStatistics(
      examId,
      classRoomId,
      subjectConfigs,
    );

    const completion = await this.getClassMarkCompletion(
      examId,
      classRoomId,
      subjects,
      students.length,
    );

    const allSubjectsVerified =
      subjects.length > 0 &&
      subjects.every((subject) => subject.status === 'VERIFIED');

    return {
      id: exam.id,
      name: exam.name,
      category: exam.category,
      classRoomId,
      classLabel: `${examClass.classRoom.name}-${examClass.classRoom.section}`,
      academicYear: exam.academicYear,
      startDate: exam.startDate.toISOString(),
      endDate: exam.endDate.toISOString(),
      maxMarks: exam.maxMarks,
      passMarks: exam.passMarks,

      published: examClass.published,
      publishedAt: examClass.publishedAt,

      workflowStatus: examClass.published
        ? 'PUBLISHED'
        : 'DRAFT',

      subjects: subjects.map((subject) => ({
        id: subject.id,
        subjectName: subject.subjectName,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
        examDate: subject.examDate?.toISOString() ?? null,
        startTime: subject.startTime,
        endTime: subject.endTime,
        teacherId: subject.teacherId,
        teacher: subject.teacher,
        status: subject.status,
        submittedAt: subject.submittedAt,
        verifiedBy: subject.verifiedBy,
        verifier: subject.verifier,
        verifiedAt: subject.verifiedAt,
      })),

      students: studentsWithMarks,

      ...completion,
      ...statistics,

      allSubjectsVerified,

      canPublish:
        allSubjectsVerified &&
        students.length > 0 &&
        completion.allMarksCompleted,
    };
  }

  // --------------------------------------------------
  // LEGACY EXAM DETAILS
  // --------------------------------------------------

  async detail(
    user: JwtUser,
    id: string,
    classRoomId?: string,
  ) {
    const exam = await this.getExam(user, id);

    return this.classDetail(
      user,
      id,
      classRoomId ?? exam.classRoomId,
    );
  }

  // --------------------------------------------------
  // ADMIN CLASS EXAM REVIEW
  // --------------------------------------------------

  async adminExamReview(
    user: JwtUser,
    examId: string,
    classRoomId?: string,
  ) {
    const exam = await this.getExam(user, examId);

    const selectedClassId = classRoomId ?? exam.classRoomId;

    const detail = await this.classDetail(
      user,
      examId,
      selectedClassId,
    );

    const subjects = await this.prisma.examSubject.findMany({
      where: {
        examId,
        classRoomId: selectedClassId,
      },
      orderBy: {
        subjectName: 'asc',
      },
    });

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        student: {
          classRoomId: selectedClassId,
          status: 'ACTIVE',
        },
      },
    });

    return {
      exam: {
        id: detail.id,
        name: detail.name,
        category: detail.category,
        classRoomId: detail.classRoomId,
        classLabel: detail.classLabel,
        startDate: detail.startDate,
        endDate: detail.endDate,
        maxMarks: detail.maxMarks,
        passMarks: detail.passMarks,
        published: detail.published,
        workflowStatus: detail.workflowStatus,
      },

      subjects: subjects.map((subject) => ({
        id: subject.id,
        subjectName: subject.subjectName,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
        status: subject.status,

        marks: marks
          .filter(
            (mark) => mark.subject === subject.subjectName,
          )
          .map((mark) => ({
            studentProfileId: mark.studentId,
            marksObtained: mark.marksObtained,
            maxMarks: mark.maxMarks,
            grade: mark.grade,
            remarks: mark.remarks,
          })),
      })),

      students: detail.students.map((student) => ({
        studentProfileId: student.studentProfileId,
        name: student.name,
        rollNo: student.rollNo,
        admissionNo: student.admissionNo,
      })),
    };
  }

  // --------------------------------------------------
  // ASSIGN OR CHANGE TEACHER
  // --------------------------------------------------

  async assignSubjectTeacher(
    user: JwtUser,
    examId: string,
    subjectId: string,
    body: { teacherId: string | null },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const subject = await this.prisma.examSubject.findFirst({
      where: {
        id: subjectId,
        examId,
        exam: {
          schoolId,
        },
      },
    });

    if (!subject) {
      throw new NotFoundException('Exam subject not found');
    }

    const examClass = await this.prisma.examClass.findFirst({
      where: {
        examId,
        classRoomId: subject.classRoomId,
      },
    });

    if (examClass?.published) {
      throw new BadRequestException(
        'Cannot change teacher after publishing this class',
      );
    }

    if (
      !body ||
      !Object.prototype.hasOwnProperty.call(body, 'teacherId')
    ) {
      throw new BadRequestException(
        'Teacher selection is required',
      );
    }

    if (subject.status === 'SUBMITTED' || subject.status === 'VERIFIED') {
      throw new BadRequestException(
        'Cannot change teacher after subject submission',
      );
    }

    const existingMarks = await this.prisma.examMark.count({
      where: {
        examId,
        student: {
          classRoomId: subject.classRoomId,
        },
        subject: subject.subjectName,
      },
    });

    if (existingMarks > 0) {
      throw new BadRequestException(
        'Cannot change teacher after marks have been entered',
      );
    }

    if (body.teacherId !== null) {
      const teacher = await this.prisma.user.findFirst({
        where: {
          id: body.teacherId,
          schoolId,
          role: 'TEACHER',
          status: 'ACTIVE',
        },
      });

      if (!teacher) {
        throw new BadRequestException(
          'Selected teacher is invalid or inactive',
        );
      }
    }

    const updatedSubject =
      await this.prisma.examSubject.update({
        where: { id: subjectId },
        data: {
          teacherId: body.teacherId,
        },
        include: {
          teacher: {
            select: {
              id: true,
              name: true,
              email: true,
            },
          },
        },
      });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.subject_teacher_assigned',
        targetType: 'ExamSubject',
        targetId: subjectId,
        metadata: {
          examId,
          classRoomId: subject.classRoomId,
          subjectName: subject.subjectName,
          teacherId: body.teacherId,
        },
      },
    });

    return {
      success: true,
      message: body.teacherId
        ? 'Teacher assigned successfully'
        : 'Teacher assignment removed successfully',
      subject: updatedSubject,
    };
  }

  // --------------------------------------------------
  // CONFIGURE SUBJECTS FOR ONE CLASS
  // --------------------------------------------------

  async configureSubjects(
    user: JwtUser,
    examId: string,
    body: {
      classRoomId?: string;
      subjects: Array<{
        subjectName: string;
        maxMarks?: number;
        passMarks?: number;
        teacherId?: string;
      }>;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const exam = await this.getExam(user, examId);

    const classRoomId =
      body.classRoomId ?? exam.classRoomId;

    const { examClass } = await this.getExamClass(
      user,
      examId,
      classRoomId,
    );

    if (examClass.published) {
      throw new BadRequestException(
        'Cannot change subjects after publishing this class',
      );
    }

    if (
      !Array.isArray(body?.subjects) ||
      body.subjects.length === 0
    ) {
      throw new BadRequestException(
        'At least one subject is required',
      );
    }

    const existingMarks = await this.prisma.examMark.count({
      where: {
        examId,
        student: {
          classRoomId,
        },
      },
    });

    if (existingMarks > 0) {
      throw new BadRequestException(
        'Cannot reconfigure subjects after marks have been entered',
      );
    }

    const names = body.subjects.map((subject) =>
      subject.subjectName?.trim(),
    );

    if (
      names.some((name) => !name) ||
      new Set(names).size !== names.length
    ) {
      throw new BadRequestException(
        'Subject names must be valid and unique',
      );
    }

    for (const subject of body.subjects) {
      const maxMarks = subject.maxMarks ?? exam.maxMarks;
      const passMarks = subject.passMarks ?? exam.passMarks;

      if (
        !Number.isInteger(maxMarks) ||
        maxMarks <= 0 ||
        !Number.isInteger(passMarks) ||
        passMarks < 0 ||
        passMarks > maxMarks
      ) {
        throw new BadRequestException(
          `Invalid marks configuration for ${subject.subjectName}`,
        );
      }

      if (subject.teacherId) {
        const teacher = await this.prisma.user.findFirst({
          where: {
            id: subject.teacherId,
            schoolId,
            role: 'TEACHER',
            status: 'ACTIVE',
          },
        });

        if (!teacher) {
          throw new BadRequestException(
            `Invalid teacher for ${subject.subjectName}`,
          );
        }
      }
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.examSubject.deleteMany({
        where: {
          examId,
          classRoomId,
        },
      });

      await tx.examSubject.createMany({
        data: body.subjects.map((subject) => ({
          examId,
          classRoomId,
          subjectName: subject.subjectName.trim(),
          maxMarks: subject.maxMarks ?? exam.maxMarks,
          passMarks: subject.passMarks ?? exam.passMarks,
          teacherId: subject.teacherId ?? null,
          status: 'DRAFT',
        })),
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.subjects_configured',
          targetType: 'Exam',
          targetId: examId,
          metadata: {
            classRoomId,
            subjects: names,
          },
        },
      });
    });

    return {
      success: true,
      message: 'Class subjects configured successfully',
      classRoomId,
      count: body.subjects.length,
    };
  }

  // --------------------------------------------------
  // UPDATE EXAM
  // --------------------------------------------------

  async update(user: JwtUser, id: string, body: any) {
    const exam = await this.getExam(user, id);

    const examClasses = await this.prisma.examClass.findMany({
      where: { examId: id },
    });

    if (examClasses.some((item) => item.published)) {
      throw new BadRequestException(
        'Cannot update an exam after a class has been published',
      );
    }

    if (body.classRoomId) {
      const classroom = await this.prisma.classRoom.findFirst({
        where: {
          id: body.classRoomId,
          schoolId: exam.schoolId,
        },
      });

      if (!classroom) {
        throw new BadRequestException('Invalid classroom');
      }
    }

    const data: any = {};

    if (body.name !== undefined) data.name = body.name;
    if (body.category !== undefined) data.category = body.category;

    if (body.startDate !== undefined) {
      const date = new Date(body.startDate);
      if (Number.isNaN(date.getTime())) {
        throw new BadRequestException('Invalid start date');
      }
      data.startDate = date;
    }

    if (body.endDate !== undefined) {
      const date = new Date(body.endDate);
      if (Number.isNaN(date.getTime())) {
        throw new BadRequestException('Invalid end date');
      }
      data.endDate = date;
    }

    if (body.maxMarks !== undefined) {
      data.maxMarks = body.maxMarks;
    }

    if (body.passMarks !== undefined) {
      data.passMarks = body.passMarks;
    }

    if (body.classRoomId !== undefined) {
      data.classRoomId = body.classRoomId;
    }

    return this.prisma.exam.update({
      where: { id },
      data,
    });
  }

  // --------------------------------------------------
  // ENTER MARKS (single implementation — duplicate removed)
  // --------------------------------------------------

  async enterMarks(
    user: JwtUser,
    examId: string,
    body: {
      classRoomId?: string;
      marks: any[];
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const exam = await this.getExam(user, examId);

    const classRoomId = body.classRoomId ?? exam.classRoomId;

    const { examClass } = await this.getExamClass(
      user,
      examId,
      classRoomId,
    );

    if (examClass.published) {
      throw new BadRequestException(
        'Cannot modify marks after publishing this class',
      );
    }

    if (!Array.isArray(body?.marks) || body.marks.length === 0) {
      throw new BadRequestException('Marks are required');
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        classRoomId,
        status: 'ACTIVE',
      },
      select: { id: true },
    });

    if (students.length === 0) {
      throw new BadRequestException(
        'No active students found for this class',
      );
    }

    const studentIds = new Set(students.map((student) => student.id));

    const subjects = await this.prisma.examSubject.findMany({
      where: {
        examId,
        classRoomId,
      },
    });

    if (subjects.length === 0) {
      throw new BadRequestException(
        'No subjects are configured for this class',
      );
    }

    const subjectMap = new Map<
      string,
      (typeof subjects)[number]
    >(
      subjects.map((subject) => [
        subject.subjectName,
        subject,
      ]),
    );

    // Validate each student + subject combination.
    // A student can have marks for multiple subjects.
    const uniqueEntries = new Set<string>();

    for (const mark of body.marks) {
      const studentId = String(mark.studentProfileId ?? '');
      const subjectName = String(mark.subject ?? '');

      if (!studentIds.has(studentId)) {
        throw new BadRequestException(
          'One or more students are invalid or do not belong to this class',
        );
      }

      const configuredSubject = subjectMap.get(subjectName);

      if (!configuredSubject) {
        throw new BadRequestException(
          `Subject ${subjectName} is not configured for this class`,
        );
      }

      if (
        configuredSubject.status === 'SUBMITTED' ||
        configuredSubject.status === 'VERIFIED'
      ) {
        throw new BadRequestException(
          `Marks are locked for ${subjectName}`,
        );
      }

      const entryKey = `${studentId}|${subjectName}`;

      if (uniqueEntries.has(entryKey)) {
        throw new BadRequestException(
          `Duplicate marks entry for ${subjectName}`,
        );
      }

      uniqueEntries.add(entryKey);

      const obtained = Number(mark.marksObtained);

      if (
        !Number.isFinite(obtained) ||
        obtained < 0 ||
        obtained > configuredSubject.maxMarks ||
        (mark.isAbsent === true && obtained !== 0)
      ) {
        throw new BadRequestException(
          `Invalid marks for ${subjectName}`,
        );
      }
    }

    await this.prisma.$transaction(async (tx) => {
      // Save marks.
      for (const mark of body.marks) {
        const configuredSubject = subjectMap.get(mark.subject)!;

        await tx.examMark.upsert({
          where: {
            examId_studentId_subject: {
              examId,
              studentId: mark.studentProfileId,
              subject: mark.subject,
            },
          },
          create: {
            examId,
            studentId: mark.studentProfileId,
            subject: mark.subject,
            marksObtained: Number(mark.marksObtained),
            maxMarks: configuredSubject.maxMarks,
            grade: mark.isAbsent === true ? 'AB' : mark.grade ?? null,
            remarks: mark.isAbsent === true ? 'ABSENT' : mark.remarks ?? null,
          },
          update: {
            marksObtained: Number(mark.marksObtained),
            maxMarks: configuredSubject.maxMarks,
            grade: mark.isAbsent === true ? 'AB' : mark.grade ?? null,
            remarks: mark.isAbsent === true ? 'ABSENT' : mark.remarks ?? null,
          },
        });
      }

      // Automatically submit each subject when every active
      // student has a mark for that subject.
      for (const subject of subjects) {
        if (
          subject.status === 'SUBMITTED' ||
          subject.status === 'VERIFIED'
        ) {
          continue;
        }

        const subjectMarks = await tx.examMark.findMany({
          where: {
            examId,
            subject: subject.subjectName,
            studentId: {
              in: students.map((student) => student.id),
            },
          },
          select: {
            studentId: true,
          },
        });

        const markedStudentIds = new Set(
          subjectMarks.map((mark) => mark.studentId),
        );

        const allStudentsHaveMarks =
          students.every((student) =>
            markedStudentIds.has(student.id),
          );

        if (allStudentsHaveMarks) {
          await tx.examSubject.update({
            where: { id: subject.id },
            data: {
              status: 'SUBMITTED',
              submittedAt: new Date(),
              verifiedBy: null,
              verifiedAt: null,
            },
          });
        }
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.marks_entered',
          targetType: 'Exam',
          targetId: examId,
          metadata: {
            classRoomId,
            count: body.marks.length,
          },
        },
      });
    });

    return {
      success: true,
      message:
        'Marks saved. Completed subjects submitted for verification.',
      count: body.marks.length,
      classRoomId,
    };
  }

  // --------------------------------------------------
  // SUBMIT EXISTING DRAFT MARKS FOR VERIFICATION
  // --------------------------------------------------

  async submitSubjectForVerification(
    user: JwtUser,
    examId: string,
    subjectId: string,
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const subject = await this.prisma.examSubject.findFirst({
      where: {
        id: subjectId,
        examId,
        exam: { schoolId },
      },
    });

    if (!subject) {
      throw new NotFoundException('Exam subject not found');
    }

    const examClass = await this.prisma.examClass.findFirst({
      where: {
        examId,
        classRoomId: subject.classRoomId,
      },
    });

    if (!examClass) {
      throw new NotFoundException('Exam class not found');
    }

    if (examClass.published) {
      throw new BadRequestException(
        'Published class cannot be modified',
      );
    }

    if (subject.status === 'VERIFIED') {
      throw new BadRequestException(
        'This subject is already verified',
      );
    }

    if (subject.status === 'SUBMITTED') {
      throw new BadRequestException(
        'This subject is already submitted for verification',
      );
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        classRoomId: subject.classRoomId,
        status: 'ACTIVE',
      },
      select: { id: true },
    });

    if (students.length === 0) {
      throw new BadRequestException(
        'No active students found for this class',
      );
    }

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        subject: subject.subjectName,
        studentId: {
          in: students.map((student) => student.id),
        },
      },
    });

    const marksByStudent = new Map(
      marks.map((mark) => [mark.studentId, mark]),
    );

    for (const student of students) {
      const mark = marksByStudent.get(student.id);

      if (!mark) {
        throw new BadRequestException(
          `Marks are missing for one or more students in ${subject.subjectName}`,
        );
      }

      if (
        !Number.isFinite(mark.marksObtained) ||
        mark.marksObtained < 0 ||
        mark.marksObtained > subject.maxMarks ||
        mark.maxMarks !== subject.maxMarks
      ) {
        throw new BadRequestException(
          `Invalid marks found for ${subject.subjectName}`,
        );
      }
    }

    const updated = await this.prisma.examSubject.update({
      where: { id: subjectId },
      data: {
        status: 'SUBMITTED',
        submittedAt: new Date(),
        verifiedBy: null,
        verifiedAt: null,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.subject_submitted_for_verification',
        targetType: 'ExamSubject',
        targetId: subjectId,
        metadata: {
          examId,
          classRoomId: subject.classRoomId,
          subjectName: subject.subjectName,
          totalStudents: students.length,
        },
      },
    });

    return {
      success: true,
      message: `${subject.subjectName} submitted for verification`,
      subject: updated,
    };
  }

  // --------------------------------------------------
  // VERIFY SUBJECT
  // --------------------------------------------------

  async verifySubject(
    user: JwtUser,
    examId: string,
    subjectId: string,
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const subject = await this.prisma.examSubject.findFirst({
      where: {
        id: subjectId,
        examId,
        exam: { schoolId },
      },
    });

    if (!subject) {
      throw new NotFoundException('Exam subject not found');
    }

    const examClass = await this.prisma.examClass.findFirst({
      where: {
        examId,
        classRoomId: subject.classRoomId,
      },
    });

    if (!examClass) {
      throw new NotFoundException('Exam class not found');
    }

    if (examClass.published) {
      throw new BadRequestException(
        'Published class cannot be modified',
      );
    }

    if (subject.status !== 'SUBMITTED') {
      throw new BadRequestException(
        `${subject.subjectName} is currently ${subject.status}. Submit marks for verification before verifying this subject.`
      );
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        classRoomId: subject.classRoomId,
        status: 'ACTIVE',
      },
      select: { id: true },
    });

    if (students.length === 0) {
      throw new BadRequestException(
        'No active students found for this class',
      );
    }

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        subject: subject.subjectName,
        studentId: {
          in: students.map((student) => student.id),
        },
      },
    });

    if (marks.length !== students.length) {
      throw new BadRequestException(
        `${subject.subjectName}: marks are missing for one or more students`,
      );
    }

    for (const mark of marks) {
      if (
        !Number.isFinite(mark.marksObtained) ||
        mark.marksObtained < 0 ||
        mark.marksObtained > subject.maxMarks ||
        mark.maxMarks !== subject.maxMarks
      ) {
        throw new BadRequestException(
          `Invalid marks found for ${subject.subjectName}`,
        );
      }
    }

    const updated = await this.prisma.examSubject.update({
      where: { id: subject.id },
      data: {
        status: 'VERIFIED',
        verifiedBy: user.id,
        verifiedAt: new Date(),
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.subject_verified',
        targetType: 'ExamSubject',
        targetId: subject.id,
        metadata: {
          examId,
          classRoomId: subject.classRoomId,
          subjectName: subject.subjectName,
        },
      },
    });

    return {
      success: true,
      message: `${subject.subjectName} verified successfully`,
      subject: updated,
    };
  }

  // --------------------------------------------------
  // RETURN SUBJECT
  // --------------------------------------------------

  async returnSubject(
    user: JwtUser,
    examId: string,
    subjectId: string,
    body: { reason?: string },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const subject = await this.prisma.examSubject.findFirst({
      where: {
        id: subjectId,
        examId,
        exam: { schoolId },
      },
    });

    if (!subject) {
      throw new NotFoundException('Exam subject not found');
    }

    const examClass = await this.prisma.examClass.findFirst({
      where: {
        examId,
        classRoomId: subject.classRoomId,
      },
    });

    if (examClass?.published) {
      throw new BadRequestException(
        'Cannot return a subject after publishing this class',
      );
    }

    if (subject.status !== 'SUBMITTED') {
      throw new BadRequestException(
        'Only submitted subjects can be returned',
      );
    }

    const updated = await this.prisma.examSubject.update({
      where: { id: subjectId },
      data: {
        status: 'RETURNED',
        submittedAt: null,
        verifiedBy: null,
        verifiedAt: null,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'exam.subject_returned',
        targetType: 'ExamSubject',
        targetId: subjectId,
        metadata: {
          examId,
          classRoomId: subject.classRoomId,
          reason: body?.reason ?? null,
        },
      },
    });

    return {
      success: true,
      message: 'Subject returned to teacher',
      subject: updated,
    };
  }

  // --------------------------------------------------
  // PUBLISH ONE CLASS
  // --------------------------------------------------

  async publishClass(
    user: JwtUser,
    examId: string,
    classRoomId: string,
  ) {
    const { exam, examClass } = await this.getExamClass(
      user,
      examId,
      classRoomId,
    );

    if (examClass.published) {
      throw new BadRequestException(
        'This class is already published',
      );
    }

    const subjects = await this.prisma.examSubject.findMany({
      where: {
        examId,
        classRoomId,
      },
      orderBy: {
        subjectName: 'asc',
      },
    });

    if (subjects.length === 0) {
      throw new BadRequestException(
        'Configure exam subjects before publishing',
      );
    }

    const unverified = subjects.filter(
      (subject) => subject.status !== 'VERIFIED',
    );

    if (unverified.length > 0) {
      const details = unverified
        .map(
          (subject) =>
            `${subject.subjectName} (${subject.status})`,
        )
        .join(', ');

      throw new BadRequestException(
        `Verification pending for: ${details}`,
      );
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId: exam.schoolId,
        classRoomId,
        status: 'ACTIVE',
      },
      select: { id: true },
    });

    if (students.length === 0) {
      throw new BadRequestException(
        'No active students found for this class',
      );
    }

    const expectedMarks = students.length * subjects.length;

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        studentId: {
          in: students.map((student) => student.id),
        },
        subject: {
          in: subjects.map((subject) => subject.subjectName),
        },
      },
    });

    const marksMap = new Map(
      marks.map((mark) => [
        `${mark.studentId}|${mark.subject}`,
        mark,
      ]),
    );

    if (marksMap.size !== expectedMarks) {
      throw new BadRequestException(
        `Cannot publish. ${expectedMarks - marksMap.size} mark record(s) are missing`,
      );
    }

    for (const student of students) {
      for (const subject of subjects) {
        const mark = marksMap.get(
          `${student.id}|${subject.subjectName}`,
        );

        if (
          !mark ||
          !Number.isFinite(mark.marksObtained) ||
          mark.marksObtained < 0 ||
          mark.marksObtained > subject.maxMarks ||
          mark.maxMarks !== subject.maxMarks
        ) {
          throw new BadRequestException(
            `Invalid or missing marks for ${subject.subjectName}`,
          );
        }
      }
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.examClass.update({
        where: { id: examClass.id },
        data: {
          published: true,
          publishedAt: new Date(),
        },
      });

      const remaining = await tx.examClass.count({
        where: {
          examId,
          published: false,
        },
      });

      await tx.exam.update({
        where: { id: examId },
        data: {
          published: remaining === 0,
          workflowStatus:
            remaining === 0 ? 'PUBLISHED' : 'DRAFT',
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.class_published',
          targetType: 'ExamClass',
          targetId: examClass.id,
          metadata: {
            examId,
            classRoomId,
            totalStudents: students.length,
            totalSubjects: subjects.length,
          },
        },
      });
    });

    return {
      success: true,
      message: 'Class exam published successfully',
      classRoomId,
    };
  }

  // --------------------------------------------------
  // UNPUBLISH ONE CLASS
  // --------------------------------------------------

  async unpublishClass(
    user: JwtUser,
    examId: string,
    classRoomId: string,
  ) {
    const { exam, examClass } = await this.getExamClass(
      user,
      examId,
      classRoomId,
    );

    if (!examClass.published) {
      throw new BadRequestException(
        'This class is not published',
      );
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.examClass.update({
        where: { id: examClass.id },
        data: {
          published: false,
          publishedAt: null,
        },
      });

      await tx.exam.update({
        where: { id: examId },
        data: {
          published: false,
          workflowStatus: 'DRAFT',
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'exam.class_unpublished',
          targetType: 'ExamClass',
          targetId: examClass.id,
          metadata: {
            examId,
            classRoomId,
          },
        },
      });
    });

    return {
      success: true,
      message: 'Class exam unpublished successfully',
      classRoomId,
    };
  }

  // --------------------------------------------------
  // LEGACY PUBLISH - PRIMARY CLASS
  // --------------------------------------------------

  async publish(user: JwtUser, id: string) {
    const exam = await this.getExam(user, id);

    return this.publishClass(
      user,
      id,
      exam.classRoomId,
    );
  }

  // --------------------------------------------------
  // LEGACY UNPUBLISH - PRIMARY CLASS
  // --------------------------------------------------

  async unpublish(user: JwtUser, id: string) {
    const exam = await this.getExam(user, id);

    return this.unpublishClass(
      user,
      id,
      exam.classRoomId,
    );
  }

  // --------------------------------------------------
  // ANALYTICS - CLASS-WISE
  // --------------------------------------------------

  async analytics(
    user: JwtUser,
    id: string,
    classRoomId?: string,
  ) {
    const exam = await this.getExam(user, id);

    const selectedClassId =
      classRoomId ?? exam.classRoomId;

    const { examClass } = await this.getExamClass(
      user,
      id,
      selectedClassId,
    );

    const subjects = await this.prisma.examSubject.findMany({
      where: {
        examId: id,
        classRoomId: selectedClassId,
      },
    });

    const [students, marks] = await Promise.all([
      this.prisma.studentProfile.findMany({
        where: {
          schoolId: exam.schoolId,
          classRoomId: selectedClassId,
          status: 'ACTIVE',
        },
        select: { id: true },
      }),

      this.prisma.examMark.findMany({
        where: {
          examId: id,
          student: {
            classRoomId: selectedClassId,
            status: 'ACTIVE',
          },
          subject: {
            in: subjects.map((subject) => subject.subjectName),
          },
        },
      }),
    ]);

    const subjectAverages = subjects.map((subject) => {
      const subjectMarks = marks.filter(
        (mark) => mark.subject === subject.subjectName,
      );

      const total = subjectMarks.reduce(
        (sum, mark) => sum + mark.marksObtained,
        0,
      );

      const maximum =
        subjectMarks.length * subject.maxMarks;

      return {
        subject: subject.subjectName,
        averagePercent:
          maximum > 0
            ? Math.round((total / maximum) * 100)
            : 0,
        totalStudents: students.length,
        marksEntered: subjectMarks.length,
      };
    });

    const gradeDistribution: Record<string, number> = {
      A: 0,
      B: 0,
      C: 0,
      D: 0,
      F: 0,
      PENDING: 0,
    };

    let passed = 0;
    let failed = 0;
    let pending = 0;

    let totalObtained = 0;
    let totalMaximum = 0;

    for (const student of students) {
      const studentMarks: Record<string, number> = {};

      for (const mark of marks) {
        if (mark.studentId === student.id) {
          studentMarks[mark.subject] = mark.marksObtained;
        }
      }

      const result = this.calculateStudentResult(
        studentMarks,
        subjects,
      );

      if (result === 'PENDING') {
        pending++;
        gradeDistribution.PENDING++;
        continue;
      }

      if (result === 'PASS') passed++;
      else failed++;

      let obtained = 0;
      let maximum = 0;

      for (const subject of subjects) {
        obtained += studentMarks[subject.subjectName] ?? 0;
        maximum += subject.maxMarks;
      }

      totalObtained += obtained;
      totalMaximum += maximum;

      const percentage =
        maximum > 0 ? (obtained / maximum) * 100 : 0;

      if (result === 'FAIL') {
        gradeDistribution.F++;
      } else if (percentage >= 90) {
        gradeDistribution.A++;
      } else if (percentage >= 75) {
        gradeDistribution.B++;
      } else if (percentage >= 60) {
        gradeDistribution.C++;
      } else {
        gradeDistribution.D++;
      }
    }

    const totalStudents = students.length;

    return {
      exam: {
        id: exam.id,
        name: exam.name,
        classRoomId: selectedClassId,
        classLabel: `${examClass.classRoom.name}-${examClass.classRoom.section}`,
        published: examClass.published,
      },

      totalStudents,
      passedStudents: passed,
      failedStudents: failed,
      pendingStudents: pending,

      averagePercent:
        totalMaximum > 0
          ? Math.round(
              (totalObtained / totalMaximum) * 100,
            )
          : 0,

      passPercent:
        totalStudents > 0
          ? Math.round((passed / totalStudents) * 100)
          : 0,

      gradeDistribution,
      subjectAverages,
    };
  }

  // --------------------------------------------------
  // INDIVIDUAL REPORT CARD
  // --------------------------------------------------

  async reportCard(
    user: JwtUser,
    examId: string,
    studentProfileId: string,
  ) {
    const exam = await this.getExam(user, examId);

    const student = await this.prisma.studentProfile.findFirst({
      where: {
        id: studentProfileId,
        schoolId: exam.schoolId,
        status: 'ACTIVE',
      },
      include: {
        user: true,
        classRoom: true,
      },
    });

    if (!student) {
      throw new NotFoundException('Student not found');
    }

    if (!student.classRoomId || !student.classRoom) {
      throw new BadRequestException(
        'Student is not assigned to a class',
      );
    }

    const examClass = await this.prisma.examClass.findFirst({
      where: {
        examId,
        classRoomId: student.classRoomId,
        published: true,
      },
    });

    if (!examClass) {
      throw new BadRequestException(
        'The exam report card will be available after the class exam is published',
      );
    }

    const subjects = await this.prisma.examSubject.findMany({
      where: {
        examId,
        classRoomId: student.classRoomId,
      },
      orderBy: {
        subjectName: 'asc',
      },
    });

    if (subjects.length === 0) {
      throw new NotFoundException(
        'No subjects are configured for this exam',
      );
    }

    const marks = await this.prisma.examMark.findMany({
      where: {
        examId,
        studentId: studentProfileId,
        subject: {
          in: subjects.map((subject) => subject.subjectName),
        },
      },
      orderBy: {
        subject: 'asc',
      },
    });

    const marksBySubject = new Map(
      marks.map((mark) => [mark.subject, mark]),
    );

    const reportSubjects = subjects.map((subject) => {
      const mark = marksBySubject.get(subject.subjectName);

      return {
        subject: subject.subjectName,
        marksObtained: mark?.marksObtained ?? null,
        maxMarks: subject.maxMarks,
        passMarks: subject.passMarks,
        grade: mark?.grade ?? null,
        percent:
          mark && subject.maxMarks > 0
            ? Math.round(
                (mark.marksObtained / subject.maxMarks) * 100,
              )
            : null,
        result: !mark
          ? 'PENDING'
          : mark.marksObtained >= subject.passMarks
            ? 'PASS'
            : 'FAIL',
      };
    });

    const incomplete = reportSubjects.some(
      (subject) => subject.marksObtained === null,
    );

    const totalObtained = reportSubjects.reduce(
      (sum, subject) =>
        sum + (subject.marksObtained ?? 0),
      0,
    );

    const totalMax = subjects.reduce(
      (sum, subject) => sum + subject.maxMarks,
      0,
    );

    const percent =
      totalMax > 0
        ? Math.round((totalObtained / totalMax) * 100)
        : 0;

    const failedSubject = reportSubjects.some(
      (subject) => subject.result === 'FAIL',
    );

    const result = incomplete
      ? 'PENDING'
      : failedSubject
        ? 'FAIL'
        : 'PASS';

    const grade =
      result === 'PENDING'
        ? 'PENDING'
        : result === 'FAIL'
          ? 'F'
          : percent >= 90
            ? 'A+'
            : percent >= 80
              ? 'A'
              : percent >= 70
                ? 'B+'
                : percent >= 60
                  ? 'B'
                  : 'C';

    return {
      exam: {
        id: exam.id,
        name: exam.name,
        category: exam.category,
        classLabel: `${student.classRoom.name}-${student.classRoom.section}`,
        startDate: exam.startDate.toISOString(),
        endDate: exam.endDate.toISOString(),
      },

      student: {
        id: student.id,
        name: student.user.name,
        rollNo: student.rollNo,
        admissionNo: student.admissionNo,
        classLabel: `${student.classRoom.name}-${student.classRoom.section}`,
      },

      subjects: reportSubjects,
      totalObtained,
      totalMax,
      percent,
      grade,
      result,
    };
  }
}
