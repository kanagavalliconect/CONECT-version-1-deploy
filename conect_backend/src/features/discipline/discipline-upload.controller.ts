
import {
  BadRequestException,
  Controller,
  Post,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { r2Storage } from '../../modules/feeds/r2-storage.service';

@Controller('discipline')
@UseGuards(JwtAuthGuard, RolesGuard)
export class DisciplineUploadController {
  @Post('upload-image')
  @Roles('TEACHER', 'COLLEGE_FACULTY')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: 5 * 1024 * 1024 },
      fileFilter: (_req, file, callback) => {
        const allowed = [
          'image/jpeg',
          'image/png',
          'image/webp',
        ];

        if (!allowed.includes(file.mimetype)) {
          return callback(
            new BadRequestException(
              'Only JPG, PNG and WEBP images are allowed',
            ),
            false,
          );
        }

        callback(null, true);
      },
    }),
  )
  async uploadImage(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) {
      throw new BadRequestException('Please select an image');
    }

    const publicUrl = await r2Storage.uploadBuffer({
      buffer: file.buffer, ownerId: user.id, originalName: file.originalname,
      contentType: file.mimetype, folder: 'discipline',
    });
    return { publicUrl };
  }
}
