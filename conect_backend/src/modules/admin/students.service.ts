
import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import * as bcrypt from 'bcrypt';
import { randomBytes } from 'crypto';

@Injectable()
export class StudentsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private async validateClassRoom(
    schoolId: string,
    classRoomId?: string | null,
  ) {
    if (!classRoomId) return;

    const classRoom = await this.prisma.classRoom.findFirst({
      where: {
        id: classRoomId,
        schoolId,
      },
      select: { id: true },
    });

    if (!classRoom) {
      throw new BadRequestException(
        'Selected class or section does not belong to this institution',
      );
    }
  }

  async list(
    user: JwtUser,
    opts: {
      search?: string;
      classRoomId?: string;
      status?: string;
      page: number;
      limit: number;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const page = Math.max(1, Number(opts.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(opts.limit) || 20));

    const where: any = { schoolId };

    if (opts.status) {
      where.status = opts.status;
    }

    if (opts.classRoomId) {
      where.classRoomId = opts.classRoomId;
    }

    if (opts.search?.trim()) {
      const search = opts.search.trim();

      where.OR = [
        {
          admissionNo: {
            contains: search,
            mode: 'insensitive',
          },
        },
        {
          user: {
            name: {
              contains: search,
              mode: 'insensitive',
            },
          },
        },
        {
          user: {
            email: {
              contains: search,
              mode: 'insensitive',
            },
          },
        },
      ];
    }

    const [items, total] = await Promise.all([
      this.prisma.studentProfile.findMany({
        where,
        include: {
          user: true,
          classRoom: true,
        },
        orderBy: {
          createdAt: 'desc',
        },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.studentProfile.count({ where }),
    ]);

    return {
      total,
      page,
      limit,
      items: items.map((s) => ({
        id: s.id,
        userId: s.userId,
        name: s.user.name,
        email: s.user.email,
        avatarUrl: s.user.avatarUrl,
        admissionNo: s.admissionNo,
        rollNo: s.rollNo,
        classRoomId: s.classRoomId,
        classRoom: s.classRoom
          ? `${s.classRoom.name}-${s.classRoom.section}`
          : null,
        status: s.status,
      })),
    };
  }

  async detail(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const student = await this.prisma.studentProfile.findFirst({
      where: {
        id,
        schoolId,
      },
      include: {
        user: true,
        classRoom: true,
      },
    });

    if (!student) {
      throw new NotFoundException('Student not found');
    }

    return student;
  }

  async create(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const email = body.email?.toString().trim().toLowerCase();
    const name = body.name?.toString().trim();
    const admissionNo = body.admissionNo?.toString().trim();
    const guardianEmail = body.guardianEmail?.toString().trim().toLowerCase() || null;

    if (!email) {
      throw new BadRequestException('Email required');
    }

    if (!name) {
      throw new BadRequestException('Student name required');
    }

    if (!admissionNo) {
      throw new BadRequestException('Admission number required');
    }

    const existing = await this.prisma.user.findUnique({
      where: { email },
    });

    if (existing) {
      throw new ConflictException('Email already registered');
    }

    if (guardianEmail && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(guardianEmail)) {
      throw new BadRequestException('Enter a valid guardian email address');
    }

    if (guardianEmail && guardianEmail === email) {
      throw new BadRequestException(
        'Guardian email must be different from the student email',
      );
    }

    const guardianAccount = guardianEmail
      ? await this.prisma.user.findFirst({
          where: {
            email: { equals: guardianEmail, mode: 'insensitive' },
          },
          select: { id: true, email: true, role: true, schoolId: true },
        })
      : null;

    if (
      guardianAccount &&
      (guardianAccount.role !== 'PARENT' || guardianAccount.schoolId !== schoolId)
    ) {
      throw new ConflictException(
        'Guardian email is already used by a different account or school',
      );
    }

    const existingAdmission = await this.prisma.studentProfile.findFirst({
      where: {
        schoolId,
        admissionNo,
      },
    });

    if (existingAdmission) {
      throw new ConflictException(
        'Admission number already exists in this institution',
      );
    }

    await this.validateClassRoom(schoolId, body.classRoomId);

    const hashed = await bcrypt.hash(
      body.password || 'Welcome@123',
      10,
    );
    const generatedParentPasswordHash = guardianEmail && !guardianAccount
      ? await bcrypt.hash(randomBytes(32).toString('hex'), 10)
      : null;

    return this.prisma.$transaction(async (tx) => {
      const createdUser = await tx.user.create({
        data: {
          email,
          password: hashed,
          name,
          role: 'STUDENT',
          schoolId,
        },
      });

      let parentAccount = guardianAccount;
      if (guardianEmail) {
        parentAccount ??= await tx.user.create({
          data: {
            email: guardianEmail,
            password: generatedParentPasswordHash!,
            name: body.guardianName?.toString().trim() || 'Parent',
            role: 'PARENT',
            schoolId,
          },
          select: { id: true, email: true, role: true, schoolId: true },
        });

        await tx.parentChild.upsert({
          where: {
            parentId_childId: {
              parentId: parentAccount.id,
              childId: createdUser.id,
            },
          },
          create: {
            parentId: parentAccount.id,
            childId: createdUser.id,
          },
          update: {},
        });
      }
      const profile = await tx.studentProfile.create({
        data: {
          schoolId,
          userId: createdUser.id,
          admissionNo,
          rollNo: body.rollNo ?? null,
          classRoomId: body.classRoomId || null,
          dob: body.dob ? new Date(body.dob) : null,
          gender: body.gender ?? null,
          bloodGroup: body.bloodGroup ?? null,
          address: body.address ?? null,
          guardianName: body.guardianName ?? null,
          guardianPhone: body.guardianPhone ?? null,
          guardianEmail: body.guardianEmail ?? null,
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'student.created',
          targetType: 'StudentProfile',
          targetId: profile.id,
          metadata: {
            name: createdUser.name,
            email: createdUser.email,
            classRoomId: profile.classRoomId,
          },
        },
      });

      return {
        id: profile.id,
        userId: createdUser.id,
        parentEmail: parentAccount?.email ?? null,
        parentAccountCreated: Boolean(parentAccount && !guardianAccount),
      };
    });
  }


  async createClass(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const name = body.name?.toString().trim();
    const section = body.section?.toString().trim();
    const academicYear = body.academicYear?.toString().trim() || '2026-2027';

    if (!name || !section) {
      throw new BadRequestException('Class name and section are required');
    }

    if (body.capacity !== undefined && body.capacity !== null) {
      const capacity = Number(body.capacity);
      if (!Number.isInteger(capacity) || capacity < 1) {
        throw new BadRequestException('Capacity must be a positive integer');
      }
    }

    if (body.classTeacherId) {
      await this.validateClassTeacher(schoolId, body.classTeacherId);
    }

    return this.prisma.classRoom.create({
      data: {
        schoolId,
        name,
        section,
        academicYear,
        capacity: body.capacity != null ? Number(body.capacity) : null,
        classTeacherId: body.classTeacherId || null,
      },
      include: {
        classTeacher: {
          select: { id: true, name: true, email: true },
        },
        _count: {
          select: { students: true },
        },
      },
    });
  }

  async updateClass(user: JwtUser, id: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const existing = await this.prisma.classRoom.findFirst({
      where: { id, schoolId },
    });

    if (!existing) {
      throw new NotFoundException('Class or section not found');
    }

    if (body.classTeacherId !== undefined && body.classTeacherId) {
      await this.validateClassTeacher(schoolId, body.classTeacherId);
    }

    if (body.capacity !== undefined && body.capacity !== null) {
      const capacity = Number(body.capacity);
      if (!Number.isInteger(capacity) || capacity < 1) {
        throw new BadRequestException('Capacity must be a positive integer');
      }
    }

    return this.prisma.classRoom.update({
      where: { id },
      data: {
        ...(body.name !== undefined && {
          name: body.name.toString().trim(),
        }),
        ...(body.section !== undefined && {
          section: body.section.toString().trim(),
        }),
        ...(body.academicYear !== undefined && {
          academicYear: body.academicYear.toString().trim(),
        }),
        ...(body.capacity !== undefined && {
          capacity: body.capacity === null ? null : Number(body.capacity),
        }),
        ...(body.classTeacherId !== undefined && {
          classTeacherId: body.classTeacherId || null,
        }),
      },
      include: {
        classTeacher: {
          select: { id: true, name: true, email: true },
        },
        _count: {
          select: { students: true },
        },
      },
    });
  }

  async deleteClass(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const classRoom = await this.prisma.classRoom.findFirst({
      where: { id, schoolId },
      include: {
        _count: {
          select: { students: true },
        },
      },
    });

    if (!classRoom) {
      throw new NotFoundException('Class or section not found');
    }

    if (classRoom._count.students > 0) {
      throw new ConflictException(
        'Cannot delete this class because students are assigned to it. Move or unassign students first.',
      );
    }

    return this.prisma.classRoom.delete({
      where: { id },
    });
  }

  private async validateClassTeacher(schoolId: string, userId: string) {
    const teacher = await this.prisma.teacherProfile.findFirst({
      where: {
        schoolId,
        userId,
        status: 'ACTIVE',
      },
    });

    if (!teacher) {
      throw new BadRequestException(
        'Selected class teacher is not an active teacher in this institution',
      );
    }
  }


  async update(user: JwtUser, id: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const student = await this.prisma.studentProfile.findFirst({
      where: {
        id,
        schoolId,
      },
    });

    if (!student) {
      throw new NotFoundException('Student not found');
    }

    if (body.classRoomId !== undefined) {
      await this.validateClassRoom(
        schoolId,
        body.classRoomId || null,
      );
    }

    if (body.admissionNo) {
      const duplicateAdmission =
        await this.prisma.studentProfile.findFirst({
          where: {
            schoolId,
            admissionNo: body.admissionNo.toString().trim(),
            id: { not: id },
          },
        });

      if (duplicateAdmission) {
        throw new ConflictException(
          'Admission number already exists in this institution',
        );
      }
    }

    return this.prisma.$transaction(async (tx) => {
      if (body.name !== undefined || body.avatarUrl !== undefined) {
        await tx.user.update({
          where: {
            id: student.userId,
          },
          data: {
            ...(body.name !== undefined && {
              name: body.name,
            }),
            ...(body.avatarUrl !== undefined && {
              avatarUrl: body.avatarUrl,
            }),
          },
        });
      }

      const updated = await tx.studentProfile.update({
        where: { id },
        data: {
          ...(body.admissionNo !== undefined && {
            admissionNo: body.admissionNo.toString().trim(),
          }),
          ...(body.rollNo !== undefined && {
            rollNo: body.rollNo,
          }),
          ...(body.classRoomId !== undefined && {
            classRoomId: body.classRoomId || null,
          }),
          ...(body.dob !== undefined && {
            dob: body.dob ? new Date(body.dob) : null,
          }),
          ...(body.gender !== undefined && {
            gender: body.gender,
          }),
          ...(body.bloodGroup !== undefined && {
            bloodGroup: body.bloodGroup,
          }),
          ...(body.address !== undefined && {
            address: body.address,
          }),
          ...(body.guardianName !== undefined && {
            guardianName: body.guardianName,
          }),
          ...(body.guardianPhone !== undefined && {
            guardianPhone: body.guardianPhone,
          }),
          ...(body.guardianEmail !== undefined && {
            guardianEmail: body.guardianEmail,
          }),
          ...(body.status !== undefined && {
            status: body.status,
          }),
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'student.updated',
          targetType: 'StudentProfile',
          targetId: id,
          metadata: {
            classRoomId: updated.classRoomId,
          },
        },
      });

      return updated;
    });
  }

  async archive(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const student = await this.prisma.studentProfile.findFirst({
      where: {
        id,
        schoolId,
      },
    });

    if (!student) {
      throw new NotFoundException('Student not found');
    }

    return this.prisma.studentProfile.update({
      where: { id },
      data: {
        status: 'INACTIVE',
      },
    });
  }

  async classes(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    return this.prisma.classRoom.findMany({
      where: { schoolId },
      orderBy: [
        { name: 'asc' },
        { section: 'asc' },
      ],
      include: {
        _count: {
          select: {
            students: true,
          },
        },
      },
    });
  }
}
