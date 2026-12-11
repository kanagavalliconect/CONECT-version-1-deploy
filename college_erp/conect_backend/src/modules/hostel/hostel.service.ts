import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  HostelType,
  HostelRoomStatus,
  HostelApplicationStatus,
  HostelAllotmentStatus,
  Hostel,
  HostelRoom,
  HostelBed,
  HostelAllotment,
  HostelApplication,
} from '@prisma/client';
import {
  CreateHostelDto,
  UpdateHostelDto,
  CreateRoomDto,
  UpdateRoomDto,
  CreateBedDto,
  AllotBedDto,
  VacateBedDto,
  CreateApplicationDto,
  ReviewApplicationDto,
  HostelQueryDto,
} from './dto/hostel.dto';

const ADMIN_ROLES = ['SUPER_ADMIN', 'COLLEGE_ADMIN'];
const STAFF_ROLES = ['SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY'];

@Injectable()
export class HostelService {
  constructor(private prisma: PrismaService) {}

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId)
      throw new ForbiddenException('No college context on token');
    if (user.role !== 'SUPER_ADMIN' && override && override !== user.collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private isAdmin(user: JwtUser) {
    return ADMIN_ROLES.includes(user.role as any);
  }

  private async studentIdForUser(user: JwtUser): Promise<string | null> {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });
    return student?.id ?? null;
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // HOSTELS
  // ════════════════════════════════════════════════════════════════════════════════

  async createHostel(user: JwtUser, dto: CreateHostelDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can create hostels');

    const hostel = await this.prisma.hostel.create({
      data: {
        collegeId,
        name: dto.name,
        type: dto.type as HostelType,
        address: dto.address,
        wardenName: dto.wardenName ?? null,
        contactNo: dto.contactNo ?? null,
      },
    });
    return hostel;
  }

  async listHostels(user: JwtUser, query?: HostelQueryDto) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);
    const where: any = { collegeId };
    if (query?.type) where.type = query.type as HostelType;

    const page = Math.max(parseInt(query?.page ?? '1', 10), 1);
    const take = Math.min(Math.max(parseInt(query?.take ?? '50', 10), 1), 100);
    const skip = (page - 1) * take;

    const [rows, total] = await Promise.all([
      this.prisma.hostel.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take,
        include: {
          _count: { select: { rooms: true } },
        },
      }),
      this.prisma.hostel.count({ where }),
    ]);

    return {
      data: rows,
      meta: { total, page, take, totalPages: Math.ceil(total / take) },
    };
  }

  async getHostel(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const h = await this.prisma.hostel.findFirst({
      where: { id, collegeId },
      include: {
        rooms: {
          include: {
            _count: { select: { beds: true } },
            beds: {
              include: {
                student: { select: { id: true, name: true, studentId: true } },
              },
            },
          },
        },
      },
    });
    if (!h) throw new NotFoundException('Hostel not found');
    return h;
  }

  async updateHostel(user: JwtUser, id: string, dto: UpdateHostelDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can update hostels');

    const existing = await this.prisma.hostel.findFirst({
      where: { id, collegeId },
    });
    if (!existing) throw new NotFoundException('Hostel not found');

    return this.prisma.hostel.update({
      where: { id },
      data: {
        ...(dto.name !== undefined && { name: dto.name }),
        ...(dto.type !== undefined && { type: dto.type as HostelType }),
        ...(dto.address !== undefined && { address: dto.address }),
        ...(dto.wardenName !== undefined && { wardenName: dto.wardenName }),
        ...(dto.contactNo !== undefined && { contactNo: dto.contactNo }),
        ...(dto.isActive !== undefined && { isActive: dto.isActive }),
      },
    });
  }

  async deleteHostel(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can delete hostels');

    const existing = await this.prisma.hostel.findFirst({
      where: { id, collegeId },
      include: { rooms: { include: { beds: true } } },
    });
    if (!existing) throw new NotFoundException('Hostel not found');

    const occupied = existing.rooms.some((r) =>
      r.beds.some((b) => b.isOccupied),
    );
    if (occupied) {
      throw new BadRequestException(
        'Cannot delete hostel with occupied beds. Vacate all beds first.',
      );
    }

    return this.prisma.hostel.delete({ where: { id } });
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // ROOMS
  // ════════════════════════════════════════════════════════════════════════════════

  async createRoom(user: JwtUser, dto: CreateRoomDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can create rooms');

    const hostel = await this.prisma.hostel.findFirst({
      where: { id: '', collegeId },
    });
    throw new BadRequestException('hostelId is required');
  }

  async createRoomWithHostel(
    user: JwtUser,
    hostelId: string,
    dto: CreateRoomDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can create rooms');

    const hostel = await this.prisma.hostel.findFirst({
      where: { id: hostelId, collegeId },
    });
    if (!hostel) throw new NotFoundException('Hostel not found');

    const existing = await this.prisma.hostelRoom.findFirst({
      where: { collegeId, hostelId, roomNumber: dto.roomNumber },
    });
    if (existing) throw new BadRequestException('Room number already exists in this hostel');

    return this.prisma.hostelRoom.create({
      data: {
        collegeId,
        hostelId,
        roomNumber: dto.roomNumber,
        floor: dto.floor,
        capacity: dto.capacity,
        status: (dto.status as HostelRoomStatus) ?? HostelRoomStatus.ACTIVE,
      },
      include: {
        _count: { select: { beds: true } },
      },
    });
  }

  async listRooms(
    user: JwtUser,
    hostelId: string,
    query?: HostelQueryDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const where: any = { collegeId, hostelId };
    if (query?.status) where.status = query.status as HostelRoomStatus;

    return this.prisma.hostelRoom.findMany({
      where,
      orderBy: [{ floor: 'asc' }, { roomNumber: 'asc' }],
      include: {
        _count: { select: { beds: true } },
        beds: {
          include: {
            student: { select: { id: true, name: true, studentId: true } },
          },
        },
      },
    });
  }

  async getRoom(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const r = await this.prisma.hostelRoom.findFirst({
      where: { id, collegeId },
      include: {
        beds: {
          include: {
            student: { select: { id: true, name: true, studentId: true } },
          },
        },
      },
    });
    if (!r) throw new NotFoundException('Room not found');
    return r;
  }

  async updateRoom(
    user: JwtUser,
    id: string,
    dto: UpdateRoomDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can update rooms');

    const existing = await this.prisma.hostelRoom.findFirst({
      where: { id, collegeId },
    });
    if (!existing) throw new NotFoundException('Room not found');

    return this.prisma.hostelRoom.update({
      where: { id },
      data: {
        ...(dto.roomNumber !== undefined && { roomNumber: dto.roomNumber }),
        ...(dto.floor !== undefined && { floor: dto.floor }),
        ...(dto.capacity !== undefined && { capacity: dto.capacity }),
        ...(dto.status !== undefined && { status: dto.status as HostelRoomStatus }),
      },
    });
  }

  async deleteRoom(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can delete rooms');

    const existing = await this.prisma.hostelRoom.findFirst({
      where: { id, collegeId },
      include: { beds: true },
    });
    if (!existing) throw new NotFoundException('Room not found');

    const occupied = existing.beds.some((b) => b.isOccupied);
    if (occupied) {
      throw new BadRequestException(
        'Cannot delete room with occupied beds. Vacate all beds first.',
      );
    }

    return this.prisma.hostelRoom.delete({ where: { id } });
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // BEDS
  // ════════════════════════════════════════════════════════════════════════════════

  async createBed(user: JwtUser, dto: CreateBedDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can create beds');

    const room = await this.prisma.hostelRoom.findFirst({
      where: { id: dto.roomId, collegeId },
    });
    if (!room) throw new NotFoundException('Room not found');

    const existing = await this.prisma.hostelBed.findFirst({
      where: { collegeId, roomId: dto.roomId, bedNumber: dto.bedNumber },
    });
    if (existing) throw new BadRequestException('Bed number already exists in this room');

    const bedsCount = await this.prisma.hostelBed.count({
      where: { collegeId, roomId: dto.roomId },
    });
    if (bedsCount >= room.capacity) {
      throw new BadRequestException('Room is at full capacity');
    }

    return this.prisma.hostelBed.create({
      data: {
        collegeId,
        roomId: dto.roomId,
        bedNumber: dto.bedNumber,
      },
    });
  }

  async listBeds(
    user: JwtUser,
    roomId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    return this.prisma.hostelBed.findMany({
      where: { collegeId, roomId },
      orderBy: { bedNumber: 'asc' },
      include: {
        student: { select: { id: true, name: true, studentId: true } },
      },
    });
  }

  async getBed(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const b = await this.prisma.hostelBed.findFirst({
      where: { id, collegeId },
      include: {
        student: { select: { id: true, name: true, studentId: true } },
      },
    });
    if (!b) throw new NotFoundException('Bed not found');
    return b;
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // ALLOTMENTS
  // ════════════════════════════════════════════════════════════════════════════════

  async allotBed(user: JwtUser, dto: AllotBedDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can allot beds');

    // Verify student exists in college
    const student = await this.prisma.student.findFirst({
      where: { id: dto.studentId, collegeId },
    });
    if (!student) throw new NotFoundException('Student not found in this college');

    // Verify bed exists and is not occupied
    const bed = await this.prisma.hostelBed.findFirst({
      where: { id: dto.bedId, collegeId, roomId: dto.roomId },
    });
    if (!bed) throw new NotFoundException('Bed not found');
    if (bed.isOccupied) throw new BadRequestException('Bed is already occupied');

    // Verify student doesn't already have an active allotment
    const existingAllotment = await this.prisma.hostelAllotment.findFirst({
      where: { collegeId, studentId: dto.studentId, status: HostelAllotmentStatus.ACTIVE },
    });
    if (existingAllotment) {
      throw new BadRequestException('Student already has an active hostel allotment');
    }

    return this.prisma.$transaction(async (tx) => {
      const allotment = await tx.hostelAllotment.create({
        data: {
          collegeId,
          studentId: dto.studentId,
          hostelId: dto.hostelId,
          roomId: dto.roomId,
          bedId: dto.bedId,
          allotmentDate: new Date(dto.allotmentDate),
          status: HostelAllotmentStatus.ACTIVE,
        },
        include: {
          student: { select: { id: true, name: true, studentId: true } },
          hostel: { select: { id: true, name: true, type: true } },
          room: { select: { id: true, roomNumber: true } },
          bed: { select: { id: true, bedNumber: true } },
        },
      });

      await tx.hostelBed.update({
        where: { id: dto.bedId },
        data: { isOccupied: true, studentId: dto.studentId },
      });

      return allotment;
    });
  }

  async vacateBed(user: JwtUser, dto: VacateBedDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can vacate beds');

    const allotment = await this.prisma.hostelAllotment.findFirst({
      where: { id: dto.allotmentId, collegeId, status: HostelAllotmentStatus.ACTIVE },
    });
    if (!allotment) throw new NotFoundException('Active allotment not found');

    return this.prisma.$transaction(async (tx) => {
      await tx.hostelAllotment.update({
        where: { id: dto.allotmentId },
        data: {
          status: HostelAllotmentStatus.VACATED,
          vacatedAt: new Date(),
        },
      });

      await tx.hostelBed.update({
        where: { id: allotment.bedId },
        data: { isOccupied: false, studentId: null },
      });

      return { success: true };
    });
  }

  async listAllotments(user: JwtUser, query?: HostelQueryDto) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);
    const where: any = { collegeId };
    if (query?.status) where.status = query.status as HostelAllotmentStatus;

    const page = Math.max(parseInt(query?.page ?? '1', 10), 1);
    const take = Math.min(Math.max(parseInt(query?.take ?? '50', 10), 1), 100);
    const skip = (page - 1) * take;

    const [rows, total] = await Promise.all([
      this.prisma.hostelAllotment.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take,
        include: {
          student: { select: { id: true, name: true, studentId: true } },
          hostel: { select: { id: true, name: true, type: true } },
          room: { select: { id: true, roomNumber: true } },
          bed: { select: { id: true, bedNumber: true } },
        },
      }),
      this.prisma.hostelAllotment.count({ where }),
    ]);

    return {
      data: rows,
      meta: { total, page, take, totalPages: Math.ceil(total / take) },
    };
  }

  async getStudentAllotment(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const sid = user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT'
      ? await this.studentIdForUser(user)
      : null;

    if (sid) {
      return this.prisma.hostelAllotment.findFirst({
        where: { collegeId, studentId: sid, status: HostelAllotmentStatus.ACTIVE },
        include: {
          hostel: { select: { id: true, name: true, type: true } },
          room: { select: { id: true, roomNumber: true } },
          bed: { select: { id: true, bedNumber: true } },
        },
      });
    }

    return null;
  }

  async hostelStats(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const [totalHostels, totalRooms, totalBeds, occupiedBeds, allotments] =
      await Promise.all([
        this.prisma.hostel.count({ where: { collegeId } }),
        this.prisma.hostelRoom.count({ where: { collegeId } }),
        this.prisma.hostelBed.count({ where: { collegeId } }),
        this.prisma.hostelBed.count({ where: { collegeId, isOccupied: true } }),
        this.prisma.hostelAllotment.count({
          where: { collegeId, status: HostelAllotmentStatus.ACTIVE },
        }),
      ]);

    return {
      totalHostels,
      totalRooms,
      totalBeds,
      occupiedBeds,
      availableBeds: totalBeds - occupiedBeds,
      totalHostelStudents: allotments,
    };
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // APPLICATIONS
  // ════════════════════════════════════════════════════════════════════════════════

  async createApplication(user: JwtUser, dto: CreateApplicationDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const sid = await this.studentIdForUser(user);
    if (!sid) throw new ForbiddenException('Student record not found for user');

    const existing = await this.prisma.hostelApplication.findFirst({
      where: { collegeId, studentId: sid, status: HostelApplicationStatus.PENDING },
    });
    if (existing) throw new BadRequestException('You already have a pending application');

    return this.prisma.hostelApplication.create({
      data: {
        collegeId,
        studentId: sid,
        hostelId: dto.hostelId ?? null,
        hostelType: dto.hostelType as HostelType,
        status: HostelApplicationStatus.PENDING,
      },
    });
  }

  async listApplications(user: JwtUser, query?: HostelQueryDto) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);
    const where: any = { collegeId };
    if (query?.status) where.status = query.status as HostelApplicationStatus;

    const page = Math.max(parseInt(query?.page ?? '1', 10), 1);
    const take = Math.min(Math.max(parseInt(query?.take ?? '50', 10), 1), 100);
    const skip = (page - 1) * take;

    const [rows, total] = await Promise.all([
      this.prisma.hostelApplication.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take,
        include: {
          student: { select: { id: true, name: true, studentId: true } },
          hostel: { select: { id: true, name: true, type: true } },
          reviewedBy: { select: { id: true, name: true } },
        },
      }),
      this.prisma.hostelApplication.count({ where }),
    ]);

    return {
      data: rows,
      meta: { total, page, take, totalPages: Math.ceil(total / take) },
    };
  }

  async reviewApplication(
    user: JwtUser,
    id: string,
    dto: ReviewApplicationDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can review applications');

    const app = await this.prisma.hostelApplication.findFirst({
      where: { id, collegeId, status: HostelApplicationStatus.PENDING },
    });
    if (!app) throw new NotFoundException('Pending application not found');

    return this.prisma.hostelApplication.update({
      where: { id },
      data: {
        status: dto.status as HostelApplicationStatus,
        reviewedAt: new Date(),
        reviewedById: user.id,
        remarks: dto.remarks ?? null,
      },
      include: {
        student: { select: { id: true, name: true, studentId: true } },
        reviewedBy: { select: { id: true, name: true } },
      },
    });
  }

  async getMyApplication(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const sid = await this.studentIdForUser(user);
    if (!sid) return null;

    return this.prisma.hostelApplication.findFirst({
      where: { collegeId, studentId: sid },
      orderBy: { createdAt: 'desc' },
      include: {
        hostel: { select: { id: true, name: true, type: true } },
        reviewedBy: { select: { id: true, name: true } },
      },
    });
  }
}
