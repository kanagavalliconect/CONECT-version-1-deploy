import { IsArray, IsBoolean, IsIn, IsNumber, IsObject, IsOptional, IsString, MaxLength, Min } from 'class-validator';

export class SaveQuestionDto {
  @IsString() @MaxLength(180) title!: string;
  @IsString() @MaxLength(12000) content!: string;
  @IsString() classRoomId!: string;
  @IsString() subjectId!: string;
  @IsOptional() @IsString() chapter?: string;
  @IsOptional() @IsString() topic?: string;
  @IsOptional() @IsIn(['MCQ','TRUE_FALSE','FILL_BLANK','SHORT_ANSWER','LONG_ANSWER','MATCH','DESCRIPTIVE','DIAGRAM']) type?: string;
  @IsOptional() @IsIn(['EASY','MEDIUM','HARD']) difficulty?: string;
  @IsOptional() @IsNumber() @Min(0) marks?: number;
  @IsOptional() @IsNumber() @Min(0) negativeMarks?: number;
  @IsOptional() @IsArray() options?: unknown[];
  @IsOptional() @IsString() correctAnswer?: string;
  @IsOptional() @IsString() explanation?: string;
  @IsOptional() @IsString() attachmentUrl?: string;
  @IsOptional() @IsBoolean() isImportant?: boolean;
}

export class SaveResourceDto {
  @IsString() @MaxLength(180) title!: string;
  @IsOptional() @IsString() description?: string;
  @IsString() classRoomId!: string;
  @IsString() subjectId!: string;
  @IsOptional() @IsString() chapter?: string;
  @IsOptional() @IsString() category?: string;
  @IsOptional() @IsString() fileUrl?: string;
  @IsOptional() @IsString() externalUrl?: string;
  @IsOptional() @IsBoolean() allowDownload?: boolean;
}

export class ReviewQuestionDto {
  @IsIn(['APPROVED','REJECTED']) decision!: string;
}

export class PracticeDto {
  @IsObject() answers!: Record<string, string>;
}
