import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SchoolLeaderRole } from '@prisma/client';

@Injectable()
export class AboutSchoolService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Creates the profile the first time an admin edits it.
   * The school ID always comes from the authenticated user.
   */
  private async ensureProfile(user: JwtUser) {
    if (!user.schoolId) {
      throw new BadRequestException('Your account is not linked to a school.');
    }

    let profile = await this.prisma.schoolAbout.findUnique({
      where: { schoolId: user.schoolId },
    });

    if (!profile) {
      profile = await this.prisma.schoolAbout.create({
        data: {
          schoolId: user.schoolId,
          updatedById: user.id,
        },
      });
    }

    return profile;
  }

  /**
   * Returns the profile belonging to the logged-in user's school.
   * Admins can view unpublished drafts.
   * Teachers and students can only view published profiles.
   */
  async getAboutSchool(user: JwtUser) {
    if (!user.schoolId) {
      throw new BadRequestException('Your account is not linked to a school.');
    }

    const profile = await this.prisma.schoolAbout.findUnique({
      where: {
        schoolId: user.schoolId,
      },
      include: {
        school: {
          select: {
            id: true,
            name: true,
            code: true,
            logoUrl: true,
            bannerUrl: true,
            description: true,
            website: true,
            email: true,
            phone: true,
          },
        },
        leaders: {
          orderBy: {
            displayOrder: 'asc',
          },
        },
        achievements: {
          orderBy: {
            displayOrder: 'asc',
          },
        },
        facilities: {
          orderBy: {
            displayOrder: 'asc',
          },
        },
      },
    });

    if (!profile) {
      if (user.role !== 'ADMIN') {
        throw new NotFoundException(
          'The school profile has not been published yet.',
        );
      }

      const school = await this.prisma.school.findUnique({
        where: { id: user.schoolId },
        select: {
          id: true,
          name: true,
          code: true,
          logoUrl: true,
          bannerUrl: true,
          description: true,
          website: true,
          email: true,
          phone: true,
        },
      });

      return {
        school,
        profile: null,
        isPublished: false,
        completion: 0,
      };
    }

    if (
      user.role !== 'ADMIN' &&
      !profile.isPublished
    ) {
      throw new NotFoundException(
        'The school profile has not been published yet.',
      );
    }

    const completion = this.calculateCompletion(profile);

    return {
      school: profile.school,
      profile,
      isPublished: profile.isPublished,
      publishedAt: profile.publishedAt,
      completion,
    };
  }

  /**
   * Updates the main About School content.
   */
  async updateAboutSchool(user: JwtUser, body: any) {
    const profile = await this.ensureProfile(user);

    const data: any = {
      updatedById: user.id,
    };

    const allowedFields = [
      'introduction',
      'history',
      'vision',
      'mission',
    ];

    for (const field of allowedFields) {
      if (body[field] !== undefined) {
        data[field] = body[field];
      }
    }

    const updated = await this.prisma.schoolAbout.update({
      where: {
        id: profile.id,
      },
      data,
    });

    return {
      message: 'About School details updated successfully.',
      profile: updated,
    };
  }

  /**
   * Adds a leader or updates the existing leader for that role.
   * Each school can have one leader per SchoolLeaderRole.
   */
  async saveLeader(user: JwtUser, body: any) {
    const profile = await this.ensureProfile(user);

    if (!Object.values(SchoolLeaderRole).includes(body.role)) {
      throw new BadRequestException('Invalid school leader role.');
    }

    if (!body.name?.trim()) {
      throw new BadRequestException('Leader name is required.');
    }

    const leader = await this.prisma.schoolLeader.upsert({
      where: {
        schoolAboutId_role: {
          schoolAboutId: profile.id,
          role: body.role,
        },
      },
      create: {
        schoolAboutId: profile.id,
        role: body.role,
        name: body.name.trim(),
        designation: body.designation ?? null,
        photoUrl: body.photoUrl ?? null,
        biography: body.biography ?? null,
        displayOrder: body.displayOrder ?? 0,
      },
      update: {
        name: body.name.trim(),
        designation: body.designation ?? null,
        photoUrl: body.photoUrl ?? null,
        biography: body.biography ?? null,
        displayOrder: body.displayOrder ?? 0,
      },
    });

    return {
      message: 'School leader saved successfully.',
      leader,
    };
  }

  async updateLeader(user: JwtUser, id: string, body: any) {
    const existing = await this.prisma.schoolLeader.findFirst({
      where: {
        id,
        schoolAbout: {
          schoolId: user.schoolId,
        },
      },
    });

    if (!existing) {
      throw new NotFoundException('School leader not found.');
    }

    const data: any = {};

    for (const field of [
      'name',
      'designation',
      'photoUrl',
      'biography',
      'displayOrder',
    ]) {
      if (body[field] !== undefined) {
        data[field] = body[field];
      }
    }

    if (body.role !== undefined) {
      if (!Object.values(SchoolLeaderRole).includes(body.role)) {
        throw new BadRequestException('Invalid school leader role.');
      }

      data.role = body.role;
    }

    const leader = await this.prisma.schoolLeader.update({
      where: { id },
      data,
    });

    return {
      message: 'School leader updated successfully.',
      leader,
    };
  }

  async deleteLeader(user: JwtUser, id: string) {
    const result = await this.prisma.schoolLeader.deleteMany({
      where: {
        id,
        schoolAbout: {
          schoolId: user.schoolId,
        },
      },
    });

    if (result.count === 0) {
      throw new NotFoundException('School leader not found.');
    }

    return {
      message: 'School leader deleted successfully.',
    };
  }

  /**
   * Achievements
   */
  async addAchievement(user: JwtUser, body: any) {
    const profile = await this.ensureProfile(user);

    if (!body.title?.trim()) {
      throw new BadRequestException('Achievement title is required.');
    }

    const achievement = await this.prisma.schoolAchievement.create({
      data: {
        schoolAboutId: profile.id,
        title: body.title.trim(),
        description: body.description ?? null,
        imageUrl: body.imageUrl ?? null,
        displayOrder: body.displayOrder ?? 0,
      },
    });

    return {
      message: 'Achievement added successfully.',
      achievement,
    };
  }

  async updateAchievement(user: JwtUser, id: string, body: any) {
    const existing = await this.prisma.schoolAchievement.findFirst({
      where: {
        id,
        schoolAbout: {
          schoolId: user.schoolId,
        },
      },
    });

    if (!existing) {
      throw new NotFoundException('Achievement not found.');
    }

    const data: any = {};

    for (const field of [
      'title',
      'description',
      'imageUrl',
      'displayOrder',
    ]) {
      if (body[field] !== undefined) {
        data[field] = body[field];
      }
    }

    const achievement = await this.prisma.schoolAchievement.update({
      where: { id },
      data,
    });

    return {
      message: 'Achievement updated successfully.',
      achievement,
    };
  }

  async deleteAchievement(user: JwtUser, id: string) {
    const result = await this.prisma.schoolAchievement.deleteMany({
      where: {
        id,
        schoolAbout: {
          schoolId: user.schoolId,
        },
      },
    });

    if (result.count === 0) {
      throw new NotFoundException('Achievement not found.');
    }

    return {
      message: 'Achievement deleted successfully.',
    };
  }

  /**
   * Facilities
   */
  async addFacility(user: JwtUser, body: any) {
    const profile = await this.ensureProfile(user);

    if (!body.name?.trim()) {
      throw new BadRequestException('Facility name is required.');
    }

    const facility = await this.prisma.schoolFacility.create({
      data: {
        schoolAboutId: profile.id,
        name: body.name.trim(),
        description: body.description ?? null,
        imageUrl: body.imageUrl ?? null,
        displayOrder: body.displayOrder ?? 0,
      },
    });

    return {
      message: 'Facility added successfully.',
      facility,
    };
  }

  async updateFacility(user: JwtUser, id: string, body: any) {
    const existing = await this.prisma.schoolFacility.findFirst({
      where: {
        id,
        schoolAbout: {
          schoolId: user.schoolId,
        },
      },
    });

    if (!existing) {
      throw new NotFoundException('Facility not found.');
    }

    const data: any = {};

    for (const field of [
      'name',
      'description',
      'imageUrl',
      'displayOrder',
    ]) {
      if (body[field] !== undefined) {
        data[field] = body[field];
      }
    }

    const facility = await this.prisma.schoolFacility.update({
      where: { id },
      data,
    });

    return {
      message: 'Facility updated successfully.',
      facility,
    };
  }

  async deleteFacility(user: JwtUser, id: string) {
    const result = await this.prisma.schoolFacility.deleteMany({
      where: {
        id,
        schoolAbout: {
          schoolId: user.schoolId,
        },
      },
    });

    if (result.count === 0) {
      throw new NotFoundException('Facility not found.');
    }

    return {
      message: 'Facility deleted successfully.',
    };
  }

  /**
   * Publish or unpublish the school profile.
   */
  async publishAboutSchool(user: JwtUser, isPublished: boolean) {
    if (typeof isPublished !== 'boolean') {
      throw new BadRequestException(
        'isPublished must be true or false.',
      );
    }

    const profile = await this.ensureProfile(user);

    if (isPublished) {
      const completeProfile = await this.prisma.schoolAbout.findUnique({
        where: { id: profile.id },
        include: {
          leaders: true,
        },
      });

      if (
        !completeProfile?.introduction?.trim() ||
        !completeProfile?.vision?.trim() ||
        !completeProfile?.mission?.trim()
      ) {
        throw new BadRequestException(
          'Add the school introduction, vision and mission before publishing.',
        );
      }
    }

    const updated = await this.prisma.schoolAbout.update({
      where: {
        id: profile.id,
      },
      data: {
        isPublished,
        publishedAt: isPublished ? new Date() : null,
        updatedById: user.id,
      },
    });

    return {
      message: isPublished
        ? 'About School profile published successfully.'
        : 'About School profile unpublished successfully.',
      isPublished: updated.isPublished,
      publishedAt: updated.publishedAt,
    };
  }

  /**
   * Completion percentage for the admin editor.
   */
  private calculateCompletion(profile: any): number {
    const checks = [
      !!profile.introduction?.trim(),
      !!profile.history?.trim(),
      !!profile.vision?.trim(),
      !!profile.mission?.trim(),
      profile.leaders?.some(
        (leader: any) => leader.role === 'PRINCIPAL' && !!leader.name,
      ),
      profile.leaders?.some(
        (leader: any) =>
          leader.role === 'VICE_PRINCIPAL' && !!leader.name,
      ),
      profile.leaders?.some(
        (leader: any) =>
          leader.role === 'CORRESPONDENT' && !!leader.name,
      ),
      (profile.achievements?.length ?? 0) > 0,
      (profile.facilities?.length ?? 0) > 0,
    ];

    const completed = checks.filter(Boolean).length;

    return Math.round((completed / checks.length) * 100);
  }
}