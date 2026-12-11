import { IsArray, IsInt, IsOptional, IsString, Min } from 'class-validator';

// ── Exam event (parent) ──────────────────────────────────────────────
export class CreateExamDto {
  @IsString()
  courseOfferingId: string;

  @IsString()
  semesterId: string;

  @IsString()
  name: string;

  @IsString()
  @IsOptional()
  type?: string;
}

export class UpdateExamDto {
  @IsString()
  @IsOptional()
  name?: string;

  @IsString()
  @IsOptional()
  type?: string;
}

// ── Exam paper (per-subject child) ───────────────────────────────────
export class CreatePaperDto {
  @IsString()
  @IsOptional()
  subjectId?: string;

  @IsString()
  examDate: string;

  @IsString()
  @IsOptional()
  startTime?: string;

  @IsInt()
  @Min(1)
  @IsOptional()
  durationMins?: number;

  @IsInt()
  @Min(1)
  @IsOptional()
  totalMarks?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  passingMarks?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  internalMaxMarks?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  practicalMaxMarks?: number;

  @IsString()
  @IsOptional()
  room?: string;
}

export class UpdatePaperDto {
  @IsString()
  @IsOptional()
  subjectId?: string;

  @IsString()
  @IsOptional()
  examDate?: string;

  @IsString()
  @IsOptional()
  startTime?: string;

  @IsInt()
  @Min(1)
  @IsOptional()
  durationMins?: number;

  @IsInt()
  @Min(1)
  @IsOptional()
  totalMarks?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  passingMarks?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  internalMaxMarks?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  practicalMaxMarks?: number;

  @IsString()
  @IsOptional()
  room?: string;
}

// ── Marks (per paper) ────────────────────────────────────────────────
export class SaveMarksDto {
  @IsArray()
  marks: Array<{
    studentId: string;
    marksObtained?: number;
    internalMarks?: number | null;
    practicalMarks?: number | null;
    externalMarks?: number | null;
  }>;
}

export class GradeScaleDto {
  @IsString()
  name: string;

  @IsInt()
  @Min(0)
  minMarks: number;

  @IsInt()
  @Min(0)
  maxMarks: number;

  @IsString()
  grade: string;

  @IsOptional()
  points?: number;
}
