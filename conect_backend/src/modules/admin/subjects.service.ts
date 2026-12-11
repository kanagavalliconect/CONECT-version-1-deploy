
import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ConflictException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class SubjectsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly schoolScope: SchoolScopeService,
  ) {}

  private normalizeName(value: unknown): string {
    if (typeof value !== 'string' || !value.trim()) {
      throw new BadRequestException('Subject name is required');
    }

    return value.trim().replace(/\s+/g, ' ');
  }

  private async getClassroom(user: JwtUser, classRoomId: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const classroom = await this.prisma.classRoom.findFirst({
      where: {
        id: classRoomId,
        schoolId,
      },
    });

    if (!classroom) {
      throw new NotFoundException('Classroom not found');
    }

    return { schoolId, classroom };
  }

  // --------------------------------------------------
  // LIST SUBJECTS
  // --------------------------------------------------

  async list(user: JwtUser, search?: string) {
    const { schoolId } = this.schoolScope.scope(user);

    return this.prisma.subject.findMany({
      where: {
        schoolId,
        ...(search?.trim()
          ? {
              name: {
                contains: search.trim(),
                mode: 'insensitive',
              },
            }
          : {}),
      },
      include: {
        _count: {
          select: {
            classSubjects: true,
          },
        },
      },
      orderBy: {
        name: 'asc',
      },
    });
  }

  // --------------------------------------------------
  // CREATE SUBJECT
  // --------------------------------------------------

  async create(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const name = this.normalizeName(body?.name);

    const code =
      typeof body?.code === 'string' && body.code.trim()
        ? body.code.trim().toUpperCase()
        : null;

    if (
      body?.description !== undefined &&
      body.description !== null &&
      typeof body.description !== 'string'
    ) {
      throw new BadRequestException('Invalid subject description');
    }

    const existing = await this.prisma.subject.findFirst({
      where: {
        schoolId,
        OR: [
          { name: { equals: name, mode: 'insensitive' } },
          ...(code ? [{ code }] : []),
        ],
      },
    });

    if (existing) {
      throw new ConflictException(
        'A subject with this name or code already exists',
      );
    }

    try {
      const subject = await this.prisma.subject.create({
        data: {
          schoolId,
          name,
          code,
          description: body.description?.trim() || null,
        },
      });

      await this.prisma.auditLog.create({
        data: {
          actorId: user.id,
          action: 'subject.created',
          targetType: 'Subject',
          targetId: subject.id,
          metadata: { name, code },
        },
      });

      return {
        success: true,
        message: 'Subject created successfully',
        subject,
      };
    } catch (error) {
      if ((error as any)?.code === 'P2002') {
        throw new ConflictException('Subject already exists');
      }

      throw error;
    }
  }

  // --------------------------------------------------
  // UPDATE SUBJECT
  // --------------------------------------------------

  async update(user: JwtUser, subjectId: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const subject = await this.prisma.subject.findFirst({
      where: {
        id: subjectId,
        schoolId,
      },
    });

    if (!subject) {
      throw new NotFoundException('Subject not found');
    }

    const data: any = {};

    if (body.name !== undefined) {
      data.name = this.normalizeName(body.name);
    }

    if (body.code !== undefined) {
      data.code =
        typeof body.code === 'string' && body.code.trim()
          ? body.code.trim().toUpperCase()
          : null;
    }

    if (body.description !== undefined) {
      if (
        body.description !== null &&
        typeof body.description !== 'string'
      ) {
        throw new BadRequestException('Invalid description');
      }

      data.description = body.description?.trim() || null;
    }

    if (body.isActive !== undefined) {
      if (typeof body.isActive !== 'boolean') {
        throw new BadRequestException('isActive must be boolean');
      }

      data.isActive = body.isActive;
    }

    if (Object.keys(data).length === 0) {
      throw new BadRequestException('No subject changes provided');
    }

    try {
      const updated = await this.prisma.subject.update({
        where: { id: subjectId },
        data,
      });

      await this.prisma.auditLog.create({
        data: {
          actorId: user.id,
          action: 'subject.updated',
          targetType: 'Subject',
          targetId: subjectId,
          metadata: data,
        },
      });

      return {
        success: true,
        message: 'Subject updated successfully',
        subject: updated,
      };
    } catch (error) {
      if ((error as any)?.code === 'P2002') {
        throw new ConflictException(
          'Subject name or code already exists',
        );
      }

      throw error;
    }
  }

  // --------------------------------------------------
  // GET SUBJECTS ASSIGNED TO A CLASS
  // --------------------------------------------------

  async getClassSubjects(user: JwtUser, classRoomId: string) {
    const { schoolId } = await this.getClassroom(user, classRoomId);

    const mappings = await this.prisma.classSubject.findMany({
      where: {
        classRoomId,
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
            user: {
              select: {
                id: true,
                name: true,
                email: true,
                status: true,
                staffProfile: { select: { designation: true } },
              },
            },
          },
        },
      },
      orderBy: {
        subject: {
          name: 'asc',
        },
      },
    });

    return mappings.map((mapping) => ({
      id: mapping.id,
      subjectId: mapping.subjectId,
      subjectName: mapping.subject.name,
      code: mapping.subject.code,
      teacherProfileId: mapping.teacherProfileId,
      teacherId: mapping.teacherProfile?.userId ?? null,
      teacherName: mapping.teacherProfile?.user?.name ?? null,
      teacherEmail: mapping.teacherProfile?.user?.email ?? null,
      teacherDesignation:
        mapping.teacherProfile?.user?.staffProfile?.designation ??
        mapping.teacherProfile?.specialization ??
        null,
      isActive: mapping.isActive,
    }));
  }

  // --------------------------------------------------
  // ASSIGN SUBJECTS TO A CLASS
  // --------------------------------------------------

  async assignClassSubjects(
    user: JwtUser,
    classRoomId: string,
    body: {
      subjects: Array<{
        subjectId: string;
        teacherProfileId?: string | null;
      }>;
    },
  ) {
    const { schoolId } = await this.getClassroom(user, classRoomId);

    if (!Array.isArray(body?.subjects) || body.subjects.length === 0) {
      throw new BadRequestException(
        'At least one subject is required',
      );
    }

    const ids = body.subjects.map((item) => item.subjectId);

    if (
      ids.some((id) => typeof id !== 'string' || !id.trim()) ||
      new Set(ids).size !== ids.length
    ) {
      throw new BadRequestException(
        'Subject selections must be valid and unique',
      );
    }

    const subjects = await this.prisma.subject.findMany({
      where: {
        id: { in: ids },
        schoolId,
        isActive: true,
      },
      select: {
        id: true,
      },
    });

    if (subjects.length !== ids.length) {
      throw new BadRequestException(
        'One or more selected subjects are invalid or inactive',
      );
    }

    for (const item of body.subjects) {
      if (item.teacherProfileId) {
        await this.validateTeacher(
          schoolId,
          item.teacherProfileId,
        );
      }
    }

    const result = await this.prisma.$transaction(async (tx) => {
      const saved: Array<{
  id: string;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
  classRoomId: string;
  subjectId: string;
  teacherProfileId: string | null;
}> = [];

      for (const item of body.subjects) {
        const hasTeacherSelection =
          Object.prototype.hasOwnProperty.call(
            item,
            'teacherProfileId',
          );

        const mapping = await tx.classSubject.upsert({
          where: {
            classRoomId_subjectId: {
              classRoomId,
              subjectId: item.subjectId,
            },
          },
          create: {
            classRoomId,
            subjectId: item.subjectId,
            teacherProfileId: item.teacherProfileId ?? null,
            isActive: true,
          },
          update: {
            isActive: true,
            ...(hasTeacherSelection
              ? {
                  teacherProfileId: item.teacherProfileId ?? null,
                }
              : {}),
          },
        });

        saved.push(mapping);
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'class.subjects_assigned',
          targetType: 'ClassRoom',
          targetId: classRoomId,
          metadata: {
            subjectIds: ids,
          },
        },
      });

      return saved;
    });

    return {
      success: true,
      message: 'Class subjects assigned successfully',
      count: result.length,
      mappings: result,
    };
  }

  // --------------------------------------------------
  // VALIDATE TEACHER
  // --------------------------------------------------

  private async validateTeacher(
    schoolId: string,
    teacherProfileId: string,
  ) {
    const teacher = await this.prisma.teacherProfile.findFirst({
      where: {
        id: teacherProfileId,
        schoolId,
        status: 'ACTIVE',
        user: {
          is: {
            schoolId,
            role: 'TEACHER',
            status: 'ACTIVE',
          },
        },
      },
      include: {
        user: {
          select: {
            id: true,
            name: true,
            email: true,
            role: true,
            status: true,
            schoolId: true,
          },
        },
      },
    });

    if (!teacher) {
      throw new BadRequestException(
        'Selected teacher is invalid, inactive, or belongs to another school',
      );
    }

    return teacher;
  }

  // --------------------------------------------------
  // ASSIGN OR CHANGE TEACHER
  // --------------------------------------------------

  async assignTeacher(
    user: JwtUser,
    classRoomId: string,
    subjectId: string,
    body: { teacherProfileId: string | null },
  ) {
    const { schoolId } = await this.getClassroom(
      user,
      classRoomId,
    );

    if (
      !body ||
      !Object.prototype.hasOwnProperty.call(
        body,
        'teacherProfileId',
      )
    ) {
      throw new BadRequestException(
        'Teacher selection is required',
      );
    }

    const mapping = await this.prisma.classSubject.findFirst({
      where: {
        classRoomId,
        subjectId,
        subject: {
          schoolId,
          isActive: true,
        },
      },
    });

    if (!mapping) {
      throw new NotFoundException(
        'Class subject assignment not found',
      );
    }

    if (body.teacherProfileId !== null) {
      await this.validateTeacher(
        schoolId,
        body.teacherProfileId,
      );
    }

    const updated = await this.prisma.classSubject.update({
      where: {
        id: mapping.id,
      },
      data: {
        teacherProfileId: body.teacherProfileId,
      },
      include: {
        subject: true,
        teacherProfile: {
          include: {
            user: {
              select: {
                id: true,
                name: true,
                email: true,
              },
            },
          },
        },
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'class.subject_teacher_assigned',
        targetType: 'ClassSubject',
        targetId: mapping.id,
        metadata: {
          classRoomId,
          subjectId,
          teacherProfileId: body.teacherProfileId,
        },
      },
    });

    return {
      success: true,
      message: 'Subject teacher updated successfully',
      mapping: updated,
    };
  }

  // --------------------------------------------------
  // ACTIVATE OR DEACTIVATE CLASS SUBJECT
  // --------------------------------------------------

  async updateClassSubjectStatus(
    user: JwtUser,
    classRoomId: string,
    subjectId: string,
    body: { isActive: boolean },
  ) {
    const { schoolId } = await this.getClassroom(
      user,
      classRoomId,
    );

    if (typeof body?.isActive !== 'boolean') {
      throw new BadRequestException(
        'isActive must be boolean',
      );
    }

    const mapping = await this.prisma.classSubject.findFirst({
      where: {
        classRoomId,
        subjectId,
        subject: {
          schoolId,
        },
      },
    });

    if (!mapping) {
      throw new NotFoundException(
        'Class subject assignment not found',
      );
    }

    const updated = await this.prisma.classSubject.update({
      where: {
        id: mapping.id,
      },
      data: {
        isActive: body.isActive,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'class.subject_status_updated',
        targetType: 'ClassSubject',
        targetId: mapping.id,
        metadata: {
          isActive: body.isActive,
        },
      },
    });

    return {
      success: true,
      message: 'Class subject status updated',
      mapping: updated,
    };
  }

  // --------------------------------------------------
  // GET ALL ACTIVE TEACHERS FOR DROPDOWN
  // --------------------------------------------------

  async getEligibleTeachers(
    user: JwtUser,
    classRoomId: string,
    subjectId: string,
  ) {
    const { schoolId } = await this.getClassroom(
      user,
      classRoomId,
    );

    // Validate the subject belongs to the same school.
    const subject = await this.prisma.subject.findFirst({
      where: {
        id: subjectId,
        schoolId,
        isActive: true,
      },
      select: {
        id: true,
      },
    });

    if (!subject) {
      throw new NotFoundException(
        'Subject not found or inactive',
      );
    }

    // Return all active teachers in this school.
    // Do not filter using legacy classRoomIds or subjects arrays.
    const teachers = await this.prisma.teacherProfile.findMany({
      where: {
        schoolId,
        status: 'ACTIVE',
        user: {
          is: {
            schoolId,
            role: 'TEACHER',
            status: 'ACTIVE',
          },
        },
      },
      include: {
        user: {
          select: {
            id: true,
            name: true,
            email: true,
          },
        },
      },
      orderBy: {
        createdAt: 'desc',
      },
    });

    return teachers.map((teacher) => ({
      id: teacher.id,
      teacherProfileId: teacher.id,
      teacherId: teacher.userId,
      userId: teacher.userId,
      name: teacher.user.name,
      email: teacher.user.email,
      employeeNo: teacher.employeeNo,
    }));
  }
}
