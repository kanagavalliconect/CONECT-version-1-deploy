import { IsArray, IsDateString, IsInt, IsNotEmpty, IsObject, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';

export class SaveLessonPlanDto {
  @IsString() @IsNotEmpty() classRoomId!: string;
  @IsString() @IsNotEmpty() subjectId!: string;
  @IsString() @IsNotEmpty() academicYear!: string;
  @IsOptional() @IsString() term?: string;
  @IsOptional() @IsString() unitName?: string;
  @IsOptional() @IsString() chapterName?: string;
  @IsString() @IsNotEmpty() @MaxLength(250) topic!: string;
  @IsString() @IsNotEmpty() @MaxLength(250) title!: string;
  @IsObject() content!: Record<string, unknown>;
  @IsOptional() @IsArray() @IsString({ each: true }) attachmentUrls?: string[];
  @IsDateString() plannedStartDate!: string;
  @IsDateString() plannedEndDate!: string;
  @IsOptional() @IsInt() @Min(1) @Max(40) periods?: number;
}

export class ReviewLessonPlanDto {
  @IsString() decision!: 'APPROVED' | 'REVISION_REQUESTED' | 'REJECTED';
  @IsOptional() @IsString() remarks?: string;
}

export class UpdateLessonProgressDto {
  @IsString() status!: 'IN_PROGRESS' | 'COMPLETED';
  @IsOptional() @IsString() teachingNotes?: string;
  @IsOptional() @IsString() studentUnderstanding?: string;
  @IsOptional() @IsString() learningDifficulties?: string;
}

export class CreateLessonHomeworkDto {
  @IsString() @IsNotEmpty() @MaxLength(150) title!: string;
  @IsString() @IsNotEmpty() @MaxLength(5000) description!: string;
  @IsDateString() dueDate!: string;
}

export class LessonPlanTemplateDto {
  @IsString() @IsNotEmpty() @MaxLength(100) name!: string;
  @IsOptional() @IsString() description?: string;
  @IsObject() content!: Record<string, unknown>;
}

export class LessonPlanTermDto {
  @IsString() @IsNotEmpty() @MaxLength(20) academicYear!: string;
  @IsString() @IsNotEmpty() @MaxLength(100) name!: string;
  @IsDateString() startDate!: string;
  @IsDateString() endDate!: string;
  @IsOptional() @IsDateString() submissionDeadline?: string;
}
