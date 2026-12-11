import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { HostelService } from './hostel.service';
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

const ALL_ROLES = [
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'COLLEGE_STUDENT',
  'STUDENT',
] as const;
const ADMIN_ROLES = ['SUPER_ADMIN', 'COLLEGE_ADMIN'] as const;

@Controller('hostel')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('hostel_management')
@Roles(...ALL_ROLES)
export class HostelController {
  constructor(private service: HostelService) {}

  // ════════════════════════════════════════════════════════════════════════════════
  // HOSTELS
  // ════════════════════════════════════════════════════════════════════════════════

  @Post('hostels')
  @Roles(...ADMIN_ROLES)
  createHostel(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateHostelDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.createHostel(user, dto, overrideCollegeId);
  }

  @Get('hostels')
  listHostels(
    @CurrentUser() user: JwtUser,
    @Query() q: HostelQueryDto,
  ) {
    return this.service.listHostels(user, q);
  }

  @Get('hostels/stats')
  stats(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.hostelStats(user, overrideCollegeId);
  }

  @Get('hostels/:id')
  getHostel(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getHostel(user, id, overrideCollegeId);
  }

  @Post('hostels/:id')
  @Roles(...ADMIN_ROLES)
  updateHostel(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateHostelDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.updateHostel(user, id, dto, overrideCollegeId);
  }

  @Post('hostels/:id/delete')
  @Roles(...ADMIN_ROLES)
  deleteHostel(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.deleteHostel(user, id, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // ROOMS
  // ════════════════════════════════════════════════════════════════════════════════

  @Post('hostels/:hostelId/rooms')
  @Roles(...ADMIN_ROLES)
  createRoom(
    @CurrentUser() user: JwtUser,
    @Param('hostelId') hostelId: string,
    @Body() dto: CreateRoomDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.createRoomWithHostel(user, hostelId, dto, overrideCollegeId);
  }

  @Get('hostels/:hostelId/rooms')
  listRooms(
    @CurrentUser() user: JwtUser,
    @Param('hostelId') hostelId: string,
    @Query() q: HostelQueryDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.listRooms(user, hostelId, q, overrideCollegeId);
  }

  @Get('rooms/:id')
  getRoom(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getRoom(user, id, overrideCollegeId);
  }

  @Post('rooms/:id')
  @Roles(...ADMIN_ROLES)
  updateRoom(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateRoomDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.updateRoom(user, id, dto, overrideCollegeId);
  }

  @Post('rooms/:id/delete')
  @Roles(...ADMIN_ROLES)
  deleteRoom(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.deleteRoom(user, id, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // BEDS
  // ════════════════════════════════════════════════════════════════════════════════

  @Post('rooms/:roomId/beds')
  @Roles(...ADMIN_ROLES)
  createBed(
    @CurrentUser() user: JwtUser,
    @Param('roomId') roomId: string,
    @Body() dto: CreateBedDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.createBed(user, { ...dto, roomId }, overrideCollegeId);
  }

  @Get('rooms/:roomId/beds')
  listBeds(
    @CurrentUser() user: JwtUser,
    @Param('roomId') roomId: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.listBeds(user, roomId, overrideCollegeId);
  }

  @Get('beds/:id')
  getBed(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getBed(user, id, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // ALLOTMENTS
  // ════════════════════════════════════════════════════════════════════════════════

  @Post('allotments')
  @Roles(...ADMIN_ROLES)
  allotBed(
    @CurrentUser() user: JwtUser,
    @Body() dto: AllotBedDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.allotBed(user, dto, overrideCollegeId);
  }

  @Post('allotments/:allotmentId/vacate')
  @Roles(...ADMIN_ROLES)
  vacateBed(
    @CurrentUser() user: JwtUser,
    @Param('allotmentId') allotmentId: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.vacateBed(user, { allotmentId }, overrideCollegeId);
  }

  @Get('allotments')
  listAllotments(
    @CurrentUser() user: JwtUser,
    @Query() q: HostelQueryDto,
  ) {
    return this.service.listAllotments(user, q);
  }

  @Get('allotments/my')
  getMyAllotment(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getStudentAllotment(user, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // APPLICATIONS
  // ════════════════════════════════════════════════════════════════════════════════

  @Post('applications')
  @Roles('COLLEGE_STUDENT', 'STUDENT')
  createApplication(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateApplicationDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.createApplication(user, dto, overrideCollegeId);
  }

  @Get('applications')
  listApplications(
    @CurrentUser() user: JwtUser,
    @Query() q: HostelQueryDto,
  ) {
    return this.service.listApplications(user, q);
  }

  @Post('applications/:id/review')
  @Roles(...ADMIN_ROLES)
  reviewApplication(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ReviewApplicationDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.reviewApplication(user, id, dto, overrideCollegeId);
  }

  @Get('applications/my')
  getMyApplication(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getMyApplication(user, overrideCollegeId);
  }
}
