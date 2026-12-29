import { Body, Controller, Get, Post, Patch, Query, Param, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SchoolHostelService } from './school-hostel.service';

@Controller('school-hostel')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class SchoolHostelController {
  constructor(private readonly hostel: SchoolHostelService) {}
  @Get('dashboard') dashboard(@CurrentUser() u: JwtUser) { return this.hostel.dashboard(u); }
  @Get('hostels') hostels(@CurrentUser() u: JwtUser) { return this.hostel.hostels(u); }
  @Get('requests') requests(@CurrentUser() u: JwtUser, @Query('type') type?: string) { return this.hostel.requests(u, type); }
  @Get('applications') applications(@CurrentUser() u: JwtUser) { return this.hostel.applications(u); }
  @Get('allocations') allocations(@CurrentUser() u: JwtUser) { return this.hostel.allocations(u); }
  @Get('students') students(@CurrentUser() u: JwtUser) { return this.hostel.students(u); }
  @Get('residents') residents(@CurrentUser() u: JwtUser) { return this.hostel.residents(u); }
  @Get('wardens') wardens(@CurrentUser() u: JwtUser) { return this.hostel.wardens(u); }
  @Get('beds/available') availableBeds(@CurrentUser() u: JwtUser) { return this.hostel.availableBeds(u); }
  @Get('notices') notices(@CurrentUser() u: JwtUser) { return this.hostel.notices(u); }
  @Get('attendance') attendance(@CurrentUser() u: JwtUser, @Query('date') date?: string) { return this.hostel.attendance(u, date); }
  @Post('hostels') createHostel(@CurrentUser() u: JwtUser, @Body() b: any) { return this.hostel.createHostel(u, b); }
  @Patch('hostels/:id/warden') setWarden(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() b: any) { return this.hostel.setWarden(u, id, b.wardenId); }
  @Post('hostels/:id/blocks') createBlock(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() b: any) { return this.hostel.createBlock(u, id, b); }
  @Post('blocks/:id/rooms') createRoom(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() b: any) { return this.hostel.createRoom(u, id, b); }
  @Post('allocations') allocate(@CurrentUser() u: JwtUser, @Body() b: any) { return this.hostel.allocate(u, b); }
  @Patch('allocations/:id/vacate') vacate(@CurrentUser() u: JwtUser, @Param('id') id: string) { return this.hostel.vacate(u, id); }
  @Patch('applications/:id') updateApplication(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() b: any) { return this.hostel.updateApplication(u, id, b); }
  @Post('applications') apply(@CurrentUser() u: JwtUser, @Body() b: any) { return this.hostel.apply(u, b); }
  @Post('requests') request(@CurrentUser() u: JwtUser, @Body() b: any) { return this.hostel.request(u, b); }
  @Patch('requests/:id') updateRequest(@CurrentUser() u: JwtUser, @Body() b: any, @Param('id') id: string) { return this.hostel.updateRequest(u, id, b); }
  @Patch('requests/:id/decision') decideRequest(@CurrentUser() u: JwtUser, @Body() b: any, @Param('id') id: string) { return this.hostel.decideRequest(u, id, b); }
  @Post('attendance') markAttendance(@CurrentUser() u: JwtUser, @Body() b: any) { return this.hostel.markAttendance(u, b); }
  @Post('notices') createNotice(@CurrentUser() u: JwtUser, @Body() b: any) { return this.hostel.createNotice(u, b); }
}
