
import {
  BadGatewayException,
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
  ServiceUnavailableException,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { IsOptional, IsString, Length } from 'class-validator';
import { FeedsService } from './feeds.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { v2 as cloudinary } from 'cloudinary';
import { StorageEngine } from 'multer';
import { createWriteStream } from 'node:fs';
import { unlink } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { feedR2Storage } from './r2-storage.service';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

// Stream video bytes from the multipart request straight to Cloudinary.
// Multer's default memory storage buffers the entire video in `file.buffer`.
const cloudinaryStreamStorage: StorageEngine = {
  _handleFile(_request, file, callback) {
    let size = 0;
    let finished = false;
    const finish = (
      error?: Error | null,
      info?: Partial<Express.Multer.File>,
    ) => {
      if (finished) return;
      finished = true;
      callback(error, info);
    };

    file.stream.on('data', (chunk: Buffer) => {
      size += chunk.length;
    });

    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;
    if (!cloudName || !apiKey || !apiSecret) {
      return finish(
        new ServiceUnavailableException(
          'Video upload is not configured. Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET in conect_backend/.env, then restart the backend.',
        ),
      );
    }

    // Configure lazily: controller modules load before ConfigModule reads .env.
    cloudinary.config({
      cloud_name: cloudName,
      api_key: apiKey,
      api_secret: apiSecret,
    });

    let uploadStream: ReturnType<typeof cloudinary.uploader.upload_stream>;
    try {
      uploadStream = cloudinary.uploader.upload_stream(
        {
          resource_type: 'auto',
          folder: 'conect_feed',
        },
        (error, result) => {
          if (error) {
            return finish(
              new BadGatewayException(`Video upload failed: ${error.message}`),
            );
          }
          if (!result?.secure_url) {
            return finish(
              new BadGatewayException('Cloudinary did not return a media URL.'),
            );
          }

          finish(null, {
            size,
            publicUrl: result.secure_url,
            publicId: result.public_id,
            resourceType: result.resource_type,
            format: result.format,
            duration: result.duration,
          } as Partial<Express.Multer.File>);
        },
      );
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      return finish(new BadGatewayException(`Video upload failed: ${message}`));
    }

    file.stream.once('error', (error) => {
      uploadStream.destroy(error);
      finish(new BadGatewayException(`Video upload failed: ${error.message}`));
    });
    uploadStream.once('error', (error) =>
      finish(new BadGatewayException(`Video upload failed: ${error.message}`)),
    );
    file.stream.pipe(uploadStream);
  },

  _removeFile(_request, _file, callback) {
    callback(null);
  },
};

// Spool each incoming video to a temporary file first so the S3-compatible
// PutObject call has a known content length without buffering it in memory.
const feedMediaStorage: StorageEngine = {
  _handleFile(request: any, file, callback) {
    let useR2: boolean;
    try {
      useR2 = feedR2Storage.hasConfiguration();
    } catch (error) {
      callback(error as Error);
      return;
    }
    if (!useR2) {
      callback(new ServiceUnavailableException('Cloudflare R2 is not configured.'));
      return;
    }

    const temporaryPath = join(tmpdir(), `conect-feed-${randomUUID()}`);
    const output = createWriteStream(temporaryPath, { flags: 'wx' });
    let size = 0;
    let finished = false;
    const cleanup = () => unlink(temporaryPath).catch(() => undefined);
    const fail = (error: Error) => {
      if (finished) return;
      finished = true;
      output.destroy();
      void cleanup().finally(() => callback(error));
    };

    file.stream.on('data', (chunk: Buffer) => {
      size += chunk.length;
    });
    file.stream.once('error', fail);
    output.once('error', fail);
    output.once('finish', () => {
      void (async () => {
        try {
          const publicUrl = await feedR2Storage.uploadFile({
            path: temporaryPath,
            ownerId: String(request.user?.id ?? 'user'),
            originalName: file.originalname,
            contentType: file.mimetype,
            contentLength: size,
          });
          await cleanup();
          if (finished) return;
          finished = true;
          callback(null, {
            size,
            publicUrl,
            mimetype: file.mimetype,
            originalname: file.originalname,
          } as Partial<Express.Multer.File>);
        } catch (error) {
          fail(error as Error);
        }
      })();
    });
    file.stream.pipe(output);
  },

  _removeFile(_request, file: Express.Multer.File, callback) {
    if (!file.path) {
      callback(null);
      return;
    }
    void unlink(file.path).then(() => callback(null)).catch(() => callback(null));
  },
};

class CreatePostDto {
  @IsString()
  @Length(1, 2000)
  content: string;

  @IsOptional()
  @IsString()
  title?: string;

  @IsOptional()
  @IsString()
  category?: string;

  @IsOptional()
  @IsString()
  hashtags?: string;

  @IsOptional()
  @IsString()
  mediaUrl?: string;
}

class ReactDto {
  @IsString()
  @Length(2, 20)
  type: string;
}

class CommentDto {
  @IsString()
  @Length(1, 1000)
  content: string;

  @IsOptional()
  @IsString()
  parentId?: string;
}

@Controller('feeds')
@UseGuards(JwtAuthGuard, ModuleAccessGuard)
@RequireModule('feed')
export class FeedsController {
  constructor(private readonly feeds: FeedsService) {}

  // ---------------------------------------------------------
  // GLOBAL FEED
  // GET /feeds
  // ---------------------------------------------------------

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query('category') category?: string,
    @Query('cursor') cursor?: string,
    @Query('limit') limitRaw?: string,
  ) {
    const parsed = limitRaw ? parseInt(limitRaw, 10) : NaN;

    const limit =
      Number.isFinite(parsed) && parsed > 0 && parsed <= 50
        ? parsed
        : 20;

    return this.feeds.list(user, category, cursor, limit);
  }

  // ---------------------------------------------------------
  // CREATE POST
  // POST /feeds
  // ---------------------------------------------------------

  @Post()
  async createPost(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreatePostDto,
  ) {
    let mediaUrl: string | undefined;
    if (dto.mediaUrl) {
      const submittedMediaUrl = dto.mediaUrl.trim();
      if (submittedMediaUrl.startsWith('data:')) {
        mediaUrl = await feedR2Storage.uploadDataUri(
          submittedMediaUrl,
          user.id,
          'feeds',
          'post-image',
        );
      } else {
        // Videos are uploaded by /feeds/upload-video before post creation.
        // That endpoint returns a public URL, which should be saved directly
        // instead of being parsed as an image data URI.
        try {
          const parsedMediaUrl = new URL(submittedMediaUrl);
          if (!['http:', 'https:'].includes(parsedMediaUrl.protocol)) {
            throw new Error('Unsupported media URL protocol');
          }
          mediaUrl = parsedMediaUrl.toString();
        } catch {
          throw new BadRequestException('Post media URL is invalid');
        }
      }
    }
    return this.feeds.createPost(
      user,
      dto.content,
      dto.title,
      dto.category,
      dto.hashtags,
      mediaUrl,
    );
  }

  // ---------------------------------------------------------
  // UPLOAD MEDIA
  // POST /feeds/upload-video
  // ---------------------------------------------------------

  @Post('upload-video')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: feedMediaStorage,
      fileFilter: (request, file, callback) => {
        const role = String(request.user?.role ?? '').toUpperCase();
        // Keep College and platform-admin upload behavior unchanged. School
        // roles can upload only formats supported by the School feed player.
        if (role.startsWith('COLLEGE_') || role === 'SUPER_ADMIN') {
          return callback(null, true);
        }

        const extension = file.originalname.toLowerCase().split('.').pop();
        const allowedMimeTypes: Record<string, string[]> = {
          mp4: ['video/mp4'],
          mov: ['video/quicktime', 'video/x-quicktime'],
          webm: ['video/webm'],
          avi: ['video/x-msvideo', 'video/avi'],
        };
        const acceptedTypes = extension ? allowedMimeTypes[extension] : null;
        if (!acceptedTypes || !acceptedTypes.includes(file.mimetype.toLowerCase())) {
          return callback(
            new BadRequestException(
              'School feed videos must be MP4, MOV, WEBM, or AVI files.',
            ),
            false,
          );
        }
        callback(null, true);
      },
    }),
  )
  async uploadVideo(
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file || !('publicUrl' in file)) {
      throw new BadRequestException('Please select a media file');
    }
    const uploaded = file as Express.Multer.File & {
      publicUrl: string;
      publicId: string;
      resourceType: string;
      format: string;
      duration?: number;
    };

    return {
      publicUrl: uploaded.publicUrl,
      publicId: uploaded.publicId,
      resourceType: uploaded.resourceType,
      format: uploaded.format,
      duration: uploaded.duration,
    };
  }

  // ---------------------------------------------------------
  // SAVED POSTS
  // GET /feeds/saved
  // ---------------------------------------------------------

  @Get('saved')
  getSaved(@CurrentUser() user: JwtUser) {
    return this.feeds.getSavedPosts(user);
  }

  @Get(':id')
  getById(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feeds.getById(user, id);
  }

  // ---------------------------------------------------------
  // UPDATE POST
  // POST /feeds/:id
  // ---------------------------------------------------------

  @Post(':id')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: Partial<CreatePostDto>,
  ) {
    return this.feeds.updatePost(user, id, dto);
  }

  // ---------------------------------------------------------
  // DELETE POST
  // DELETE /feeds/:id
  // ---------------------------------------------------------

  @Delete(':id')
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.feeds.deletePost(user, id);
  }

  // ---------------------------------------------------------
  // REACT
  // POST /feeds/:id/react
  // ---------------------------------------------------------

  @Post(':id/react')
  react(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ReactDto,
  ) {
    return this.feeds.react(user, id, dto.type);
  }

  // ---------------------------------------------------------
  // REMOVE REACTION
  // DELETE /feeds/:id/react
  // ---------------------------------------------------------

  @Delete(':id/react')
  unreact(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.feeds.unreact(user, id);
  }

  // ---------------------------------------------------------
  // SAVE / UNSAVE
  // POST /feeds/:id/save
  // ---------------------------------------------------------

  @Post(':id/save')
  toggleSave(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.feeds.toggleSave(user, id);
  }

  // ---------------------------------------------------------
  // LIST COMMENTS
  // GET /feeds/:id/comments
  // ---------------------------------------------------------

  @Get(':id/comments')
  listComments(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.feeds.listComments(user, id);
  }

  // ---------------------------------------------------------
  // ADD COMMENT / REPLY
  // POST /feeds/:id/comments
  // ---------------------------------------------------------

  @Post(':id/comments')
  addComment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: CommentDto,
  ) {
    return this.feeds.addComment(
      user,
      id,
      dto.content,
      dto.parentId,
    );
  }
}
