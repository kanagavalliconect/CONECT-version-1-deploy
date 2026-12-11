import {
  ConflictException,
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { StaffRole, StaffStatus, EmploymentType } from '@prisma/client';
import * as fs from 'fs';
import { CreateStaffDto } from './dto/create-staff.dto';
import { UpdateStaffDto } from './dto/update-staff.dto';
import { StaffLeaveDto, ApproveLeaveDto } from './dto/staff-leave.dto';
import { StaffPayrollDto, PayPayrollDto } from './dto/staff-payroll.dto';
import { CreateTeachingAssignmentDto } from './dto/teaching-assignment.dto';
import { CreateLoginDto } from './dto/create-login.dto';
import { ResetPasswordDto } from './dto/reset-password.dto';
import * as bcrypt from 'bcrypt';

@Injectable()
export class StaffService {
  constructor(private prisma: PrismaService) {}

  // ══════════════════════════════════════════════════════
  // HELPERS
  // ══════════════════════════════════════════════════════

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

  private assertStaffBelongsToCollege(
    staffCollegeId: string,
    userCollegeId: string,
  ) {
    if (staffCollegeId !== userCollegeId) {
      throw new ForbiddenException('Staff member not in your college');
    }
  }

  private async resolveDepartment(
    collegeId: string,
    departmentId?: string | null,
  ) {
    if (!departmentId) return null;
    const dept = await this.prisma.department.findUnique({
      where: { id: departmentId },
    });
    if (!dept) throw new NotFoundException('Department not found');
    if (dept.collegeId !== collegeId) {
      throw new ForbiddenException('Department not in your college');
    }
    return dept;
  }

  /// Map a StaffRole to the login User role:
  /// leadership (Principal / VP / Dean / HOD) => COLLEGE_ADMIN, else COLLEGE_FACULTY.
  private userRoleForStaffRole(
    staffRole: string,
  ): 'COLLEGE_ADMIN' | 'COLLEGE_FACULTY' {
    switch (staffRole) {
      case 'PRINCIPAL':
      case 'VICE_PRINCIPAL':
      case 'DEAN':
      case 'HOD':
        return 'COLLEGE_ADMIN';
      default:
        return 'COLLEGE_FACULTY';
    }
  }

  // ══════════════════════════════════════════════════════
  // LIST STAFF
  // ══════════════════════════════════════════════════════

  async list(
    user: JwtUser,
    query?: {
      role?: string;
      status?: string;
      department?: string;
      search?: string;
      overrideCollegeId?: string;
      page?: number;
      take?: number;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);

    const page = Math.max(query?.page ?? 1, 1);
    const take = Math.min(Math.max(query?.take ?? 20, 1), 100);
    const skip = (page - 1) * take;

    const where: any = { collegeId };
    if (query?.role) where.role = query.role;
    if (query?.status) where.status = query.status;
    if (query?.department) where.department = query.department;
    if (query?.search) {
      where.OR = [
        { name: { contains: query.search, mode: 'insensitive' } },
        { employeeId: { contains: query.search, mode: 'insensitive' } },
        { email: { contains: query.search, mode: 'insensitive' } },
        { designation: { contains: query.search, mode: 'insensitive' } },
      ];
    }

    const [staff, total] = await Promise.all([
      this.prisma.staff.findMany({
        where,
        include: { user: { select: { id: true, email: true, role: true } } },
        orderBy: { createdAt: 'desc' },
        skip,
        take,
      }),
      this.prisma.staff.count({ where }),
    ]);

    const totalPages = Math.ceil(total / take);

    return {
      data: staff.map((s) => ({
        id: s.id,
        employeeId: s.employeeId,
        name: s.name,
        email: s.email,
        phone: s.phone,
        role: s.role,
        department: s.department,
        departmentId: s.departmentId,
        designation: s.designation,
        employmentType: s.employmentType,
        status: s.status,
        dateOfJoining: s.dateOfJoining?.toISOString() ?? null,
        dateOfLeaving: s.dateOfLeaving?.toISOString() ?? null,
        salary: s.salary,
        address: s.address,
        qualifications: s.qualifications,
        experienceYears: s.experienceYears,
        profileUrl: s.profileUrl,
        emergencyContact: s.emergencyContact,
        hasUserAccount: !!s.user,
        user: s.user
          ? { id: s.user.id, email: s.user.email, role: s.user.role }
          : null,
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

  // ══════════════════════════════════════════════════════
  // GET ONE STAFF
  // ══════════════════════════════════════════════════════

  async getOne(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({
      where: { id },
      include: {
        user: { select: { id: true, email: true, role: true } },
        departmentRef: { select: { id: true, name: true, code: true } },
        _count: {
          select: {
            leaves: true,
            payroll: true,
            attendance: true,
            teachingAssignments: true,
          },
        },
      },
    });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    return {
      id: staff.id,
      employeeId: staff.employeeId,
      name: staff.name,
      email: staff.email,
      phone: staff.phone,
      role: staff.role,
      department: staff.department,
      departmentId: staff.departmentId,
      departmentRef: staff.departmentRef
        ? {
            id: staff.departmentRef.id,
            name: staff.departmentRef.name,
            code: staff.departmentRef.code,
          }
        : null,
      designation: staff.designation,
      employmentType: staff.employmentType,
      status: staff.status,
      dateOfJoining: staff.dateOfJoining?.toISOString() ?? null,
      dateOfLeaving: staff.dateOfLeaving?.toISOString() ?? null,
      salary: staff.salary,
      address: staff.address,
      qualifications: staff.qualifications,
      experienceYears: staff.experienceYears,
      profileUrl: staff.profileUrl,
      emergencyContact: staff.emergencyContact,
      hasUserAccount: !!staff.user,
      user: staff.user
        ? { id: staff.user.id, email: staff.user.email, role: staff.user.role }
        : null,
      counts: {
        leaves: staff._count.leaves,
        payroll: staff._count.payroll,
        attendance: staff._count.attendance,
        teachingAssignments: staff._count.teachingAssignments,
      },
      createdAt: staff.createdAt.toISOString(),
      updatedAt: staff.updatedAt.toISOString(),
    };
  }

  // ══════════════════════════════════════════════════════
  // CREATE STAFF
  // ══════════════════════════════════════════════════════

  async create(user: JwtUser, dto: CreateStaffDto) {
    const collegeId = this.resolveCollege(user);

    const existing = await this.prisma.staff.findUnique({
      where: { collegeId_employeeId: { collegeId, employeeId: dto.employeeId } },
    });
    if (existing) {
      throw new ConflictException(
        `Employee ID "${dto.employeeId}" already exists`,
      );
    }

    if (dto.email) {
      const existingEmail = await this.prisma.staff.findFirst({
        where: { email: dto.email },
      });
      if (existingEmail) {
        throw new ConflictException(
          `Email "${dto.email}" is already registered`,
        );
      }
    }

    let userId: string | undefined;

    const dept = await this.resolveDepartment(collegeId, dto.departmentId);
    const departmentName = dept ? dept.name : (dto.department ?? null);

    const result = await this.prisma.$transaction(async (tx) => {
      const staff = await tx.staff.create({
        data: {
          employeeId: dto.employeeId,
          collegeId,
          name: dto.name,
          email: dto.email,
          phone: dto.phone,
          role: dto.role,
          department: departmentName,
          departmentId: dept ? dept.id : null,
          designation: dto.designation,
          employmentType: dto.employmentType ?? 'PERMANENT',
          status: dto.status ?? 'ACTIVE',
          dateOfJoining: dto.dateOfJoining ? new Date(dto.dateOfJoining) : null,
          salary: dto.salary,
          address: dto.address,
          qualifications: dto.qualifications,
          experienceYears: dto.experienceYears,
          emergencyContact: dto.emergencyContact,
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
            role: this.userRoleForStaffRole(dto.role),
          },
        });
        userId = createdUser.id;

        await tx.staff.update({
          where: { id: staff.id },
          data: { userId: createdUser.id },
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'staff.created',
          targetType: 'Staff',
          targetId: staff.id,
          metadata: {
            employeeId: staff.employeeId,
            name: staff.name,
            role: staff.role,
            collegeId,
            createdUserId: userId,
          },
        },
      });

      return staff;
    });

    return {
      id: result.id,
      employeeId: result.employeeId,
      name: result.name,
      email: result.email,
      phone: result.phone,
      role: result.role,
      department: result.department,
      designation: result.designation,
      status: result.status,
      hasUserAccount: !!userId,
      message: 'Staff member created successfully',
    };
  }

  // ══════════════════════════════════════════════════════
  // UPDATE STAFF
  // ══════════════════════════════════════════════════════

  async update(
    user: JwtUser,
    id: string,
    dto: UpdateStaffDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({ where: { id } });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    if (dto.email && dto.email !== staff.email) {
      const existing = await this.prisma.staff.findFirst({
        where: { email: dto.email },
      });
      if (existing) {
        throw new ConflictException(
          `Email "${dto.email}" is already registered`,
        );
      }
    }

    const updateData: any = {};
    if (dto.name !== undefined) updateData.name = dto.name;
    if (dto.email !== undefined) updateData.email = dto.email;
    if (dto.phone !== undefined) updateData.phone = dto.phone;
    if (dto.role !== undefined) updateData.role = dto.role;
    if (dto.departmentId !== undefined) {
      const dept = await this.resolveDepartment(collegeId, dto.departmentId);
      updateData.departmentId = dept ? dept.id : null;
      updateData.department = dept ? dept.name : (dto.department ?? null);
    } else if (dto.department !== undefined) {
      updateData.department = dto.department;
    }
    if (dto.designation !== undefined) updateData.designation = dto.designation;
    if (dto.employmentType !== undefined)
      updateData.employmentType = dto.employmentType;
    if (dto.status !== undefined) updateData.status = dto.status;
    if (dto.dateOfJoining !== undefined)
      updateData.dateOfJoining = dto.dateOfJoining
        ? new Date(dto.dateOfJoining)
        : null;
    if (dto.dateOfLeaving !== undefined)
      updateData.dateOfLeaving = dto.dateOfLeaving
        ? new Date(dto.dateOfLeaving)
        : null;
    if (dto.salary !== undefined) updateData.salary = dto.salary;
    if (dto.address !== undefined) updateData.address = dto.address;
    if (dto.qualifications !== undefined)
      updateData.qualifications = dto.qualifications;
    if (dto.experienceYears !== undefined)
      updateData.experienceYears = dto.experienceYears;
    if (dto.profileUrl !== undefined) updateData.profileUrl = dto.profileUrl;
    if (dto.emergencyContact !== undefined)
      updateData.emergencyContact = dto.emergencyContact;

    const updated = await this.prisma.staff.update({
      where: { id },
      data: updateData,
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.updated',
        targetType: 'Staff',
        targetId: id,
        metadata: {
          employeeId: staff.employeeId,
          updatedFields: Object.keys(updateData),
          collegeId,
        },
      },
    });

    return {
      id: updated.id,
      employeeId: updated.employeeId,
      name: updated.name,
      email: updated.email,
      role: updated.role,
      status: updated.status,
      message: 'Staff member updated successfully',
    };
  }

  // ══════════════════════════════════════════════════════
  // CREATE LOGIN (for a staff created without an account)
  // ══════════════════════════════════════════════════════

  async createLogin(
    user: JwtUser,
    id: string,
    dto: CreateLoginDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({ where: { id } });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    if (staff.userId) {
      throw new ConflictException(
        'This staff member already has a login account',
      );
    }

    const email = dto.email.trim().toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) {
      throw new ConflictException(`Email "${dto.email}" is already registered`);
    }

    const hashed = await bcrypt.hash(dto.password, 10);

    const result = await this.prisma.$transaction(async (tx) => {
      const created = await tx.user.create({
        data: {
          email,
          password: hashed,
          name: staff.name,
          role: this.userRoleForStaffRole(staff.role),
          collegeId: staff.collegeId,
        },
      });
      const updatedStaff = await tx.staff.update({
        where: { id },
        data: { userId: created.id },
      });
      return { created, updatedStaff };
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.login_created',
        targetType: 'Staff',
        targetId: id,
        metadata: {
          staffId: id,
          employeeId: staff.employeeId,
          email,
          role: result.created.role,
          collegeId,
        },
      },
    });

    return {
      id: result.created.id,
      staffId: id,
      email,
      role: result.created.role,
      message: 'Login account created successfully',
    };
  }

  // ══════════════════════════════════════════════════════
  // RESET PASSWORD (for a staff that already has a login)
  // ══════════════════════════════════════════════════════

  async resetPassword(
    user: JwtUser,
    id: string,
    dto: ResetPasswordDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({ where: { id } });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    if (!staff.userId) {
      throw new ConflictException(
        'This staff member has no login account. Create a login first.',
      );
    }

    const hashed = await bcrypt.hash(dto.password, 10);
    await this.prisma.user.update({
      where: { id: staff.userId },
      data: { password: hashed, refreshToken: null },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.password_reset',
        targetType: 'Staff',
        targetId: id,
        metadata: {
          staffId: id,
          employeeId: staff.employeeId,
          collegeId,
        },
      },
    });

    return { staffId: id, message: 'Password reset successfully' };
  }

  // ══════════════════════════════════════════════════════
  // OFFBOARD STAFF
  // ══════════════════════════════════════════════════════

  async offboard(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({ where: { id } });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    const updated = await this.prisma.staff.update({
      where: { id },
      data: {
        status: 'RESIGNED',
        dateOfLeaving: new Date(),
      },
    });

    if (staff.userId) {
      await this.prisma.user.update({
        where: { id: staff.userId },
        data: { refreshToken: null, isActive: false },
      });
    }

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.offboarded',
        targetType: 'Staff',
        targetId: id,
        metadata: {
          employeeId: staff.employeeId,
          name: staff.name,
          collegeId,
        },
      },
    });

    return {
      id: updated.id,
      employeeId: updated.employeeId,
      status: updated.status,
      dateOfLeaving: updated.dateOfLeaving?.toISOString(),
      message: 'Staff member offboarded successfully',
    };
  }

  async remove(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({ where: { id } });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    if (staff.userId) {
      await this.prisma.user
        .update({
          where: { id: staff.userId },
          data: { isActive: false, refreshToken: null },
        })
        .catch(() => undefined);
    }

    await this.prisma.staff.delete({ where: { id } });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.deleted',
        targetType: 'Staff',
        targetId: id,
        metadata: {
          employeeId: staff.employeeId,
          name: staff.name,
          collegeId,
        },
      },
    });

    return { success: true, message: 'Staff member deleted' };
  }

  async setActive(
    user: JwtUser,
    id: string,
    active: boolean,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({ where: { id } });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    const status = active ? 'ACTIVE' : 'SUSPENDED';
    const updated = await this.prisma.staff.update({
      where: { id },
      data: { status },
    });

    if (staff.userId) {
      await this.prisma.user
        .update({
          where: { id: staff.userId },
          data: {
            isActive: active,
            refreshToken: active ? undefined : null,
          },
        })
        .catch(() => undefined);
    }

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: active ? 'staff.activated' : 'staff.deactivated',
        targetType: 'Staff',
        targetId: id,
        metadata: {
          employeeId: staff.employeeId,
          name: staff.name,
          status,
          collegeId,
        },
      },
    });

    return {
      id: updated.id,
      employeeId: updated.employeeId,
      status: updated.status,
      message: active ? 'Staff activated' : 'Staff deactivated',
    };
  }

  // ══════════════════════════════════════════════════════
  // LEAVE MANAGEMENT
  // ══════════════════════════════════════════════════════

  async applyLeave(user: JwtUser, dto: StaffLeaveDto) {
    const staff = await this.prisma.staff.findUnique({
      where: { id: dto.staffId },
    });
    if (!staff) throw new NotFoundException('Staff not found');

    const collegeId = this.resolveCollege(user, staff.collegeId);
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    const start = new Date(dto.startDate);
    const end = new Date(dto.endDate);
    if (end < start) {
      throw new ConflictException('End date must be after start date');
    }

    const days =
      Math.ceil((end.getTime() - start.getTime()) / (1000 * 60 * 60 * 24)) + 1;

    const existing = await this.prisma.staffLeave.findFirst({
      where: {
        staffId: dto.staffId,
        status: 'PENDING',
        OR: [{ startDate: { lte: end }, endDate: { gte: start } }],
      },
    });
    if (existing) {
      throw new ConflictException(
        'An overlapping leave application is already pending',
      );
    }

    const leave = await this.prisma.staffLeave.create({
      data: {
        staffId: dto.staffId,
        collegeId,
        leaveType: dto.leaveType,
        startDate: start,
        endDate: end,
        days: dto.days ?? days,
        reason: dto.reason,
        status: 'PENDING',
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.leave_applied',
        targetType: 'StaffLeave',
        targetId: leave.id,
        metadata: {
          staffId: dto.staffId,
          employeeId: staff.employeeId,
          leaveType: dto.leaveType,
          days: leave.days,
          collegeId,
        },
      },
    });

    return {
      id: leave.id,
      staffId: leave.staffId,
      leaveType: leave.leaveType,
      startDate: leave.startDate.toISOString(),
      endDate: leave.endDate.toISOString(),
      days: leave.days,
      status: leave.status,
      message: 'Leave application submitted successfully',
    };
  }

  async listLeaves(
    user: JwtUser,
    query?: {
      staffId?: string;
      status?: string;
      overrideCollegeId?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);

    const where: any = { collegeId };
    if (query?.staffId) where.staffId = query.staffId;
    if (query?.status) where.status = query.status;

    const leaves = await this.prisma.staffLeave.findMany({
      where,
      include: {
        staff: {
          select: {
            id: true,
            employeeId: true,
            name: true,
            role: true,
            department: true,
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    return leaves.map((l) => ({
      id: l.id,
      staffId: l.staffId,
      employeeId: l.staff.employeeId,
      staffName: l.staff.name,
      staffRole: l.staff.role,
      department: l.staff.department,
      leaveType: l.leaveType,
      startDate: l.startDate.toISOString(),
      endDate: l.endDate.toISOString(),
      days: l.days,
      reason: l.reason,
      status: l.status,
      approvedBy: l.approvedBy,
      approvedAt: l.approvedAt?.toISOString() ?? null,
      createdAt: l.createdAt.toISOString(),
    }));
  }

  async approveLeave(
    user: JwtUser,
    leaveId: string,
    dto: ApproveLeaveDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const leave = await this.prisma.staffLeave.findUnique({
      where: { id: leaveId },
      include: { staff: true },
    });
    if (!leave) throw new NotFoundException('Leave application not found');
    this.assertStaffBelongsToCollege(leave.collegeId, collegeId);

    if (leave.status !== 'PENDING') {
      throw new ConflictException(
        `Leave already ${leave.status.toLowerCase()}`,
      );
    }

    const updated = await this.prisma.staffLeave.update({
      where: { id: leaveId },
      data: {
        status: dto.status,
        approvedBy: user.id,
        approvedAt: new Date(),
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: `staff.leave_${dto.status.toLowerCase()}`,
        targetType: 'StaffLeave',
        targetId: leaveId,
        metadata: {
          staffId: leave.staffId,
          employeeId: leave.staff.employeeId,
          leaveType: leave.leaveType,
          status: dto.status,
          collegeId,
        },
      },
    });

    return {
      id: updated.id,
      staffId: updated.staffId,
      status: updated.status,
      approvedBy: updated.approvedBy,
      approvedAt: updated.approvedAt?.toISOString(),
      message: `Leave ${dto.status.toLowerCase()} successfully`,
    };
  }

  // ══════════════════════════════════════════════════════
  // PAYROLL
  // ══════════════════════════════════════════════════════

  async runPayroll(
    user: JwtUser,
    dto: StaffPayrollDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({
      where: { id: dto.staffId },
    });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    const existing = await this.prisma.staffPayroll.findFirst({
      where: {
        staffId: dto.staffId,
        collegeId,
        month: dto.month,
        year: dto.year,
      },
    });
    if (existing) {
      throw new ConflictException(
        `Payroll already exists for ${dto.month}/${dto.year}`,
      );
    }

    const allowances = dto.allowances ?? 0;
    const deductions = dto.deductions ?? 0;
    const netPay = dto.basic + allowances - deductions;

    const payroll = await this.prisma.staffPayroll.create({
      data: {
        staffId: dto.staffId,
        collegeId,
        month: dto.month,
        year: dto.year,
        basic: dto.basic,
        allowances,
        deductions,
        netPay,
        status: 'PENDING',
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.payroll_created',
        targetType: 'StaffPayroll',
        targetId: payroll.id,
        metadata: {
          staffId: dto.staffId,
          employeeId: staff.employeeId,
          month: dto.month,
          year: dto.year,
          netPay,
          collegeId,
        },
      },
    });

    return {
      id: payroll.id,
      staffId: payroll.staffId,
      month: payroll.month,
      year: payroll.year,
      basic: payroll.basic,
      allowances: payroll.allowances,
      deductions: payroll.deductions,
      netPay: payroll.netPay,
      status: payroll.status,
      message: 'Payroll created successfully',
    };
  }

  async listPayroll(
    user: JwtUser,
    query?: {
      staffId?: string;
      month?: number;
      year?: number;
      status?: string;
      overrideCollegeId?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);

    const where: any = { collegeId };
    if (query?.staffId) where.staffId = query.staffId;
    if (query?.month) where.month = query.month;
    if (query?.year) where.year = query.year;
    if (query?.status) where.status = query.status;

    const payroll = await this.prisma.staffPayroll.findMany({
      where,
      include: {
        staff: {
          select: { id: true, employeeId: true, name: true, role: true },
        },
      },
      orderBy: [{ year: 'desc' }, { month: 'desc' }],
    });

    return payroll.map((p) => ({
      id: p.id,
      staffId: p.staffId,
      employeeId: p.staff.employeeId,
      staffName: p.staff.name,
      staffRole: p.staff.role,
      month: p.month,
      year: p.year,
      basic: p.basic,
      allowances: p.allowances,
      deductions: p.deductions,
      netPay: p.netPay,
      status: p.status,
      paidAt: p.paidAt?.toISOString() ?? null,
      paymentRef: p.paymentRef,
      createdAt: p.createdAt.toISOString(),
    }));
  }

  async payPayroll(
    user: JwtUser,
    payrollId: string,
    dto: PayPayrollDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const payroll = await this.prisma.staffPayroll.findUnique({
      where: { id: payrollId },
      include: { staff: true },
    });
    if (!payroll) throw new NotFoundException('Payroll not found');
    this.assertStaffBelongsToCollege(payroll.collegeId, collegeId);

    if (payroll.status === 'PAID') {
      throw new ConflictException('Payroll already paid');
    }

    const updated = await this.prisma.staffPayroll.update({
      where: { id: payrollId },
      data: {
        status: 'PAID',
        paidAt: new Date(),
        paymentRef: dto.paymentRef,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.payroll_paid',
        targetType: 'StaffPayroll',
        targetId: payrollId,
        metadata: {
          staffId: payroll.staffId,
          employeeId: payroll.staff.employeeId,
          month: payroll.month,
          year: payroll.year,
          netPay: payroll.netPay,
          paymentRef: dto.paymentRef,
          collegeId,
        },
      },
    });

    return {
      id: updated.id,
      staffId: updated.staffId,
      status: updated.status,
      paidAt: updated.paidAt?.toISOString(),
      paymentRef: updated.paymentRef,
      message: 'Payroll marked as paid',
    };
  }

  // ══════════════════════════════════════════════════════
  // ATTENDANCE
  // ══════════════════════════════════════════════════════

  async markAttendance(
    user: JwtUser,
    dto: {
      staffId: string;
      date: string;
      status: string;
      checkIn?: string;
      checkOut?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const staff = await this.prisma.staff.findUnique({
      where: { id: dto.staffId },
    });
    if (!staff) throw new NotFoundException('Staff not found');
    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);

    const date = new Date(dto.date);

    const existing = await this.prisma.staffAttendance.findFirst({
      where: {
        staffId: dto.staffId,
        collegeId,
        date,
      },
    });
    if (existing) {
      throw new ConflictException('Attendance already marked for this date');
    }

    const record = await this.prisma.staffAttendance.create({
      data: {
        staffId: dto.staffId,
        collegeId,
        date,
        status: dto.status,
        checkIn: dto.checkIn ? new Date(dto.checkIn) : null,
        checkOut: dto.checkOut ? new Date(dto.checkOut) : null,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.attendance_marked',
        targetType: 'StaffAttendance',
        targetId: record.id,
        metadata: {
          staffId: dto.staffId,
          employeeId: staff.employeeId,
          date: record.date.toISOString(),
          status: dto.status,
          collegeId,
        },
      },
    });

    return {
      id: record.id,
      staffId: record.staffId,
      date: record.date.toISOString(),
      status: record.status,
      checkIn: record.checkIn?.toISOString() ?? null,
      checkOut: record.checkOut?.toISOString() ?? null,
      message: 'Attendance marked successfully',
    };
  }

  async listAttendance(
    user: JwtUser,
    query?: {
      staffId?: string;
      startDate?: string;
      endDate?: string;
      status?: string;
      overrideCollegeId?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);

    const where: any = { collegeId };
    if (query?.staffId) where.staffId = query.staffId;
    if (query?.status) where.status = query.status;
    if (query?.startDate || query?.endDate) {
      where.date = {};
      if (query?.startDate) where.date.gte = new Date(query.startDate);
      if (query?.endDate) where.date.lte = new Date(query.endDate);
    }

    const records = await this.prisma.staffAttendance.findMany({
      where,
      include: {
        staff: {
          select: { id: true, employeeId: true, name: true, role: true },
        },
      },
      orderBy: { date: 'desc' },
    });

    return records.map((r) => ({
      id: r.id,
      staffId: r.staffId,
      employeeId: r.staff.employeeId,
      staffName: r.staff.name,
      staffRole: r.staff.role,
      date: r.date.toISOString(),
      status: r.status,
      checkIn: r.checkIn?.toISOString() ?? null,
      checkOut: r.checkOut?.toISOString() ?? null,
      createdAt: r.createdAt.toISOString(),
    }));
  }

  // ══════════════════════════════════════════════════════
  // TEACHING ASSIGNMENTS (Teacher → Subject)
  // ══════════════════════════════════════════════════════

  async listTeachingAssignments(
    user: JwtUser,
    query?: {
      staffId?: string;
      courseOfferingId?: string;
      semesterId?: string;
      overrideCollegeId?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);

    const where: any = { collegeId };
    if (query?.staffId) where.staffId = query.staffId;
    if (query?.courseOfferingId)
      where.courseOfferingId = query.courseOfferingId;
    if (query?.semesterId) where.semesterId = query.semesterId;

    const rows = await this.prisma.teachingAssignment.findMany({
      where,
      include: {
        staff: { select: { id: true, employeeId: true, name: true } },
        subject: { select: { id: true, name: true, code: true } },
        courseOffering: { select: { id: true, yearOfStudy: true } },
        semester: { select: { id: true, name: true, semesterNumber: true } },
      },
      orderBy: { createdAt: 'desc' },
    });

    return rows.map((r) => ({
      id: r.id,
      staffId: r.staffId,
      employeeId: r.staff.employeeId,
      staffName: r.staff.name,
      subjectId: r.subjectId,
      subjectName: r.subject.name,
      subjectCode: r.subject.code,
      courseOfferingId: r.courseOfferingId,
      yearOfStudy: r.courseOffering.yearOfStudy,
      semesterId: r.semesterId,
      semesterName: r.semester.name,
      semesterNumber: r.semester.semesterNumber,
      isPrimary: r.isPrimary,
      createdAt: r.createdAt.toISOString(),
    }));
  }

  async createTeachingAssignment(
    user: JwtUser,
    dto: CreateTeachingAssignmentDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    if (
      user.role !== 'SUPER_ADMIN' &&
      user.role !== 'COLLEGE_ADMIN' &&
      user.role !== 'COLLEGE_FACULTY'
    ) {
      throw new ForbiddenException('Not allowed to assign teachers');
    }

    const [staff, offering, semester, subject] = await Promise.all([
      this.prisma.staff.findUnique({ where: { id: dto.staffId } }),
      this.prisma.courseOffering.findUnique({
        where: { id: dto.courseOfferingId },
      }),
      this.prisma.semester.findUnique({ where: { id: dto.semesterId } }),
      this.prisma.subject.findUnique({ where: { id: dto.subjectId } }),
    ]);

    if (!staff) throw new NotFoundException('Staff not found');
    if (!offering) throw new NotFoundException('Course offering not found');
    if (!semester) throw new NotFoundException('Semester not found');
    if (!subject) throw new NotFoundException('Subject not found');

    this.assertStaffBelongsToCollege(staff.collegeId, collegeId);
    if (offering.collegeId !== collegeId)
      throw new ForbiddenException('Offering not in your college');
    if (semester.collegeId !== collegeId)
      throw new ForbiddenException('Semester not in your college');
    if (semester.courseOfferingId !== offering.id) {
      throw new ConflictException('Semester does not belong to this offering');
    }
    if (subject.collegeId !== collegeId)
      throw new ForbiddenException('Subject not in your college');

    const existing = await this.prisma.teachingAssignment.findFirst({
      where: {
        collegeId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        subjectId: dto.subjectId,
      },
      include: { staff: { select: { name: true } } },
    });
    if (existing) {
      if (existing.staffId === dto.staffId) {
        throw new ConflictException(
          'This teacher is already assigned to this subject for the semester',
        );
      }
      throw new ConflictException(
        `This subject is already assigned to ${existing.staff.name}. Remove that assignment first before assigning another teacher.`,
      );
    }

    const assignment = await this.prisma.teachingAssignment.create({
      data: {
        collegeId,
        staffId: dto.staffId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        subjectId: dto.subjectId,
        isPrimary: dto.isPrimary ?? true,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.teaching_assignment_created',
        targetType: 'TeachingAssignment',
        targetId: assignment.id,
        metadata: {
          staffId: dto.staffId,
          employeeId: staff.employeeId,
          subjectId: dto.subjectId,
          semesterId: dto.semesterId,
          courseOfferingId: dto.courseOfferingId,
          collegeId,
        },
      },
    });

    return {
      id: assignment.id,
      staffId: assignment.staffId,
      subjectId: assignment.subjectId,
      semesterId: assignment.semesterId,
      courseOfferingId: assignment.courseOfferingId,
      isPrimary: assignment.isPrimary,
      message: 'Teacher assigned to subject successfully',
    };
  }

  async deleteTeachingAssignment(
    user: JwtUser,
    id: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const assignment = await this.prisma.teachingAssignment.findUnique({
      where: { id },
    });
    if (!assignment)
      throw new NotFoundException('Teaching assignment not found');
    this.assertStaffBelongsToCollege(assignment.collegeId, collegeId);

    await this.prisma.teachingAssignment.delete({ where: { id } });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'staff.teaching_assignment_removed',
        targetType: 'TeachingAssignment',
        targetId: id,
        metadata: {
          staffId: assignment.staffId,
          subjectId: assignment.subjectId,
          collegeId,
        },
      },
    });

    return { success: true, message: 'Teaching assignment removed' };
  }

  // ══════════════════════════════════════════════════════
  // STAFF STATS
  // ══════════════════════════════════════════════════════

  async stats(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const [
      total,
      active,
      onLeave,
      suspended,
      resigned,
      terminated,
      pendingLeaves,
      pendingPayroll,
    ] = await Promise.all([
      this.prisma.staff.count({ where: { collegeId } }),
      this.prisma.staff.count({ where: { collegeId, status: 'ACTIVE' } }),
      this.prisma.staff.count({ where: { collegeId, status: 'ON_LEAVE' } }),
      this.prisma.staff.count({ where: { collegeId, status: 'SUSPENDED' } }),
      this.prisma.staff.count({ where: { collegeId, status: 'RESIGNED' } }),
      this.prisma.staff.count({ where: { collegeId, status: 'TERMINATED' } }),
      this.prisma.staffLeave.count({ where: { collegeId, status: 'PENDING' } }),
      this.prisma.staffPayroll.count({
        where: { collegeId, status: 'PENDING' },
      }),
    ]);

    return {
      total,
      active,
      onLeave,
      suspended,
      resigned,
      terminated,
      pendingLeaves,
      pendingPayroll,
    };
  }

  // ══════════════════════════════════════════════════════
  // BULK IMPORT (CSV)
  // ══════════════════════════════════════════════════════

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

    const duplicateStrategy = (body.duplicateStrategy || 'SKIP').toUpperCase();
    const dryRun = body.dryRun === true || body.dryRun === 'true';

    const csv = file.buffer
      ? file.buffer.toString('utf-8')
      : fs.readFileSync(file.path as string, 'utf-8');
    const parsed = this.parseCsv(csv);
    if (parsed.length === 0)
      throw new BadRequestException('CSV has no data rows');
    if (parsed.length > 5000) {
      throw new BadRequestException('CSV exceeds the 5000 row limit');
    }

    const validRoles = new Set(Object.values(StaffRole));
    const validStatuses = new Set(Object.values(StaffStatus));
    const validEmployment = new Set(Object.values(EmploymentType));

    const summary = {
      total: parsed.length,
      created: 0,
      updated: 0,
      skipped: 0,
      failed: 0,
      ready: 0,
    };
    const rows: any[] = [];
    const deptCache = new Map<string, string | null>();
    const seenEmployeeIds = new Set<string>();
    const seenEmails = new Set<string>();

    for (let i = 0; i < parsed.length; i++) {
      const r = parsed[i];
      const rowNo = i + 2; // +1 header, +1 for 1-based
      const employeeId = r['employeeid'] ?? '';
      const name = r['name'] ?? '';
      const email = r['email'] || null;
      const roleRaw = (r['role'] || '').toUpperCase();
      const base = { row: rowNo, employeeId, name, role: roleRaw };

      const fail = (msg: string) => {
        summary.failed++;
        rows.push({ ...base, status: 'ERROR', message: msg });
      };

      if (!employeeId || !name || !roleRaw) {
        fail('employeeId, name and role are required');
        continue;
      }
      if (!validRoles.has(roleRaw as StaffRole)) {
        fail(`Invalid role "${roleRaw}"`);
        continue;
      }
      if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        fail(`Invalid email "${email}"`);
        continue;
      }

      const statusRaw = (r['status'] || 'ACTIVE').toUpperCase();
      if (!validStatuses.has(statusRaw as StaffStatus)) {
        fail(`Invalid status "${statusRaw}"`);
        continue;
      }
      const empRaw = (r['employmenttype'] || 'PERMANENT').toUpperCase();
      if (!validEmployment.has(empRaw as EmploymentType)) {
        fail(`Invalid employmentType "${empRaw}"`);
        continue;
      }

      const salaryRaw = r['salary'];
      const expRaw = r['experienceyears'];
      if (salaryRaw && isNaN(Number(salaryRaw))) {
        fail(`Invalid salary "${salaryRaw}"`);
        continue;
      }
      if (expRaw && isNaN(Number(expRaw))) {
        fail(`Invalid experienceYears "${expRaw}"`);
        continue;
      }

      let departmentId: string | null = null;
      let departmentName: string | null = r['department'] || null;
      if (departmentName) {
        if (deptCache.has(departmentName)) {
          departmentId = deptCache.get(departmentName) ?? null;
        } else {
          const dept = await this.prisma.department.findFirst({
            where: {
              collegeId,
              name: { contains: departmentName, mode: 'insensitive' },
            },
            select: { id: true, name: true },
          });
          departmentId = dept ? dept.id : null;
          if (dept) departmentName = dept.name;
          deptCache.set(departmentName, departmentId);
        }
      }

      // ---- intra-file duplicate check ----
      if (seenEmployeeIds.has(employeeId)) {
        fail(`Duplicate employeeId "${employeeId}" within file (row ${rowNo})`);
        continue;
      }
      seenEmployeeIds.add(employeeId);
      if (email && seenEmails.has(email)) {
        fail(`Duplicate email "${email}" within file (row ${rowNo})`);
        continue;
      }
      if (email) seenEmails.add(email);

      // ---- DUPLICATE CHECK (core logic) ----
      try {
        const existing = await this.prisma.staff.findFirst({
          where: {
            collegeId,
            OR: [{ employeeId }, ...(email ? [{ email }] : [])],
          },
          select: { id: true, employeeId: true },
        });

        if (existing) {
          if (duplicateStrategy === 'ERROR') {
            fail(`Duplicate staff (${existing.employeeId})`);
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
            await this.prisma.staff.update({
              where: { id: existing.id },
              data: {
                name,
                email,
                phone: r['phone'] || null,
                role: roleRaw as StaffRole,
                department: departmentName,
                departmentId,
                designation: r['designation'] || null,
                employmentType: empRaw as EmploymentType,
                status: statusRaw as StaffStatus,
                dateOfJoining: r['dateofjoining']
                  ? new Date(r['dateofjoining'])
                  : null,
                salary: salaryRaw ? Number(salaryRaw) : null,
                address: r['address'] || null,
                qualifications: r['qualifications'] || null,
                experienceYears: expRaw ? Number(expRaw) : null,
                emergencyContact: r['emergencycontact'] || null,
              },
            });
          }
          summary.updated++;
          rows.push({
            ...base,
            status: dryRun ? 'READY' : 'UPDATED',
            message: 'Existing staff updated',
          });
          continue;
        }

        // New staff
        if (!dryRun) {
          await this.prisma.staff.create({
            data: {
              employeeId,
              collegeId,
              name,
              email,
              phone: r['phone'] || null,
              role: roleRaw as StaffRole,
              department: departmentName,
              departmentId,
              designation: r['designation'] || null,
              employmentType: empRaw as EmploymentType,
              status: statusRaw as StaffStatus,
              dateOfJoining: r['dateofjoining']
                ? new Date(r['dateofjoining'])
                : null,
              salary: salaryRaw ? Number(salaryRaw) : null,
              address: r['address'] || null,
              qualifications: r['qualifications'] || null,
              experienceYears: expRaw ? Number(expRaw) : null,
              emergencyContact: r['emergencycontact'] || null,
            },
            select: { id: true },
          });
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
      context: { collegeId },
      summary,
      rows,
    };
  }
}
