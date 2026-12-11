import {
  Body,
  Controller,
  Delete,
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
import { EventsService } from './events.service';
import { CreateEventDto } from './dto/events.dto';

@Controller('events')
@UseGuards(JwtAuthGuard, RolesGuard)
export class EventsController {
  constructor(private readonly events: EventsService) {}

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query('category') category?: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.events.list(user, { category, collegeId });
  }

  @Get(':id')
  detail(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.events.detail(user, id, collegeId);
  }

  @Post()
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  create(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateEventDto,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.events.create(user, dto, collegeId);
  }

  @Post(':id/rsvp')
  rsvp(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.events.rsvp(user, id, collegeId);
  }

  @Get(':id/attendees')
  attendees(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.events.attendees(user, id, collegeId);
  }

  @Delete(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.events.remove(user, id, collegeId);
  }
}
