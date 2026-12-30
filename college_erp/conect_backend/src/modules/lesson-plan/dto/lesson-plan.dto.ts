import {
  IsString,
  IsOptional,
  IsEnum,
  IsDateString,
  IsInt,
  IsPositive,
  IsArray,
  ValidateNested,
  IsNotEmpty,
} from 'class-validator';
import { Type, Transform } from 'class-transformer';
import {
  LessonPlanApprovalStatus,
  LessonPlanExecutionStatus,
} from '@prisma/client';

export class LessonPlanObjectiveDto {
  @IsString()
  @IsNotEmpty()
  description: string;

  @IsInt()
  @IsPositive()
  @IsOptional()
  order?: number;
}

export class LessonPlanResourceDto {
  @IsString()
  @IsNotEmpty()
  title: string;

  @IsString()
  @IsOptional()
  type?: string;

  @IsString()
  @IsOptional()
  url?: string;
}

export class LessonPlanActivityDto {
  @IsString()
  @IsNotEmpty()
  title: string;

  @IsString()
  @IsOptional()
  description?: string;

  @IsInt()
  @IsPositive()
  @IsOptional()
  order?: number;
}

export class LessonPlanAssessmentDto {
  @IsString()
  @IsOptional()
  type?: string;

  @IsString()
  @IsOptional()
  description?: string;

  @IsInt()
  @IsPositive()
  @IsOptional()
  marks?: number;
}

export class CreateLessonPlanDto {
  @IsString()
  @IsNotEmpty()
  academicYearId: string;

  @IsString()
  @IsOptional()
  termId?: string;

  @IsString()
  @IsNotEmpty()
  courseOfferingId: string;

  @IsString()
  @IsNotEmpty()
  semesterId: string;

  @IsString()
  @IsNotEmpty()
  subjectId: string;

  @IsOptional()
  batchDivision?: string;

  @IsString()
  @IsOptional()
  unit?: string;

  @IsString()
  @IsOptional()
  chapter?: string;

  @IsString()
  @IsNotEmpty()
  topic: string;

  @IsString()
  @IsOptional()
  lessonTitle?: string;

  @IsString()
  @IsOptional()
  learningObjectives?: string;

  @IsString()
  @IsOptional()
  previousKnowledge?: string;

  @IsString()
  @IsOptional()
  teachingMethodology?: string;

  @IsString()
  @IsOptional()
  teachingAids?: string;

  @IsString()
  @IsOptional()
  learningMaterials?: string;

  @IsString()
  @IsOptional()
  classroomActivities?: string;

  @IsString()
  @IsOptional()
  studentActivities?: string;

  @IsString()
  @IsOptional()
  homework?: string;

  @IsString()
  @IsOptional()
  assessmentMethod?: string;

  @IsString()
  @IsOptional()
  expectedLearningOutcomes?: string;

  @IsDateString()
  @IsNotEmpty()
  plannedStartDate: string;

  @IsDateString()
  @IsNotEmpty()
  plannedEndDate: string;

  @IsInt()
  @IsPositive()
  @IsOptional()
  numberOfPeriods?: number;

  @IsString()
  @IsOptional()
  referenceMaterials?: string;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => LessonPlanObjectiveDto)
  @IsOptional()
  objectives?: LessonPlanObjectiveDto[];

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => LessonPlanResourceDto)
  @IsOptional()
  resources?: LessonPlanResourceDto[];

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => LessonPlanActivityDto)
  @IsOptional()
  activities?: LessonPlanActivityDto[];

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => LessonPlanAssessmentDto)
  @IsOptional()
  assessments?: LessonPlanAssessmentDto[];
}

export class UpdateLessonPlanDto extends CreateLessonPlanDto {
  @IsString()
  @IsOptional()
  id: string;
}

export class LessonPlanQueryDto {
  @IsString()
  @IsOptional()
  search?: string;

  @IsString()
  @IsOptional()
  academicYearId?: string;

  @IsString()
  @IsOptional()
  termId?: string;

  @IsString()
  @IsOptional()
  departmentId?: string;

  @IsString()
  @IsOptional()
  courseOfferingId?: string;

  @IsString()
  @IsOptional()
  semesterId?: string;

  @IsString()
  @IsOptional()
  subjectId?: string;

  @IsString()
  @IsOptional()
  staffId?: string;

  @IsEnum(LessonPlanApprovalStatus)
  @IsOptional()
  approvalStatus?: LessonPlanApprovalStatus;

  @IsEnum(LessonPlanExecutionStatus)
  @IsOptional()
  executionStatus?: LessonPlanExecutionStatus;

  @IsDateString()
  @IsOptional()
  startDate?: string;

  @IsDateString()
  @IsOptional()
  endDate?: string;

  @Transform(({ value }) => value == null ? value : parseInt(value, 10))
  @IsInt()
  @IsPositive()
  @IsOptional()
  page?: number;

  @Transform(({ value }) => value == null ? value : parseInt(value, 10))
  @IsInt()
  @IsPositive()
  @IsOptional()
  take?: number;
}

export class ApproveLessonPlanDto {
  @IsEnum(LessonPlanApprovalStatus)
  status: LessonPlanApprovalStatus;

  @IsString()
  @IsOptional()
  remarks?: string;
}

export class LessonPlanProgressDto {
  @IsEnum(LessonPlanExecutionStatus)
  status: LessonPlanExecutionStatus;

  @IsString()
  @IsOptional()
  teachingNotes?: string;

  @IsString()
  @IsOptional()
  studentUnderstanding?: string;

  @IsString()
  @IsOptional()
  learningDifficulties?: string;

  @IsDateString()
  @IsOptional()
  actualCompletionDate?: string;
}
