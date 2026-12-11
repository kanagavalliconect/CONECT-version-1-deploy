import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Put,
  BadRequestException,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { v2 as cloudinary } from 'cloudinary';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

import { AboutSchoolService } from './about-school.service';

cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
});

@Controller('about-school')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AboutSchoolController {
  constructor(
    private readonly aboutSchoolService: AboutSchoolService,
  ) {}

  @Post('upload-image')
  @Roles('ADMIN')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: 5 * 1024 * 1024 },
      fileFilter: (_req, file, callback) => {
        const allowed = ['image/jpeg', 'image/png', 'image/webp'];
        if (!allowed.includes(file.mimetype)) {
          return callback(
            new BadRequestException('Only JPG, PNG and WEBP images are allowed.'),
            false,
          );
        }
        callback(null, true);
      },
    }),
  )
  async uploadImage(@UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) {
      throw new BadRequestException('Please select an image.');
    }

    return new Promise((resolve, reject) => {
      const stream = cloudinary.uploader.upload_stream(
        { resource_type: 'image', folder: 'conect_about_school' },
        (error, result) => {
          if (error || !result?.secure_url) {
            return reject(new BadRequestException('Image upload failed.'));
          }
          resolve({ publicUrl: result.secure_url });
        },
      );
      stream.end(file.buffer);
    });
  }

  // Admin can see drafts. Teachers and students can see published profiles.
  @Get()
  @Roles('ADMIN', 'TEACHER', 'STUDENT')
  getAboutSchool(@CurrentUser() user: JwtUser) {
    return this.aboutSchoolService.getAboutSchool(user);
  }

  // Update the main school introduction, history, vision and mission.
  @Put()
  @Roles('ADMIN')
  updateAboutSchool(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.updateAboutSchool(user, body);
  }

  // Add or update a school leader using their role.
  @Post('leaders')
  @Roles('ADMIN')
  saveLeader(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.saveLeader(user, body);
  }

  @Put('leaders/:id')
  @Roles('ADMIN')
  updateLeader(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.updateLeader(user, id, body);
  }

  @Delete('leaders/:id')
  @Roles('ADMIN')
  deleteLeader(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.aboutSchoolService.deleteLeader(user, id);
  }

  // Achievements.
  @Post('achievements')
  @Roles('ADMIN')
  addAchievement(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.addAchievement(user, body);
  }

  @Patch('achievements/:id')
  @Roles('ADMIN')
  updateAchievement(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.updateAchievement(user, id, body);
  }

  @Delete('achievements/:id')
  @Roles('ADMIN')
  deleteAchievement(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.aboutSchoolService.deleteAchievement(user, id);
  }

  // Facilities.
  @Post('facilities')
  @Roles('ADMIN')
  addFacility(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.addFacility(user, body);
  }

  @Patch('facilities/:id')
  @Roles('ADMIN')
  updateFacility(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.aboutSchoolService.updateFacility(user, id, body);
  }

  @Delete('facilities/:id')
  @Roles('ADMIN')
  deleteFacility(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.aboutSchoolService.deleteFacility(user, id);
  }

  // Publish or unpublish the profile.
  @Patch('publish')
  @Roles('ADMIN')
  publishAboutSchool(
    @CurrentUser() user: JwtUser,
    @Body() body: { isPublished: boolean },
  ) {
    return this.aboutSchoolService.publishAboutSchool(user, body.isPublished);
  }
}
