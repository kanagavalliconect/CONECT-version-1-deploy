import {
  IsArray,
  IsDateString,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  Min,
  IsIn,
  IsEnum,
} from 'class-validator';
import { Transform } from 'class-transformer';

export enum SubstitutionStatus {
  ASSIGNED = 'ASSIGNED',
  CANCELLED = 'CANCELLED',
  COMPLETED = 'COMPLETED',
}

export class CreateSubstitutionDto {
  @IsString() @IsNotEmpty() courseOfferingId: string;
  @IsString() @IsNotEmpty() semesterId: string;
  @IsString() @IsNotEmpty() subjectId: string;
  @IsDateString() date: string;
  @IsInt() @Min(1) @Max(12) period: number;
  @IsString() @IsNotEmpty() originalStaffId: string;
  @IsString() @IsNotEmpty() substituteStaffId: string;
  @IsOptional() @IsString() reason?: string;
}

// ── List / query DTO ──────────────────────────────────────────────
export class ListSubstitutionsDto {
  @IsOptional()
  @IsDateString()
  fromDate?: string;

  @IsOptional()
  @IsDateString()
  toDate?: string;

  @IsOptional()
  @IsDateString()
  date?: string;

  @IsOptional()
  @IsIn(['ASSIGNED', 'CANCELLED', 'COMPLETED'])
  status?: SubstitutionStatus;

  @IsOptional()
  @IsString()
  staffId?: string; // filter by original or substitute staff

  @IsOptional()
  @IsString()
  courseOfferingId?: string;

  @IsOptional()
  @IsString()
  semesterId?: string;

  @Transform(({ value }) => (value === '' || value === undefined ? undefined : parseInt(value, 10)))
  @IsInt()
  @Min(1)
  @IsOptional()
  page?: number = 1;

  @Transform(({ value }) => (value === '' || value === undefined ? undefined : parseInt(value, 10)))
  @IsInt()
  @Min(1)
  @Max(100)
  @IsOptional()
  limit?: number = 20;
}

// ── Dropdown option DTOs ──────────────────────────────────────────
export class StaffOptionDto {
  @IsString() id: string;
  @IsString() name: string;
  @IsString() employeeId?: string;
}

export class SubjectOptionDto {
  @IsString() id: string;
  @IsString() name: string;
  @IsString() code: string;
}

// ── Timetable slot (scheduled class) for a date/period ────────────
export class TimetableSlotDto {
  @IsString() subjectId: string;
  @IsString() subjectName: string;
  @IsString() subjectCode: string;
  @IsString() staffId: string;
  @IsString() staffName: string;
  @IsInt() period: number;
  @IsString() dayOfWeek: string;
  @IsOptional() @IsString() courseOfferingId?: string;
  @IsOptional() @IsString() courseName?: string;
  @IsOptional() @IsString() courseCode?: string;
  @IsOptional() @IsString() departmentId?: string;
  @IsOptional() @IsString() semesterId?: string;
}

// ── Standardized paginated response ───────────────────────────────
export class SubstitutionResponseDto {
  @IsString() id: string;
  @IsString() date: string;
  @IsInt() period: number;
  @IsString() status: string;
  @IsString() subjectName: string;
  @IsString() subjectCode: string;
  @IsString() originalTeacher: string;
  @IsString() substituteTeacher: string;
  @IsOptional() @IsString() reason?: string;
  @IsString() createdAt: string;
}

export class SubstitutionsPageDto {
  @IsInt() total: number;
  @IsInt() page: number;
  @IsInt() limit: number;
  @IsInt() totalPages: number;
  @IsArray() items: SubstitutionResponseDto[];
}

// ── Substitute Coverage Report ─────────────────────────────────────
export class SubstituteCoverageReportQueryDto {
  @IsOptional()
  @IsDateString()
  fromDate?: string;

  @IsOptional()
  @IsDateString()
  toDate?: string;

  @IsOptional()
  @IsDateString()
  date?: string;

  @IsOptional()
  @IsString()
  courseOfferingId?: string;

  @IsOptional()
  @IsString()
  semesterId?: string;

  @IsOptional()
  @IsString()
  subjectId?: string;

  @IsOptional()
  @IsString()
  staffId?: string; // filter by substitute or original staff
}

export class SubstituteCoverageReportItemDto {
  @IsString() date: string;
  @IsString() courseOfferingId: string;
  @IsString() courseOfferingName: string;
  @IsString() semesterId: string;
  @IsString() semesterName: string;
  @IsInt() period: number;
  @IsString() subjectId: string;
  @IsString() subjectName: string;
  @IsString() subjectCode: string;
  @IsString() scheduledTeacherId: string;
  @IsString() scheduledTeacherName: string;
  @IsString() coverTeacherId: string;
  @IsString() coverTeacherName: string;
  @IsString() attendanceMarkedBy: string;
  @IsString() attendanceMarkedByName: string;
  @IsInt() totalStudents: number;
  @IsInt() presentCount: number;
  @IsInt() absentCount: number;
  @IsInt() lateCount: number;
}

export class SubstituteCoverageReportDto {
  @IsArray() items: SubstituteCoverageReportItemDto[];
  @IsInt() total: number;
}

