import {
  IsArray,
  IsEnum,
  IsNumber,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';

export class CreateCaseDto {
  @IsString()
  studentId: string;

  @IsString()
  title: string;

  @IsString()
  description: string;

  @IsString()
  place: string;

  @IsString()
  incidentDate: string;

  @IsString()
  @IsOptional()
  category?: string;

  @IsString()
  @IsOptional()
  severity?: string;

  @IsArray()
  @IsOptional()
  attachmentUrls?: string[];
}

export class ReviewCaseDto {
  @IsEnum(['APPROVE', 'REJECT', 'REQUEST_INFO'] as const)
  decision: 'APPROVE' | 'REJECT' | 'REQUEST_INFO';

  @IsString()
  @IsOptional()
  remarks?: string;
}

export class AddActionDto {
  @IsEnum([
    'WARNING',
    'SUSPENSION',
    'FINE',
    'EXPULSION',
    'COUNSELING',
    'OTHER',
  ] as const)
  type:
    'WARNING' | 'SUSPENSION' | 'FINE' | 'EXPULSION' | 'COUNSELING' | 'OTHER';

  @IsString()
  @IsOptional()
  details?: string;

  @IsNumber()
  @Min(0)
  @IsOptional()
  durationDays?: number;

  @IsNumber()
  @Min(0)
  @IsOptional()
  fineAmount?: number;
}

export class AppealDto {
  @IsString()
  reason: string;
}

export class AppealDecisionDto {
  @IsEnum(['UPHELD', 'OVERRULED'] as const)
  decision: 'UPHELD' | 'OVERRULED';
}

export class ReplyDto {
  @IsString()
  message: string;
}
