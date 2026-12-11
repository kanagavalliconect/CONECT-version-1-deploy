import {
  IsBoolean,
  IsISO8601,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';

const MEDIA_URL = /^\/uploads\/[A-Za-z0-9._\-\/]+$/;

export class CreateFeedPostDto {
  @IsString()
  @MaxLength(200)
  title: string;

  @IsString()
  @IsOptional()
  @MaxLength(5000)
  content?: string;

  @IsString()
  @IsOptional()
  @MaxLength(50)
  category?: string;

  @IsString()
  @IsOptional()
  @Matches(MEDIA_URL, { message: 'imageUrl must be an /uploads/ path' })
  imageUrl?: string;

  @IsString()
  @IsOptional()
  @Matches(MEDIA_URL, { message: 'videoUrl must be an /uploads/ path' })
  videoUrl?: string;

  @IsOptional()
  isBreaking?: boolean;

  @IsOptional()
  @IsBoolean()
  isPublic?: boolean;

  @IsOptional()
  @IsISO8601()
  publishedAt?: string;
}