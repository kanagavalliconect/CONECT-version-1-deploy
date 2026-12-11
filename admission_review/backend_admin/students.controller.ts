
import {
  Body, Controller, Delete, Get, Param, Post, Put, Query, UseGuards,
} from '@nestjs/common';
import { StudentsService } from './students.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/students')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class StudentsController {
  constructor(private students: StudentsService) {}

  @Get()
  list(
    @CurrentUser() u: JwtUser,
    @Query('search') search?: string,
    @Query('classRoomId') classRoomId?: string,
    @Query('status') status?: string,
    @Query('page') page = '1',
    @Query('limit') limit = '20',
  ) {
    return this.students.list(u, {
      search,
      classRoomId,
      status,
      page: +page,
      limit: +limit,
    });
  }

  // Static route must be before :id
  @Get('classes')
  classes(@CurrentUser() u: JwtUser) {
    return this.students.classes(u);
  }

  @Get(':id')
  detail(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.students.detail(u, id);
  }

  @Post()
  create(@CurrentUser() u: JwtUser, @Body() body: any) {
    return this.students.create(u, body);
  }

  @Put(':id')
  update(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.students.update(u, id, body);
  }

  @Post('classes')
createClass(@CurrentUser() u: JwtUser, @Body() body: any) {
  return this.students.createClass(u, body);
}

@Put('classes/:id')
updateClass(
  @CurrentUser() u: JwtUser,
  @Param('id') id: string,
  @Body() body: any,
) {
  return this.students.updateClass(u, id, body);
}

@Delete('classes/:id')
deleteClass(@CurrentUser() u: JwtUser, @Param('id') id: string) {
  return this.students.deleteClass(u, id);
}

  @Delete(':id')
  archive(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.students.archive(u, id);
  }
}
