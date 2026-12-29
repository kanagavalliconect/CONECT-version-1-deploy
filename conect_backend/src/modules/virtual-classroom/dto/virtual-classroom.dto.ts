import {
  IsBoolean,
  IsDateString,
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class CreateVirtualClassroomDto {
  @IsString()
  classRoomId!: string;

  @IsString()
  subjectId!: string;

  @IsOptional()
  @IsString()
  teacherId?: string;

  @IsString()
  @MaxLength(160)
  title!: string;

  @IsOptional()
  @IsString()
  @MaxLength(4000)
  description?: string;

  @IsDateString()
  startsAt!: string;

  @IsInt()
  @Min(15)
  @Max(240)
  durationMinutes!: number;

  @IsOptional()
  @IsBoolean()
  waitingRoomEnabled?: boolean;

  @IsOptional()
  @IsBoolean()
  recordingEnabled?: boolean;
}

export class RescheduleVirtualClassroomDto {
  @IsDateString()
  startsAt!: string;

  @IsInt()
  @Min(15)
  @Max(240)
  durationMinutes!: number;
}

export class CreateVirtualClassroomMessageDto {
  @IsString()
  @MaxLength(2000)
  content!: string;
}

export class CreateVirtualClassroomResourceDto {
  @IsString()
  @MaxLength(160)
  title!: string;

  @IsString()
  @MaxLength(255)
  fileName!: string;

  @IsString()
  @MaxLength(2048)
  fileUrl!: string;

  @IsOptional()
  @IsString()
  @MaxLength(120)
  mimeType?: string;
}

export class CreateVirtualClassroomPollDto {
  @IsString()
  @MaxLength(500)
  question!: string;

  @IsString({ each: true })
  options!: string[];
}

export class AnswerVirtualClassroomPollDto {
  @IsString()
  @MaxLength(500)
  answer!: string;
}
