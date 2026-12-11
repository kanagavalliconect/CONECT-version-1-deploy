import { Controller, Get, Post, Body, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../common/guards/jwt-auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { Roles } from '../common/decorators/roles.decorator';
import { PrismaService } from '../database/prisma.service';

@Controller('modules')
@UseGuards(JwtAuthGuard, RolesGuard)
export class ModulesController {
  constructor(private prisma: PrismaService) {}

  @Get('catalogue')
  async getCatalogue() {
    return this.prisma.module.findMany({ orderBy: { name: 'asc' } });
  }

  @Post('catalogue')
  @Roles('SUPER_ADMIN')
  async createModule(@Body() body: { key: string; name: string; description?: string; price: number; category: string }) {
    return this.prisma.module.create({ data: body });
  }
}




