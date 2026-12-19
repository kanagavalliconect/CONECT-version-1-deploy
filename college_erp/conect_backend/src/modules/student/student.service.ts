import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { StudentStatus } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import * as fs from 'fs';
import { CreateLoginDto } from './dto/create-login.dto';
import { ResetPasswordDto } from './dto/reset-password.dto';

@Injectable()
export class StudentService {
  constructor(private prisma: PrismaService) {}

  // ════════════════════════════════════════════════════════════
  // HELPERS
  // ════════════════════════════════════════════════════════════

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId)
      throw new ForbiddenException('No college context on token');
    if (
      user.role !== 'SUPER_ADMIN' &&
      override &&
      override !== user.collegeId
    ) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private assertStudentBelongsToCollege(
    studentCollegeId: string,
    userCollegeId: string,
  ) {
    if (studentCollegeId !== userCollegeId) {
      throw new ForbiddenException('Student not in your college');
    }
  }

  /**
   * Resolve department/course foreign keys from either explicit ids or the
   * human-readable names (the Add/Edit forms pick from the academic catalog but
   * send names). Returns the catalog ids so the Student row keeps a true link
   * while still storing the name snapshot.
   */
  private async resolveDeptCourse(
    collegeId: string,
    departmentName?: string | null,
    courseName?: string | null,
    departmentIdIn?: string | null,
    courseIdIn?: string | null,
  ): Promise<{ departmentId: string | null; courseId: string | null }> {
    let departmentId = departmentIdIn ?? null;
    if (!departmentId && departmentName) {
      const dept = await this.prisma.department.findFirst({
        where: { collegeId, name: departmentName },
      });
      if (dept) departmentId = dept.id;
    }

    let courseId = courseIdIn ?? null;
    if (!courseId && courseName) {
      const course = await this.prisma.course.findFirst({
        where: {
          collegeId,
          name: courseName,
          ...(departmentId ? { departmentId } : {}),
        },
      });
      if (course) courseId = course.id;
    }

    return { departmentId, courseId };
  }

  // ════════════════════════════════════════════════════════════
  // LIST STUDENTS
  // ════════════════════════════════════════════════════════════

  async list(
    user: JwtUser,
    query?: {
      status?: string;
      department?: string;
      course?: string;
      semester?: number;
      search?: string;
      overrideCollegeId?: string;
      page?: number;
      take?: number;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);

    const page = Math.max(query?.page ?? 1, 1);
    const take = Math.min(Math.max(query?.take ?? 20, 1), 500);
    const skip = (page - 1) * take;

    const where: any = { collegeId };
    if (query?.status) where.status = query.status;
    if (query?.department) where.department = query.department;
    if (query?.course) where.course = query.course;
    if (
      query?.semester !== undefined &&
      query?.semester !== null &&
      String(query.semester).trim() !== ''
    ) {
      const sem = Number(query.semester);
      if (!Number.isNaN(sem)) where.semester = sem;
    }
    if (query?.search) {
      where.OR = [
        { name: { contains: query.search, mode: 'insensitive' } },
        { studentId: { contains: query.search, mode: 'insensitive' } },
        { admissionNo: { contains: query.search, mode: 'insensitive' } },
        { rollNumber: { contains: query.search, mode: 'insensitive' } },
        { email: { contains: query.search, mode: 'insensitive' } },
      ];
    }

    const [students, total] = await Promise.all([
      this.prisma.student.findMany({
        where,
        include: {
          user: { select: { id: true, email: true, role: true } },
          _count: {
            select: { enrollments: true, attendances: true, fees: true },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take,
      }),
      this.prisma.student.count({ where }),
    ]);

    const totalPages = Math.ceil(total / take);

    return {
      data: students.map((s) => ({
        id: s.id,
        studentId: s.studentId,
        admissionNo: s.admissionNo,
        name: s.name,
        email: s.email,
        phone: s.phone,
        dateOfBirth: s.dateOfBirth?.toISOString() ?? null,
        gender: s.gender,
        bloodGroup: s.bloodGroup,
        department: s.department,
        departmentId: s.departmentId,
        course: s.course,
        courseId: s.courseId,
        semester: s.semester,
        rollNumber: s.rollNumber,
        admissionDate: s.admissionDate?.toISOString() ?? null,
        status: s.status,
        address: s.address,
        parentName: s.parentName,
        parentPhone: s.parentPhone,
        parentEmail: s.parentEmail,
        parentOccupation: s.parentOccupation,
        emergencyContact: s.emergencyContact,
        photoUrl: s.photoUrl,
        aadharNumber: s.aadharNumber,
        previousSchool: s.previousSchool,
        percentage: s.percentage,
        hasUserAccount: !!s.user,
        user: s.user
          ? { id: s.user.id, email: s.user.email, role: s.user.role }
          : null,
        counts: {
          enrollments: s._count.enrollments,
          attendances: s._count.attendances,
          fees: s._count.fees,
        },
        createdAt: s.createdAt.toISOString(),
        updatedAt: s.updatedAt.toISOString(),
      })),
      meta: {
        total,
        page,
        take,
        totalPages,
        hasNext: page < totalPages,
        hasPrev: page > 1,
      },
    };
  }

  // ════════════════════════════════════════════════════════════
  // GET ONE STUDENT
  // ════════════════════════════════════════════════════════════

  async getOne(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({
      where: { id },
      include: {
        user: { select: { id: true, email: true, role: true } },
        enrollments: {
          include: { course: true, semester: true },
        },
        attendances: {
          orderBy: { date: 'desc' },
          take: 30,
        },
        fees: {
          orderBy: { createdAt: 'desc' },
          take: 20,
        },
        _count: {
          select: { enrollments: true, attendances: true, fees: true },
        },
      },
    });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    // Per-year source of truth: derive the current semester from the latest
    // active enrollment, falling back to the denormalized cache.
    const currentSemester = await this.deriveSemesterNumber(student.id);

    return {
      id: student.id,
      studentId: student.studentId,
      admissionNo: student.admissionNo,
      name: student.name,
      email: student.email,
      phone: student.phone,
      dateOfBirth: student.dateOfBirth?.toISOString() ?? null,
      gender: student.gender,
      bloodGroup: student.bloodGroup,
      department: student.department,
      departmentId: student.departmentId,
      course: student.course,
      courseId: student.courseId,
      semester: currentSemester ?? student.semester,
      enrollmentSemester: currentSemester,
      rollNumber: student.rollNumber,
      admissionDate: student.admissionDate?.toISOString() ?? null,
      status: student.status,
      address: student.address,
      parentName: student.parentName,
      parentPhone: student.parentPhone,
      parentEmail: student.parentEmail,
      parentOccupation: student.parentOccupation,
      emergencyContact: student.emergencyContact,
      photoUrl: student.photoUrl,
      aadharNumber: student.aadharNumber,
      previousSchool: student.previousSchool,
      percentage: student.percentage,
      hasUserAccount: !!student.user,
      user: student.user
        ? {
            id: student.user.id,
            email: student.user.email,
            role: student.user.role,
          }
        : null,
      enrollments: student.enrollments.map((e) => ({
        id: e.id,
        courseId: e.courseId,
        courseName: e.course?.name,
        courseCode: e.course?.code,
        semesterId: e.semesterId,
        semesterName: e.semester?.name,
        semesterNumber: e.semester?.semesterNumber,
        academicYear: e.academicYear,
        enrollmentDate: e.enrollmentDate.toISOString(),
        isActive: e.isActive,
      })),
      recentAttendances: student.attendances.map((a) => ({
        id: a.id,
        date: a.date.toISOString(),
        status: a.status,
        checkIn: a.checkIn?.toISOString() ?? null,
        checkOut: a.checkOut?.toISOString() ?? null,
      })),
      recentFees: student.fees.map((f) => ({
        id: f.id,
        feeType: f.feeType,
        academicYear: f.academicYear,
        semester: f.semester,
        amount: f.amount,
        paidAmount: f.paidAmount,
        dueDate: f.dueDate.toISOString(),
        status: f.status,
        paymentRef: f.paymentRef,
      })),
      counts: {
        enrollments: student._count.enrollments,
        attendances: student._count.attendances,
        fees: student._count.fees,
      },
      createdAt: student.createdAt.toISOString(),
      updatedAt: student.updatedAt.toISOString(),
    };
  }

  // ════════════════════════════════════════════════════════════
  // CREATE STUDENT
  // ════════════════════════════════════════════════════════════

  async create(user: JwtUser, dto: any) {
    const collegeId = this.resolveCollege(user);

    const existing = await this.prisma.student.findUnique({
      where: { collegeId_studentId: { collegeId, studentId: dto.studentId } },
    });
    if (existing) {
      throw new ConflictException(
        `Student ID "${dto.studentId}" already exists`,
      );
    }

    const existingAdmission = await this.prisma.student.findUnique({
      where: { collegeId_admissionNo: { collegeId, admissionNo: dto.admissionNo } },
    });
    if (existingAdmission) {
      throw new ConflictException(
        `Admission No "${dto.admissionNo}" already exists`,
      );
    }

    // Resolve catalog foreign keys from either explicit ids or the names the
    // Add form sends. A missing/invalid name simply leaves the FK null rather
    // than failing the whole registration (the name snapshot is still stored).
    const { departmentId, courseId } = await this.resolveDeptCourse(
      collegeId,
      dto.department,
      dto.course,
      dto.departmentId,
      dto.courseId,
    );

    let userId: string | undefined;

    const result = await this.prisma.$transaction(async (tx) => {
      const student = await tx.student.create({
        data: {
          studentId: dto.studentId,
          collegeId,
          admissionNo: dto.admissionNo,
          name: dto.name,
          email: dto.email,
          phone: dto.phone,
          dateOfBirth: dto.dateOfBirth ? new Date(dto.dateOfBirth) : null,
          gender: dto.gender,
          bloodGroup: dto.bloodGroup,
          department: dto.department,
          departmentId,
          course: dto.course,
          courseId,
          semester: dto.semester ?? 1,
          rollNumber: dto.rollNumber,
          admissionDate: dto.admissionDate ? new Date(dto.admissionDate) : null,
          status: dto.status ?? 'ACTIVE',
          address: dto.address,
          parentName: dto.parentName,
          parentPhone: dto.parentPhone,
          parentEmail: dto.parentEmail,
          parentOccupation: dto.parentOccupation,
          emergencyContact: dto.emergencyContact,
          photoUrl: dto.photoUrl,
          aadharNumber: dto.aadharNumber,
          previousSchool: dto.previousSchool,
          percentage: dto.percentage,
        },
      });

      if (dto.createUserAccount && dto.email && dto.userPassword) {
        const existingUser = await tx.user.findUnique({
          where: { email: dto.email },
        });
        if (existingUser) {
          throw new ConflictException(
            `User with email "${dto.email}" already exists`,
          );
        }
        const hashed = await bcrypt.hash(dto.userPassword, 10);
        const createdUser = await tx.user.create({
          data: {
            email: dto.email,
            password: hashed,
            name: dto.name,
            role: 'COLLEGE_STUDENT',
            collegeId,
          },
        });
        userId = createdUser.id;

        await tx.student.update({
          where: { id: student.id },
          data: { userId: createdUser.id },
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'student.created',
          targetType: 'Student',
          targetId: student.id,
          metadata: {
            studentId: student.studentId,
            admissionNo: student.admissionNo,
            name: student.name,
            course: student.course,
            department: student.department,
            collegeId,
            createdUserId: userId,
          },
        },
      });

      return student;
    });

    return {
      id: result.id,
      studentId: result.studentId,
      admissionNo: result.admissionNo,
      name: result.name,
      email: result.email,
      phone: result.phone,
      department: result.department,
      course: result.course,
      semester: result.semester,
      status: result.status,
      hasUserAccount: !!userId,
      message: 'Student created successfully',
    };
  }

  // ════════════════════════════════════════════════════════════
  // UPDATE STUDENT
  // ════════════════════════════════════════════════════════════

  async update(
    user: JwtUser,
    id: string,
    dto: any,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({ where: { id } });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    if (dto.studentId && dto.studentId !== student.studentId) {
      const existing = await this.prisma.student.findUnique({
        where: { collegeId_studentId: { collegeId, studentId: dto.studentId } },
      });
      if (existing) {
        throw new ConflictException(
          `Student ID "${dto.studentId}" already exists`,
        );
      }
    }

    if (dto.admissionNo && dto.admissionNo !== student.admissionNo) {
      const existing = await this.prisma.student.findUnique({
        where: { collegeId_admissionNo: { collegeId, admissionNo: dto.admissionNo } },
      });
      if (existing) {
        throw new ConflictException(
          `Admission No "${dto.admissionNo}" already exists`,
        );
      }
    }

    const updateData: any = {};
    if (dto.studentId !== undefined) updateData.studentId = dto.studentId;
    if (dto.admissionNo !== undefined) updateData.admissionNo = dto.admissionNo;
    if (dto.name !== undefined) updateData.name = dto.name;
    if (dto.email !== undefined) updateData.email = dto.email;
    if (dto.phone !== undefined) updateData.phone = dto.phone;
    if (dto.dateOfBirth !== undefined)
      updateData.dateOfBirth = dto.dateOfBirth
        ? new Date(dto.dateOfBirth)
        : null;
    if (dto.gender !== undefined) updateData.gender = dto.gender;
    if (dto.bloodGroup !== undefined) updateData.bloodGroup = dto.bloodGroup;
    if (dto.department !== undefined) updateData.department = dto.department;
    if (dto.course !== undefined) updateData.course = dto.course;
    if (dto.semester !== undefined) updateData.semester = dto.semester;

    // Keep catalog foreign keys in sync whenever the department/course changes.
    // Resolve from the effective values (incoming dto value, or the stored one)
    // so a partial update (only department, or only course) still resolves both.
    if (
      dto.department !== undefined ||
      dto.course !== undefined ||
      dto.departmentId !== undefined ||
      dto.courseId !== undefined
    ) {
      const resolved = await this.resolveDeptCourse(
        collegeId,
        dto.department !== undefined ? dto.department : student.department,
        dto.course !== undefined ? dto.course : student.course,
        dto.departmentId,
        dto.courseId,
      );
      updateData.departmentId = resolved.departmentId;
      updateData.courseId = resolved.courseId;
    }
    if (dto.rollNumber !== undefined) updateData.rollNumber = dto.rollNumber;
    if (dto.admissionDate !== undefined)
      updateData.admissionDate = dto.admissionDate
        ? new Date(dto.admissionDate)
        : null;
    if (dto.status !== undefined) updateData.status = dto.status;
    if (dto.address !== undefined) updateData.address = dto.address;
    if (dto.parentName !== undefined) updateData.parentName = dto.parentName;
    if (dto.parentPhone !== undefined) updateData.parentPhone = dto.parentPhone;
    if (dto.parentEmail !== undefined) updateData.parentEmail = dto.parentEmail;
    if (dto.parentOccupation !== undefined)
      updateData.parentOccupation = dto.parentOccupation;
    if (dto.emergencyContact !== undefined)
      updateData.emergencyContact = dto.emergencyContact;
    if (dto.photoUrl !== undefined) updateData.photoUrl = dto.photoUrl;
    if (dto.aadharNumber !== undefined)
      updateData.aadharNumber = dto.aadharNumber;
    if (dto.previousSchool !== undefined)
      updateData.previousSchool = dto.previousSchool;
    if (dto.percentage !== undefined) updateData.percentage = dto.percentage;

    const updated = await this.prisma.student.update({
      where: { id },
      data: updateData,
      include: { user: { select: { id: true, email: true, role: true } } },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.updated',
        targetType: 'Student',
        targetId: id,
        metadata: {
          studentId: student.studentId,
          updatedFields: Object.keys(updateData),
          collegeId,
        },
      },
    });

    return {
      id: updated.id,
      studentId: updated.studentId,
      admissionNo: updated.admissionNo,
      name: updated.name,
      email: updated.email,
      phone: updated.phone,
      department: updated.department,
      course: updated.course,
      semester: updated.semester,
      status: updated.status,
      hasUserAccount: !!updated.user,
      message: 'Student updated successfully',
    };
  }

  // ════════════════════════════════════════════════════════════
  // DELETE STUDENT
  // ════════════════════════════════════════════════════════════

  async remove(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({
      where: { id },
      select: {
        id: true,
        collegeId: true,
        userId: true,
        studentId: true,
        name: true,
      },
    });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    await this.prisma.$transaction(async (tx) => {
      // Enrollments, attendances and fees cascade automatically (FK onDelete:
      // Cascade). Remove dependent game rows for the linked login first so the
      // User account can be deleted without hitting a Restrict constraint.
      if (student.userId) {
        await tx.gameScore.deleteMany({ where: { userId: student.userId } });
        // Clean up the FK-free social graph so no dangling rows remain.
        await tx.follow.deleteMany({
          where: {
            OR: [
              { followerId: student.userId },
              { followingId: student.userId },
            ],
          },
        });
        await tx.feedClap.deleteMany({ where: { userId: student.userId } });
        await tx.feedRepost.deleteMany({ where: { userId: student.userId } });
        await tx.feedComment.deleteMany({ where: { userId: student.userId } });
      }

      await tx.student.delete({ where: { id } });

      // Remove the login account so no orphaned credentials remain.
      if (student.userId) {
        await tx.user.delete({ where: { id: student.userId } });
      }
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.deleted',
        targetType: 'Student',
        targetId: id,
        metadata: {
          studentId: student.studentId,
          name: student.name,
          collegeId,
        },
      },
    });

    return { message: 'Student deleted successfully' };
  }

  // ════════════════════════════════════════════════════════════
  // STUDENT STATS
  // ════════════════════════════════════════════════════════════

  async stats(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const [
      total,
      active,
      onLeave,
      suspended,
      graduated,
      droppedOut,
      terminated,
    ] = await Promise.all([
      this.prisma.student.count({ where: { collegeId } }),
      this.prisma.student.count({ where: { collegeId, status: 'ACTIVE' } }),
      this.prisma.student.count({ where: { collegeId, status: 'ON_LEAVE' } }),
      this.prisma.student.count({ where: { collegeId, status: 'SUSPENDED' } }),
      this.prisma.student.count({ where: { collegeId, status: 'GRADUATED' } }),
      this.prisma.student.count({
        where: { collegeId, status: 'DROPPED_OUT' },
      }),
      this.prisma.student.count({ where: { collegeId, status: 'TERMINATED' } }),
    ]);

    return {
      total,
      active,
      onLeave,
      suspended,
      graduated,
      droppedOut,
      terminated,
    };
  }

  // ════════════════════════════════════════════════════════════
  // CREATE LOGIN (for a student created without an account)
  // ════════════════════════════════════════════════════════════

  async createLogin(
    user: JwtUser,
    id: string,
    dto: CreateLoginDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({ where: { id } });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    if (student.userId) {
      throw new ConflictException('This student already has a login account');
    }

    const email = dto.email.trim().toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) {
      throw new ConflictException(`Email "${dto.email}" is already registered`);
    }

    const hashed = await bcrypt.hash(dto.password, 10);

    const result = await this.prisma.$transaction(async (tx) => {
      const createdUser = await tx.user.create({
        data: {
          email,
          password: hashed,
          name: student.name,
          role: 'COLLEGE_STUDENT',
          collegeId: student.collegeId,
        },
      });
      await tx.student.update({
        where: { id },
        data: { userId: createdUser.id },
      });
      return createdUser;
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.login_created',
        targetType: 'Student',
        targetId: id,
        metadata: {
          studentId: student.studentId,
          admissionNo: student.admissionNo,
          email,
          collegeId,
        },
      },
    });

    return {
      id: result.id,
      studentId: id,
      email,
      message: 'Login account created successfully',
    };
  }

  // ════════════════════════════════════════════════════════════
  // CREATE PARENT LOGIN (linked to a student via User.parentOf)
  // ════════════════════════════════════════════════════════════

  async createParentLogin(
    user: JwtUser,
    id: string,
    dto: CreateLoginDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({ where: { id } });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    const existingParent = await this.prisma.user.findFirst({
      where: { parentOf: id },
      select: { id: true },
    });
    if (existingParent) {
      throw new ConflictException('This student already has a parent login');
    }

    const email = dto.email.trim().toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) {
      throw new ConflictException(`Email "${dto.email}" is already registered`);
    }

    const hashed = await bcrypt.hash(dto.password, 10);

    const result = await this.prisma.$transaction(async (tx) => {
      const createdUser = await tx.user.create({
        data: {
          email,
          password: hashed,
          name: student.parentName || 'Parent',
          role: 'PARENT',
          parentOf: id,
          collegeId: student.collegeId,
        },
      });
      await tx.student.update({
        where: { id },
        data: { parentEmail: email },
      });
      return createdUser;
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.parent_login_created',
        targetType: 'Student',
        targetId: id,
        metadata: {
          studentId: student.studentId,
          admissionNo: student.admissionNo,
          email,
          collegeId,
        },
      },
    });

    return {
      id: result.id,
      studentId: id,
      email,
      message: 'Parent login created successfully',
    };
  }

  // ════════════════════════════════════════════════════════════
  // RESET PASSWORD (student that already has a login)
  // ════════════════════════════════════════════════════════════

  async resetPassword(
    user: JwtUser,
    id: string,
    dto: ResetPasswordDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({ where: { id } });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    if (!student.userId) {
      throw new ConflictException(
        'This student has no login account. Create a login first.',
      );
    }

    const hashed = await bcrypt.hash(dto.password, 10);
    await this.prisma.user.update({
      where: { id: student.userId },
      data: { password: hashed, refreshToken: null },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.password_reset',
        targetType: 'Student',
        targetId: id,
        metadata: {
          studentId: student.studentId,
          admissionNo: student.admissionNo,
          collegeId,
        },
      },
    });

    return { studentId: id, message: 'Password reset successfully' };
  }

  // ════════════════════════════════════════════════════════════
  // ENROLLMENT (per-year source of truth)
  // ════════════════════════════════════════════════════════════

  /**
   * Latest ACTIVE enrollment for a student (most recent academic year, then
   * most recent enrollment date). This is the per-year source of truth.
   */
  private async latestEnrollment(studentId: string) {
    return this.prisma.studentEnrollment.findFirst({
      where: { studentId, isActive: true },
      include: { semester: true },
      orderBy: [{ academicYear: 'desc' }, { enrollmentDate: 'desc' }],
    });
  }

  /**
   * Derive the current semester number from the latest active enrollment
   * (semester.semesterNumber, falling back to the offering's yearOfStudy).
   * Returns null when the student has no active enrollment.
   */
  private async deriveSemesterNumber(studentId: string): Promise<number | null> {
    const enrollment = await this.latestEnrollment(studentId);
    if (!enrollment) return null;
    if (enrollment.semester?.semesterNumber != null) {
      return enrollment.semester.semesterNumber;
    }
    if (enrollment.semester?.courseOfferingId) {
      const offering = await this.prisma.courseOffering.findUnique({
        where: { id: enrollment.semester.courseOfferingId },
        select: { yearOfStudy: true },
      });
      if (offering) return offering.yearOfStudy;
    }
    return null;
  }

  /**
   * Keep the denormalized `Student.semester` cache aligned with the latest
   * active enrollment. Safe to call repeatedly; only writes when it changes.
   */
  async syncSemesterCache(studentId: string): Promise<number | null> {
    const derived = await this.deriveSemesterNumber(studentId);
    if (derived != null) {
      await this.prisma.student.update({
        where: { id: studentId },
        data: { semester: derived },
      });
    }
    return derived;
  }

  /**
   * Backfill the `Student.semester` cache for every student in a college from
   * their latest active enrollment. Use once after enabling Option B, or to
   * repair drift. Idempotent.
   */
  async backfillSemesterCache(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const students = await this.prisma.student.findMany({
      where: { collegeId },
      select: { id: true },
    });
    let updated = 0;
    for (const s of students) {
      const derived = await this.deriveSemesterNumber(s.id);
      if (derived != null) {
        await this.prisma.student.update({
          where: { id: s.id },
          data: { semester: derived },
        });
        updated++;
      }
    }
    return { total: students.length, updated };
  }

  private async validateEnrollmentRefs(
    collegeId: string,
    courseId?: string,
    semesterId?: string,
    academicYearId?: string,
  ) {
    if (courseId) {
      const course = await this.prisma.course.findFirst({
        where: { id: courseId, collegeId },
      });
      if (!course)
        throw new NotFoundException('Course not found in this college');
    }
    if (semesterId) {
      const semester = await this.prisma.semester.findFirst({
        where: { id: semesterId, collegeId },
      });
      if (!semester)
        throw new NotFoundException('Semester not found in this college');
      if (courseId) {
        const offering = await this.prisma.courseOffering.findUnique({
          where: { id: semester.courseOfferingId },
        });
        if (offering && offering.courseId !== courseId) {
          throw new BadRequestException(
            'Selected semester does not belong to the selected course',
          );
        }
      }
      // Semester must belong to the same academic year as the enrollment.
      if (academicYearId && semester.academicYearId !== academicYearId) {
        throw new BadRequestException(
          'Selected semester does not belong to the selected academic year',
        );
      }
    }
  }

  /**
   * Resolve an academic year label (e.g. "2026-2027") to the canonical
   * AcademicYear.id scoped to the college. Never silently assigns: throws when
   * the label does not map to exactly one academic year for this college.
   */
  private async resolveAcademicYearId(
    collegeId: string,
    academicYearLabel: string,
  ): Promise<string> {
    const year = await this.prisma.academicYear.findFirst({
      where: { collegeId, name: academicYearLabel },
      select: { id: true },
    });
    if (!year) {
      throw new BadRequestException(
        `Academic year "${academicYearLabel}" not found for this college`,
      );
    }
    return year.id;
  }

  async enrollStudent(
    user: JwtUser,
    id: string,
    dto: any,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({ where: { id } });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    if (!dto.academicYear || typeof dto.academicYear !== 'string') {
      throw new BadRequestException('academicYear is required');
    }

    // Canonical FK resolution (no silent assignment).
    const academicYearId = await this.resolveAcademicYearId(
      collegeId,
      dto.academicYear,
    );

    // Derive courseOfferingId from the selected semester (if any).
    let courseOfferingId: string | null = null;
    if (dto.semesterId) {
      const semester = await this.prisma.semester.findFirst({
        where: { id: dto.semesterId, collegeId },
        select: { courseOfferingId: true, academicYearId: true },
      });
      if (!dto.semesterId || !semester) {
        throw new NotFoundException('Semester not found in this college');
      }
      if (semester.academicYearId !== academicYearId) {
        throw new BadRequestException(
          'Selected semester does not belong to the selected academic year',
        );
      }
      courseOfferingId = semester.courseOfferingId;
    }

    await this.validateEnrollmentRefs(
      collegeId,
      dto.courseId,
      dto.semesterId,
      academicYearId,
    );

    // Enforce: no conflicting active enrollment for the same student.
    if (dto.isActive ?? true) {
      const active = await this.prisma.studentEnrollment.findFirst({
        where: { studentId: id, isActive: true },
        select: { id: true, academicYear: true },
      });
      if (active && active.academicYear !== dto.academicYear) {
        throw new ConflictException(
          `Student already has an active enrollment for ${active.academicYear}. Deactivate it first.`,
        );
      }
    }

    const enrollment = await this.prisma.studentEnrollment.upsert({
      where: {
        collegeId_studentId_academicYear: {
          collegeId,
          studentId: id,
          academicYear: dto.academicYear,
        },
      },
      update: {
        academicYearId,
        courseId: dto.courseId ?? null,
        courseOfferingId,
        semesterId: dto.semesterId ?? null,
        isActive: dto.isActive ?? true,
      },
      create: {
        studentId: id,
        collegeId,
        academicYearId,
        courseId: dto.courseId ?? null,
        courseOfferingId,
        semesterId: dto.semesterId ?? null,
        academicYear: dto.academicYear,
        isActive: dto.isActive ?? true,
      },
    });

    // Keep the denormalized cache aligned with the per-year source of truth.
    const currentSemester = await this.syncSemesterCache(id);

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.enrolled',
        targetType: 'Student',
        targetId: id,
        metadata: {
          enrollmentId: enrollment.id,
          academicYear: enrollment.academicYear,
          courseId: enrollment.courseId,
          semesterId: enrollment.semesterId,
          collegeId,
        },
      },
    });

    return {
      id: enrollment.id,
      studentId: id,
      academicYear: enrollment.academicYear,
      courseId: enrollment.courseId,
      semesterId: enrollment.semesterId,
      semester: currentSemester,
      isActive: enrollment.isActive,
      message: 'Student enrolled successfully',
    };
  }

  async listEnrollments(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({ where: { id } });
    if (!student) throw new NotFoundException('Student not found');
    this.assertStudentBelongsToCollege(student.collegeId, collegeId);

    const rows = await this.prisma.studentEnrollment.findMany({
      where: { studentId: id, collegeId },
      include: { course: true, semester: true },
      orderBy: { enrollmentDate: 'desc' },
    });

    return rows.map((e) => ({
      id: e.id,
      courseId: e.courseId,
      courseName: e.course?.name ?? null,
      courseCode: e.course?.code ?? null,
      semesterId: e.semesterId,
      semesterName: e.semester?.name ?? null,
      semesterNumber: e.semester?.semesterNumber ?? null,
      academicYear: e.academicYear,
      enrollmentDate: e.enrollmentDate.toISOString(),
      isActive: e.isActive,
    }));
  }

  async removeEnrollment(
    user: JwtUser,
    id: string,
    enrollmentId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const enrollment = await this.prisma.studentEnrollment.findFirst({
      where: { id: enrollmentId, studentId: id, collegeId },
    });
    if (!enrollment) throw new NotFoundException('Enrollment not found');

    await this.prisma.studentEnrollment.delete({ where: { id: enrollmentId } });

    // Re-derive the cache from the remaining active enrollments.
    const currentSemester = await this.syncSemesterCache(id);

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'student.unenrolled',
        targetType: 'Student',
        targetId: id,
        metadata: { enrollmentId, collegeId },
      },
    });

    return { message: 'Enrollment removed', semester: currentSemester };
  }

  async bulkEnroll(user: JwtUser, dto: any, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    if (!Array.isArray(dto.studentIds) || dto.studentIds.length === 0) {
      throw new BadRequestException('studentIds is required');
    }
    if (!dto.academicYear || typeof dto.academicYear !== 'string') {
      throw new BadRequestException('academicYear is required');
    }

    await this.validateEnrollmentRefs(collegeId, dto.courseId, dto.semesterId);

    let enrolled = 0;
    for (const studentId of dto.studentIds as string[]) {
      const student = await this.prisma.student.findFirst({
        where: { id: studentId, collegeId },
      });
      if (!student) continue;
      await this.prisma.studentEnrollment.upsert({
        where: {
          collegeId_studentId_academicYear: {
            collegeId,
            studentId,
            academicYear: dto.academicYear,
          },
        },
        update: {
          courseId: dto.courseId ?? null,
          semesterId: dto.semesterId ?? null,
          isActive: true,
        },
        create: {
          studentId,
          collegeId,
          courseId: dto.courseId ?? null,
          semesterId: dto.semesterId ?? null,
          academicYear: dto.academicYear,
          isActive: true,
        },
      });
      await this.syncSemesterCache(studentId);
      enrolled++;
    }

    return {
      enrolled,
      requested: (dto.studentIds as string[]).length,
      message: `${enrolled} student(s) enrolled`,
    };
  }

  // ── PROMOTION (year rollover) ────────────────────────────────────────────────
  /**
   * Promote active students from the current academic year into [targetYearId]:
   * creates the target-year course offering + next semester when missing,
   * creates the per-year enrollment, graduates final-year students, and syncs
   * the `Student.semester` cache. Idempotent (safe to re-run).
   */
  async promoteToYear(
    user: JwtUser,
    targetYearId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const target = await this.prisma.academicYear.findFirst({
      where: { id: targetYearId, collegeId },
    });
    if (!target) throw new NotFoundException('Target academic year not found');

    const current = await this.prisma.academicYear.findFirst({
      where: { collegeId, isCurrent: true },
    });
    if (!current) throw new BadRequestException('No current academic year set');
    if (current.id === target.id) {
      throw new BadRequestException('Target year is already the current year');
    }

    const students = await this.prisma.student.findMany({
      where: { collegeId, status: 'ACTIVE' },
      select: { id: true },
    });

    let promoted = 0;
    let graduated = 0;
    let skipped = 0;

    for (const s of students) {
      const latest = await this.latestEnrollment(s.id);
      if (!latest) {
        skipped++;
        continue;
      }
      const currentSem = latest.semester?.semesterNumber ?? 0;
      const offering = latest.semester
        ? await this.prisma.courseOffering.findUnique({
            where: { id: latest.semester.courseOfferingId },
            select: { yearOfStudy: true, courseId: true },
          })
        : null;
      const course = latest.courseId
        ? await this.prisma.course.findUnique({
            where: { id: latest.courseId },
            select: { totalSemesters: true },
          })
        : null;

      // Final year → graduate, no new enrollment.
      if (course && course.totalSemesters > 0 && currentSem + 1 > course.totalSemesters) {
        await this.prisma.student.update({
          where: { id: s.id },
          data: { status: 'GRADUATED' },
        });
        graduated++;
        continue;
      }

      // Find or create the target-year offering (yearOfStudy + 1).
      let targetOffering: { id: string } | null = null;
      if (offering) {
        targetOffering = await this.prisma.courseOffering.findFirst({
          where: {
            collegeId,
            courseId: offering.courseId,
            academicYearId: target.id,
            yearOfStudy: offering.yearOfStudy + 1,
          },
          select: { id: true },
        });
        if (!targetOffering) {
          targetOffering = await this.prisma.courseOffering.create({
            data: {
              collegeId,
              courseId: offering.courseId,
              academicYearId: target.id,
              yearOfStudy: offering.yearOfStudy + 1,
              isActive: true,
            },
            select: { id: true },
          });
          await this.prisma.semester.create({
            data: {
              collegeId,
              courseOfferingId: targetOffering.id,
              academicYearId: target.id,
              name: `sem${currentSem + 1}`,
              semesterNumber: currentSem + 1,
              startDate: target.startDate,
              endDate: target.endDate,
              status: 'ACTIVE',
            },
          });
        }
      }

      // Resolve the target semester (next number) if the offering exists.
      let targetSemesterId: string | null = null;
      if (targetOffering) {
        const sem = await this.prisma.semester.findFirst({
          where: {
            collegeId,
            courseOfferingId: targetOffering.id,
            semesterNumber: currentSem + 1,
          },
          select: { id: true },
        });
        targetSemesterId = sem?.id ?? null;
      }

      await this.prisma.studentEnrollment.upsert({
        where: {
          collegeId_studentId_academicYear: {
            collegeId,
            studentId: s.id,
            academicYear: target.name,
          },
        },
        update: {
          courseId: latest.courseId,
          semesterId: targetSemesterId,
          isActive: true,
        },
        create: {
          studentId: s.id,
          collegeId,
          courseId: latest.courseId,
          semesterId: targetSemesterId,
          academicYear: target.name,
          isActive: true,
        },
      });
      await this.syncSemesterCache(s.id);
      promoted++;
    }

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'students.promoted',
        targetType: 'AcademicYear',
        targetId: target.id,
        metadata: { from: current.name, to: target.name, promoted, graduated, skipped },
      },
    });

    return {
      currentYear: current.name,
      targetYear: target.name,
      promoted,
      graduated,
      skipped,
      message: `${promoted} promoted, ${graduated} graduated, ${skipped} skipped`,
    };
  }

  // ── BULK IMPORT (CSV) ────────────────────────────────────────────────────────
  private parseCsv(text: string): Record<string, string>[] {
    const grid: string[][] = [];
    let field = '';
    let row: string[] = [];
    let inQuotes = false;
    for (let i = 0; i < text.length; i++) {
      const c = text[i];
      if (inQuotes) {
        if (c === '"') {
          if (text[i + 1] === '"') {
            field += '"';
            i++;
          } else inQuotes = false;
        } else field += c;
      } else if (c === '"') inQuotes = true;
      else if (c === ',') {
        row.push(field);
        field = '';
      } else if (c === '\n') {
        row.push(field);
        grid.push(row);
        row = [];
        field = '';
      } else if (c !== '\r') field += c;
    }
    if (field.length > 0 || row.length > 0) {
      row.push(field);
      grid.push(row);
    }
    const nonEmpty = grid.filter((r) => r.some((x) => x.trim() !== ''));
    if (nonEmpty.length === 0) return [];
    const headers = nonEmpty[0].map((h) => h.trim().toLowerCase());
    return nonEmpty.slice(1).map((r) => {
      const obj: Record<string, string> = {};
      headers.forEach((h, i) => (obj[h] = (r[i] ?? '').trim()));
      return obj;
    });
  }

  async bulkImport(
    user: JwtUser,
    file: Express.Multer.File | undefined,
    body: any,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!file) throw new BadRequestException('CSV file is required');

    const departmentId = body.departmentId?.toString();
    const courseId = body.courseId?.toString();
    const academicYearId = body.academicYearId?.toString();
    const semesterId = body.semesterId?.toString();
    const yearOfStudy = parseInt(body.yearOfStudy, 10);
    const duplicateStrategy = (body.duplicateStrategy || 'SKIP').toUpperCase();
    const dryRun = body.dryRun === true || body.dryRun === 'true';

    const contextErrors: string[] = [];
    if (!departmentId) contextErrors.push('Department is required');
    if (!courseId) contextErrors.push('Course is required');
    if (!academicYearId) contextErrors.push('Academic year is required');
    if (!semesterId) contextErrors.push('Semester is required');
    if (isNaN(yearOfStudy)) contextErrors.push('Study year is required');
    if (contextErrors.length) {
      throw new BadRequestException(contextErrors.join(', '));
    }

    const dept = await this.prisma.department.findFirst({
      where: { id: departmentId, collegeId },
      select: { name: true },
    });
    const course = await this.prisma.course.findFirst({
      where: { id: courseId, collegeId },
      select: { name: true },
    });
    const ay = await this.prisma.academicYear.findFirst({
      where: { id: academicYearId, collegeId },
      select: { name: true },
    });
    if (!dept || !course || !ay) {
      throw new BadRequestException(
        'Invalid department / course / academic year',
      );
    }

    // Find or create the course offering for the selected context.
    let offering = await this.prisma.courseOffering.findFirst({
      where: { collegeId, courseId, academicYearId, yearOfStudy },
      select: { id: true },
    });
    if (!offering) {
      if (dryRun) {
        throw new BadRequestException(
          'Course offering does not exist for the selected course / academic year / study year',
        );
      }
      offering = await this.prisma.courseOffering.create({
        data: {
          collegeId,
          courseId,
          academicYearId,
          yearOfStudy,
          isActive: true,
        },
        select: { id: true },
      });
    }

    const semester = await this.prisma.semester.findFirst({
      where: { id: semesterId, collegeId, courseOfferingId: offering.id },
      select: { id: true, semesterNumber: true },
    });
    if (!semester) {
      throw new BadRequestException(
        'Semester does not belong to the selected offering',
      );
    }

    const csv = file.buffer
      ? file.buffer.toString('utf-8')
      : fs.readFileSync(file.path as string, 'utf-8');
    const parsed = this.parseCsv(csv);
    if (parsed.length === 0)
      throw new BadRequestException('CSV has no data rows');
    if (parsed.length > 5000) {
      throw new BadRequestException('CSV exceeds the 5000 row limit');
    }

    const summary = {
      total: parsed.length,
      created: 0,
      updated: 0,
      skipped: 0,
      failed: 0,
      ready: 0,
    };
    const rows: any[] = [];

    for (let i = 0; i < parsed.length; i++) {
      const r = parsed[i];
      const rowNo = i + 2; // +1 header, +1 for 1-based
      const studentId = r['studentid'] ?? '';
      const admissionNo = r['admissionno'] ?? '';
      const name = r['name'] ?? '';
      const email = r['email'] || null;
      const base = { row: rowNo, studentId, admissionNo, name };

      const fail = (msg: string) => {
        summary.failed++;
        rows.push({ ...base, status: 'ERROR', message: msg });
      };

      if (!studentId || !admissionNo || !name) {
        fail('studentId, admissionNo and name are required');
        continue;
      }

      try {
        const existing = await this.prisma.student.findFirst({
          where: {
            collegeId,
            OR: [{ studentId }, { admissionNo }, ...(email ? [{ email }] : [])],
          },
          select: { id: true, studentId: true },
        });

        if (existing) {
          if (duplicateStrategy === 'ERROR') {
            fail(`Duplicate student (${existing.studentId})`);
            continue;
          }
          if (duplicateStrategy === 'SKIP') {
            summary.skipped++;
            rows.push({
              ...base,
              status: 'SKIPPED',
              message: 'Already exists',
            });
            continue;
          }
          // UPDATE
          if (!dryRun) {
            await this.prisma.student.update({
              where: { id: existing.id },
              data: {
                name,
                email,
                phone: r['phone'] || null,
                gender: r['gender'] || null,
                department: dept.name,
                departmentId,
                course: course.name,
                courseId,
                semester: semester.semesterNumber ?? yearOfStudy,
                rollNumber: r['rollnumber'] || null,
              },
            });
            await this.enrollInto(
              collegeId,
              existing.id,
              courseId,
              semester.id,
              ay.name,
            );
          }
          summary.updated++;
          rows.push({
            ...base,
            status: dryRun ? 'READY' : 'UPDATED',
            message: 'Existing student updated',
          });
          continue;
        }

        // New student
        if (!dryRun) {
          const created = await this.prisma.student.create({
            data: {
              studentId,
              collegeId,
              admissionNo,
              name,
              email,
              phone: r['phone'] || null,
              gender: r['gender'] || null,
              dateOfBirth: r['dateofbirth'] ? new Date(r['dateofbirth']) : null,
              department: dept.name,
              departmentId,
              course: course.name,
              courseId,
              semester: semester.semesterNumber ?? yearOfStudy,
              rollNumber: r['rollnumber'] || null,
              admissionDate: r['admissiondate']
                ? new Date(r['admissiondate'])
                : null,
              status: StudentStatus.ACTIVE,
              address: r['address'] || null,
              parentName: r['parentname'] || null,
              parentPhone: r['parentphone'] || null,
            },
            select: { id: true },
          });
          await this.enrollInto(
            collegeId,
            created.id,
            courseId,
            semester.id,
            ay.name,
          );
        }
        summary.created++;
        if (dryRun) summary.ready++;
        rows.push({
          ...base,
          status: dryRun ? 'READY' : 'CREATED',
          message: 'OK',
        });
      } catch (e: any) {
        fail(e?.message ?? 'Unknown error');
      }
    }

    return {
      dryRun,
      duplicateStrategy,
      context: {
        department: dept.name,
        course: course.name,
        academicYear: ay.name,
        yearOfStudy,
        semesterId: semester.id,
      },
      summary,
      rows,
    };
  }

  private async enrollInto(
    collegeId: string,
    studentId: string,
    courseId: string,
    semesterId: string,
    academicYear: string,
  ) {
    const existing = await this.prisma.studentEnrollment.findFirst({
      where: { studentId, semesterId, collegeId },
      select: { id: true },
    });
    if (existing) return;
    await this.prisma.studentEnrollment.create({
      data: {
        studentId,
        collegeId,
        courseId,
        semesterId,
        academicYear,
        isActive: true,
      },
    });
    await this.syncSemesterCache(studentId);
  }
}

