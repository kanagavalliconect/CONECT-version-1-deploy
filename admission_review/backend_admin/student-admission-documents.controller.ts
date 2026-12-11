
import {
  BadRequestException,
  Controller,
  Get,
  Param,
  Post,
  UploadedFile,
  UseGuards,
  UseInterceptors,
  Req,
  Res,
  NotFoundException,
} from '@nestjs/common';

import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { randomUUID } from 'crypto';

import {
  mkdirSync,
  unlinkSync,
  createReadStream,
  existsSync,
} from 'fs';

import { extname, resolve, basename } from 'path';
import { Response } from 'express';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AdmissionsApplicationsService } from './admissions-applications.service';

const uploadDirectory = resolve(
  process.cwd(),
  'uploads',
  'admissions',
);

mkdirSync(uploadDirectory, { recursive: true });

const allowedMimeTypes: Record<string, string[]> = {
  '.pdf': ['application/pdf'],
  '.jpg': ['image/jpeg'],
  '.jpeg': ['image/jpeg'],
  '.png': ['image/png'],
};

@Controller('student/admissions/applications')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('STUDENT')
export class StudentAdmissionDocumentsController {
  constructor(
    private readonly admissionsService: AdmissionsApplicationsService,
  ) {}

  // Download an uploaded admission document.
  @Get(':id/documents/:documentId/download')
  async downloadDocument(
    @CurrentUser() user: JwtUser,
    @Param('id') applicationId: string,
    @Param('documentId') documentId: string,
    @Res() res: Response,
  ) {
    const userId = user.id || user.sub;
    const schoolId = user.schoolId;

    if (!userId || !schoolId) {
      throw new BadRequestException(
        'Invalid user or institution context.',
      );
    }

    const document =
      await this.admissionsService.getApplicantDocumentForDownload(
        schoolId,
        userId,
        applicationId,
        documentId,
      );

    const storedFilename = basename(document.fileUrl);
    const filePath = resolve(uploadDirectory, storedFilename);

    if (!existsSync(filePath)) {
      throw new NotFoundException(
        'Document file is no longer available.',
      );
    }

    res.setHeader(
      'Content-Type',
      document.mimeType || 'application/octet-stream',
    );

    res.setHeader(
      'Content-Disposition',
      `attachment; filename="${basename(document.fileName).replace(/["\r\n]/g, '_')}"`,
    );

    const stream = createReadStream(filePath);

    stream.on('error', () => {
      if (!res.headersSent) {
        res.status(500).end('Unable to download document.');
      } else {
        res.destroy();
      }
    });

    stream.pipe(res);
  }

  // Re-upload a rejected or re-upload-requested document.
  @Post(':id/documents/:documentId/reupload')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: uploadDirectory,
        filename: (_req, file, callback) => {
          const extension = extname(file.originalname).toLowerCase();
          callback(null, `${randomUUID()}${extension}`);
        },
      }),
      limits: {
        fileSize: 10 * 1024 * 1024,
        files: 1,
      },
      fileFilter: (_req, file, callback) => {
        const extension = extname(file.originalname).toLowerCase();
        const validMimeTypes = allowedMimeTypes[extension];

        if (!validMimeTypes || !validMimeTypes.includes(file.mimetype)) {
          return callback(
            new BadRequestException(
              'Only PDF, JPG, JPEG and PNG files are allowed.',
            ),
            false,
          );
        }

        callback(null, true);
      },
    }),
  )
  async reuploadDocument(
    @CurrentUser() user: JwtUser,
    @Param('id') applicationId: string,
    @Param('documentId') documentId: string,
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file) {
      throw new BadRequestException('Please select a valid document.');
    }

    const userId = user.id || user.sub;
    const schoolId = user.schoolId;

    if (!userId || !schoolId) {
      unlinkSync(file.path);
      throw new BadRequestException(
        'Invalid user or institution context.',
      );
    }

    try {
      const document =
        await this.admissionsService.reuploadApplicantDocument(
          schoolId,
          userId,
          applicationId,
          documentId,
          {
            fileName: file.originalname,
            fileUrl: `/uploads/admissions/${file.filename}`,
            mimeType: file.mimetype,
            fileSize: file.size,
          },
        );

      return {
        success: true,
        message: 'Document re-uploaded successfully.',
        document,
      };
    } catch (error) {
      try {
        unlinkSync(file.path);
      } catch {
        // Preserve the original error.
      }

      throw error;
    }
  }

  // Upload a new admission document.
  @Post(':id/documents')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: uploadDirectory,
        filename: (_req, file, callback) => {
          const extension = extname(file.originalname).toLowerCase();
          callback(null, `${randomUUID()}${extension}`);
        },
      }),
      limits: {
        fileSize: 10 * 1024 * 1024,
        files: 1,
      },
      fileFilter: (_req, file, callback) => {
        const extension = extname(file.originalname).toLowerCase();
        const validMimeTypes = allowedMimeTypes[extension];

        if (!validMimeTypes || !validMimeTypes.includes(file.mimetype)) {
          return callback(
            new BadRequestException(
              'Only PDF, JPG, JPEG and PNG files are allowed.',
            ),
            false,
          );
        }

        callback(null, true);
      },
    }),
  )
  async uploadDocument(
    @CurrentUser() user: JwtUser,
    @Param('id') applicationId: string,
    @UploadedFile() file: Express.Multer.File,
    @Req() req: any,
  ) {
    if (!file) {
      throw new BadRequestException('Please select a valid document.');
    }

    const userId = user.id || user.sub;
    const schoolId = user.schoolId;

    if (!userId || !schoolId) {
      unlinkSync(file.path);
      throw new BadRequestException(
        'Invalid user or institution context.',
      );
    }

    try {
      const document =
        await this.admissionsService.uploadApplicantDocument(
          schoolId,
          userId,
          applicationId,
          {
            documentType: req.body?.documentType,
            fileName: file.originalname,
            fileUrl: `/uploads/admissions/${file.filename}`,
            mimeType: file.mimetype,
            fileSize: file.size,
          },
        );

      return {
        success: true,
        message: 'Admission document uploaded successfully.',
        document,
      };
    } catch (error) {
      try {
        unlinkSync(file.path);
      } catch {
        // Preserve the original error.
      }

      throw error;
    }
  }
}
