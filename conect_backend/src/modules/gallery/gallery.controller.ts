import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { GalleryService } from './gallery.service';

@Controller('gallery')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class GalleryController {
  constructor(private readonly gallery: GalleryService) {}

  @Get('categories') categories() { return this.gallery.categories(); }
  @Get('stats') stats(@CurrentUser() user: JwtUser) { return this.gallery.stats(user); }
  @Get('uploaders') uploaders(@CurrentUser() user: JwtUser) { return this.gallery.uploaders(user); }
  @Get('albums') list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.gallery.list(user, query); }
  @Post('albums') create(@CurrentUser() user: JwtUser, @Body() body: any) { return this.gallery.create(user, body); }
  @Get('albums/:id') get(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.gallery.get(user, id); }
  @Patch('albums/:id') update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.gallery.update(user, id, body); }
  @Delete('albums/:id') remove(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.gallery.remove(user, id); }
  @Patch('albums/:id/approval') approve(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.gallery.approve(user, id, body); }
  @Post('albums/:id/media')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 100 * 1024 * 1024 } }))
  upload(@CurrentUser() user: JwtUser, @Param('id') id: string, @UploadedFile() file: Express.Multer.File, @Body() body: any) {
    if (!file) throw new BadRequestException('Choose a photo or video to upload.');
    return this.gallery.upload(user, id, file, body);
  }
  @Get('media') recentMedia(@CurrentUser() user: JwtUser, @Query('type') type?: string) { return this.gallery.recentMedia(user, type); }
  @Get('media/:id') media(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.gallery.media(user, id); }
  @Delete('media/:id') removeMedia(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.gallery.removeMedia(user, id); }
}
