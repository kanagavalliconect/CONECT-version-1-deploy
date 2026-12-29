import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  UseGuards,
  UsePipes,
  ValidationPipe,
} from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import {
  AnswerVirtualClassroomPollDto,
  CreateVirtualClassroomDto,
  CreateVirtualClassroomMessageDto,
  CreateVirtualClassroomPollDto,
  CreateVirtualClassroomResourceDto,
  RescheduleVirtualClassroomDto,
} from './dto/virtual-classroom.dto';
import { VirtualClassroomService } from './virtual-classroom.service';

@Controller('virtual-classrooms')
@UseGuards(JwtAuthGuard, RolesGuard)
@UsePipes(new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true }))
@Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class VirtualClassroomController {
  constructor(private readonly classrooms: VirtualClassroomService) {}

  @Get('dashboard')
  dashboard(@CurrentUser() user: JwtUser) {
    return this.classrooms.dashboard(user);
  }

  @Get('catalog')
  catalog(@CurrentUser() user: JwtUser) {
    return this.classrooms.catalog(user);
  }

  @Get()
  list(@CurrentUser() user: JwtUser) {
    return this.classrooms.list(user);
  }

  @Post()
  create(@CurrentUser() user: JwtUser, @Body() body: CreateVirtualClassroomDto) {
    return this.classrooms.create(user, body);
  }

  @Patch(':id')
  reschedule(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: RescheduleVirtualClassroomDto,
  ) {
    return this.classrooms.reschedule(user, id, body);
  }

  @Patch(':id/cancel')
  cancel(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.cancel(user, id);
  }

  @Patch(':id/start')
  start(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.start(user, id);
  }

  @Patch(':id/end')
  end(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.end(user, id);
  }

  @Post(':id/join')
  join(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.join(user, id);
  }

  @Get(':id/admission')
  admission(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.admission(user, id);
  }

  @Get(':id/waiting-room')
  waitingRoom(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.waitingRoom(user, id);
  }

  @Patch(':id/admit/:userId')
  admit(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('userId') participantId: string,
  ) {
    return this.classrooms.admit(user, id, participantId);
  }

  @Post(':id/leave')
  leave(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.leave(user, id);
  }

  @Get(':id/attendance')
  attendance(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.attendance(user, id);
  }

  @Get(':id/messages')
  messages(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.messages(user, id);
  }

  @Post(':id/messages')
  sendMessage(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: CreateVirtualClassroomMessageDto,
  ) {
    return this.classrooms.sendMessage(user, id, body);
  }

  @Get(':id/resources')
  resources(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.resources(user, id);
  }

  @Post(':id/resources')
  addResource(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: CreateVirtualClassroomResourceDto,
  ) {
    return this.classrooms.addResource(user, id, body);
  }

  @Get(':id/polls')
  polls(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.classrooms.polls(user, id);
  }

  @Post(':id/polls')
  createPoll(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: CreateVirtualClassroomPollDto,
  ) {
    return this.classrooms.createPoll(user, id, body);
  }

  @Post(':id/polls/:pollId/answer')
  answerPoll(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('pollId') pollId: string,
    @Body() body: AnswerVirtualClassroomPollDto,
  ) {
    return this.classrooms.answerPoll(user, id, pollId, body);
  }

  @Patch(':id/polls/:pollId/close')
  closePoll(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('pollId') pollId: string,
  ) {
    return this.classrooms.closePoll(user, id, pollId);
  }
}
