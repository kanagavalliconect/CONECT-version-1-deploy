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

import { EventsService } from './events.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

@Controller('events')
@UseGuards(JwtAuthGuard, ModuleAccessGuard)
@RequireModule('events')
export class EventsController {
  constructor(private readonly events: EventsService) {}

  // List registrations for event creator / institution admin / super admin
  @Get(':id/registrations')
  getRegistrations(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('search') search?: string,
    @Query('sort') sort?: string,
  ) {
    return this.events.getRegistrations(user, id, search, sort);
  }

  

  @Get(':id/attendees')
  getAttendees(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.events.getAttendees(user, id);
  }

  // Check event details and the current user's registration status
  @Get(':id')
  getOne(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.events.getOne(user, id);
  }

  // List institution events
  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query('category') category?: string,
    @Query('upcoming') upcoming?: string,
  ) {
    return this.events.list(user, category, upcoming);
  }

  // Create event
  @Post()
  create(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.events.create(user, body);
  }

  // Register for event
  @Post(':id/register')
  register(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.events.register(user, id, body);
  }

  // Cancel own registration
  @Delete(':id/register')
  cancelRegistration(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.events.cancelRegistration(user, id);
  }

  // Update event
  @Post(':id')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.events.update(user, id, body);
  }

  // Delete event
  @Delete(':id')
  remove(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.events.delete(user, id);
  }
}