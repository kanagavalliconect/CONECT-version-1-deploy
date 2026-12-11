
import {
  Controller,
  Post,
  Body,
  Get,
  UseGuards,
  Req,
  BadRequestException,
} from '@nestjs/common';

import { AnnouncementsService } from './announcements.service';
import { JwtAuthGuard } from '../common/guards/jwt-auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { Roles } from '../common/decorators/roles.decorator';

@Controller('announcements')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AnnouncementsController {
  constructor(
    private readonly announcementsService: AnnouncementsService,
  ) {}

  // --------------------------------------------------
  // ADMIN: CREATE INSTITUTION ANNOUNCEMENT
  // POST /announcements
  // --------------------------------------------------

  @Post()
  @Roles('ADMIN', 'COLLEGE_ADMIN')
  async createAnnouncement(
    @Req() req: any,
    @Body()
    body: {
      title: string;
      message: string;
      audience: 'STUDENTS' | 'TEACHERS' | 'BOTH';
      targetClassIds?: string[];
    },
  ) {
    if (!body.title?.trim() || !body.message?.trim()) {
      throw new BadRequestException(
        'Title and message are required',
      );
    }

    if (
      !['STUDENTS', 'TEACHERS', 'BOTH'].includes(body.audience)
    ) {
      throw new BadRequestException(
        'Invalid announcement audience',
      );
    }

    // Validate selected classes
    if (
      body.targetClassIds !== undefined &&
      (
        !Array.isArray(body.targetClassIds) ||
        body.targetClassIds.some(
          (id) => typeof id !== 'string' || !id.trim(),
        )
      )
    ) {
      throw new BadRequestException(
        'Invalid class selection',
      );
    }

    const institutionId = req.user?.schoolId;

    if (!institutionId) {
      throw new BadRequestException(
        'Institution not found for logged-in admin',
      );
    }

    return this.announcementsService.createInstitutionAnnouncement({
      title: body.title.trim(),
      message: body.message.trim(),
      audience: body.audience,
      institutionId,
      actorId: req.user?.id,
      targetClassIds: [
        ...new Set(body.targetClassIds ?? []),
      ],
    });
  }

  // --------------------------------------------------
  // ADMIN: VIEW OWN INSTITUTION ANNOUNCEMENTS
  // GET /announcements/admin
  // --------------------------------------------------

  @Get('admin')
  @Roles('ADMIN', 'COLLEGE_ADMIN')
  async getInstitutionAnnouncements(@Req() req: any) {
    const institutionId = req.user?.schoolId;

    if (!institutionId) {
      throw new BadRequestException(
        'Institution not found for logged-in admin',
      );
    }

    return this.announcementsService.getInstitutionAnnouncements(
      institutionId,
    );
  }

  // --------------------------------------------------
  // STUDENT / TEACHER / PARENT:
  // VIEW RELEVANT ANNOUNCEMENTS
  // GET /announcements/my
  // --------------------------------------------------

  @Get('my')
  @Roles(
    'STUDENT',
    'COLLEGE_STUDENT',
    'TEACHER',
    'COLLEGE_FACULTY',
    'PARENT',
  )
  async getMyAnnouncements(@Req() req: any) {
    const role = req.user?.role;
    const userId = req.user?.id;

    if (!userId) {
      throw new BadRequestException(
        'Logged-in user ID not found',
      );
    }

    // Parents may have children in different institutions.
    // Their institution IDs will be derived from linked children.
    const institutionId =
      role === 'PARENT' ? undefined : req.user?.schoolId;

    if (role !== 'PARENT' && !institutionId) {
      throw new BadRequestException(
        'Institution not found for logged-in user',
      );
    }

    return this.announcementsService.getAnnouncementsForUser({
      institutionId,
      role,
      userId,
    });
  }
}
