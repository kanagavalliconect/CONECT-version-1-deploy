import {
  IsArray,
  IsBoolean,
  IsEnum,
  IsInt,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';
import { Transform } from 'class-transformer';

const toBool = ({ value }: { value: unknown }) =>
  value === true || value === 'true' || value === 1 || value === '1';
const toInt = ({ value }: { value: unknown }) => {
  if (value === undefined || value === null || value === '') return undefined;
  const n = parseInt(String(value), 10);
  return Number.isNaN(n) ? value : n;
};

export class CreateHomeworkDto {
  @IsString()
  courseOfferingId: string;

  @IsString()
  semesterId: string;

  @IsString()
  subjectId: string;

  @IsString()
  title: string;

  @IsString()
  description: string;

  @IsString()
  @IsOptional()
  instructions?: string;

  @IsString()
  dueDate: string;

  @IsString()
  @IsOptional()
  closeAt?: string;

  @IsBoolean()
  @IsOptional()
  @Transform(toBool)
  allowLate?: boolean;

  @IsInt()
  @Min(0)
  @IsOptional()
  @Transform(toInt)
  latePenaltyPercent?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  @Transform(toInt)
  maxResubmits?: number;

  @IsEnum(['DRAFT', 'PUBLISHED'] as const)
  @IsOptional()
  status?: 'DRAFT' | 'PUBLISHED';

  @IsArray()
  @IsOptional()
  attachmentUrls?: string[];
}

export class UpdateHomeworkDto {
  @IsString()
  @IsOptional()
  title?: string;

  @IsString()
  @IsOptional()
  description?: string;

  @IsString()
  @IsOptional()
  instructions?: string;

  @IsString()
  @IsOptional()
  dueDate?: string;

  @IsString()
  @IsOptional()
  closeAt?: string;

  @IsBoolean()
  @IsOptional()
  @Transform(toBool)
  allowLate?: boolean;

  @IsInt()
  @Min(0)
  @IsOptional()
  @Transform(toInt)
  latePenaltyPercent?: number;

  @IsInt()
  @Min(0)
  @IsOptional()
  @Transform(toInt)
  maxResubmits?: number;

  @IsArray()
  @IsOptional()
  attachmentUrls?: string[];
}

export class SubmitHomeworkDto {
  @IsString()
  @IsOptional()
  content?: string;

  @IsArray()
  @IsOptional()
  attachmentUrls?: string[];
}

export class GradeSubmissionDto {
  @IsString()
  @IsOptional()
  grade?: string;

  @IsString()
  @IsOptional()
  feedback?: string;

  @IsEnum(['GRADED', 'RETURNED'] as const)
  @IsOptional()
  status?: 'GRADED' | 'RETURNED';
}
