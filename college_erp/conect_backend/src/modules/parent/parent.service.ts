import {
  Injectable,
  NotFoundException,
  ConflictException,
  BadRequestException,
  ForbiddenException,
} from '@nestjs/common';
import * as bcrypt from 'bcrypt';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { UpdateParentDto } from './dto/update-parent.dto';

@Injectable()
export class ParentService {
  constructor(private prisma: PrismaService) {}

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

  /** User ids of parents who belong to this college (own collegeId or linked to a student here). */
  private async parentWhere(collegeId: string, search?: string) {
    const students = await this.prisma.student.findMany({
      where: { collegeId },
      select: { id: true },
    });
    const studentIds = students.map((s) => s.id);

    const where: any = {
      role: 'PARENT',
      OR: [
        { collegeId },
        { parentOf: { in: studentIds } },
        { parentChildren: { some: { student: { collegeId } } } },
      ],
    };

    if (search && search.trim().length > 0) {
      const term = search.trim();
      where.AND = [
        {
          OR: [
            { name: { contains: term, mode: 'insensitive' } },
            { email: { contains: term, mode: 'insensitive' } },
          ],
        },
      ];
    }
    return where;
  }

  async list(
    user: JwtUser,
    query?: { search?: string; page?: string | number; take?: string | number },
  ) {
    const collegeId = this.resolveCollege(user);
    const page = Math.max(Number(query?.page ?? 1) || 1, 1);
    const take = Math.min(Math.max(Number(query?.take ?? 20) || 20, 1), 200);
    const skip = (page - 1) * take;
    const search = query?.search;

    const where = await this.parentWhere(collegeId, search);

    const [total, parents] = await Promise.all([
      this.prisma.user.count({ where }),
      this.prisma.user.findMany({
        where,
        orderBy: { name: 'asc' },
        skip,
        take,
        include: {
          parentChildren: {
            include: {
              student: { select: { id: true, name: true, studentId: true } },
            },
          },
        },
      }),
    ]);

    // Merge legacy parentOf child into the linked (ParentChild) children.
    const legacyIds = [
      ...new Set(
        parents.map((p) => p.parentOf).filter((v): v is string => !!v),
      ),
    ];
    const legacyStudents = legacyIds.length
      ? await this.prisma.student.findMany({
          where: { id: { in: legacyIds } },
          select: { id: true, name: true, studentId: true },
        })
      : [];
    const legacyMap = new Map(legacyStudents.map((s) => [s.id, s]));

    const data = parents.map((p) => {
      const map = new Map<string, any>();
      for (const link of p.parentChildren) {
        map.set(link.student.id, link.student);
      }
      if (p.parentOf) {
        const legacy = legacyMap.get(p.parentOf);
        if (legacy) map.set(legacy.id, legacy);
      }
      return {
        id: p.id,
        name: p.name,
        email: p.email,
        isActive: p.isActive,
        collegeId: p.collegeId,
        children: [...map.values()].map((s) => ({
          id: s.id,
          name: s.name,
          studentId: s.studentId,
        })),
      };
    });

    const totalPages = Math.ceil(total / take);
    return {
      data,
      total,
      page,
      take,
      totalPages,
      hasNext: page < totalPages,
      hasPrev: page > 1,
    };
  }

  async update(user: JwtUser, id: string, dto: UpdateParentDto) {
    const collegeId = this.resolveCollege(user);

    const parent = await this.prisma.user.findUnique({
      where: { id },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        collegeId: true,
        parentOf: true,
        parentChildren: {
          select: { studentId: true, student: { select: { collegeId: true } } },
        },
      },
    });
    if (!parent) throw new NotFoundException('Parent not found');
    if (parent.role !== 'PARENT')
      throw new BadRequestException('This user is not a parent');

    // College scope: own college, or linked to a student in this college.
    const parentStudent = parent.parentOf
      ? await this.prisma.student.findUnique({
          where: { id: parent.parentOf },
          select: { collegeId: true },
        })
      : null;
    const linkedInCollege = parent.parentChildren.some(
      (pc) => pc.student.collegeId === collegeId,
    );
    const inCollege =
      parent.collegeId === collegeId ||
      linkedInCollege ||
      parentStudent?.collegeId === collegeId;
    if (!inCollege) throw new ForbiddenException('Parent not in your college');

    const data: any = {};

    if (dto.email !== undefined) {
      const email = dto.email.trim().toLowerCase();
      if (!email) throw new BadRequestException('Email is required');
      if (email !== parent.email) {
        const existing = await this.prisma.user.findUnique({ where: { email } });
        if (existing) {
          throw new ConflictException(`Email "${dto.email}" is already registered`);
        }
        data.email = email;
        // Keep the denormalized parentEmail in sync on linked students.
        const studentIds = new Set<string>(
          parent.parentChildren.map((pc) => pc.studentId),
        );
        if (parent.parentOf) studentIds.add(parent.parentOf);
        if (studentIds.size > 0) {
          await this.prisma.student.updateMany({
            where: { id: { in: [...studentIds] } },
            data: { parentEmail: email },
          });
        }
      }
    }

    if (dto.password !== undefined) {
      if (dto.password.length < 6) {
        throw new BadRequestException(
          'Password must be at least 6 characters',
        );
      }
      data.password = await bcrypt.hash(dto.password, 10);
      data.refreshToken = null;
    }

    if (Object.keys(data).length === 0) {
      throw new BadRequestException('No changes provided');
    }

    const updated = await this.prisma.user.update({ where: { id }, data });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'parent.login_updated',
        targetType: 'User',
        targetId: id,
        metadata: {
          collegeId,
          email: updated.email,
          passwordChanged: dto.password !== undefined,
        },
      },
    });

    return {
      id: updated.id,
      email: updated.email,
      message: 'Parent login updated successfully',
    };
  }

  /** Parents linked to a specific student (via ParentChild or legacy parentOf). */
  async listByStudent(
    user: JwtUser,
    studentId: string,
  ): Promise<Array<Record<string, unknown>>> {
    const collegeId = this.resolveCollege(user);
    const student = await this.prisma.student.findUnique({
      where: { id: studentId },
      select: { id: true, collegeId: true },
    });
    if (!student) throw new NotFoundException('Student not found');
    if (student.collegeId !== collegeId)
      throw new ForbiddenException('Student not in your college');

    const links = await this.prisma.parentChild.findMany({
      where: { studentId },
      select: { parentUserId: true },
    });
    const legacy = await this.prisma.user.findFirst({
      where: { parentOf: studentId },
      select: { id: true },
    });

    const ids = new Set<string>(
      links.map((l) => l.parentUserId),
    );
    if (legacy) ids.add(legacy.id);
    if (ids.size === 0) return [];

    const parents = await this.prisma.user.findMany({
      where: { id: { in: [...ids] }, role: 'PARENT' },
      select: { id: true, name: true, email: true, isActive: true },
      orderBy: { name: 'asc' },
    });
    return parents.map((p) => ({
      id: p.id,
      name: p.name,
      email: p.email,
      isActive: p.isActive,
    }));
  }
}