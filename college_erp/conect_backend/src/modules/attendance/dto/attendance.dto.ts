import {
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Min,
  Max,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

export const ATTENDANCE_STATUSES = [
  'PRESENT',
  'ABSENT',
  'LATE',
  'LEAVE',
] as const;

export class AttendanceRecordDto {
  @IsString()
  @IsNotEmpty()
  studentId: string;

  @IsString()
  @IsIn(ATTENDANCE_STATUSES as unknown as string[])
  status: string;

  @IsOptional()
  @IsString()
  checkIn?: string;

  @IsOptional()
  @IsString()
  checkOut?: string;
}

export class MarkDailyDto {
  @IsString()
  @IsNotEmpty()
  courseOfferingId: string;

  @IsString()
  @IsNotEmpty()
  semesterId: string;

  @IsString()
  @IsNotEmpty()
  date: string;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => AttendanceRecordDto)
  records: AttendanceRecordDto[];
}

export class MarkPeriodDto {
  @IsString()
  @IsNotEmpty()
  courseOfferingId: string;

  @IsString()
  @IsNotEmpty()
  semesterId: string;

  @IsString()
  @IsNotEmpty()
  subjectId: string;

  @IsString()
  @IsNotEmpty()
  date: string;

  @IsInt()
  @Min(1)
  @Max(12)
  period: number;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => AttendanceRecordDto)
  records: AttendanceRecordDto[];
}

export class SaveAttendanceSettingsDto {
  @IsString()
  @IsIn(['DAILY', 'PERIOD', 'HYBRID'])
  mode: string;

  @IsInt()
  @Min(1)
  @Max(12)
  periodsPerDay: number;

  @IsInt()
  @Min(0)
  @Max(100)
  minEligibility: number;

  @IsInt()
  @Min(0)
  @Max(100)
  earlyWarning: number;

  @IsInt()
  @Min(0)
  @Max(120)
  graceMins: number;

  @IsString()
  @IsNotEmpty()
  lateRule: string;

  @IsBoolean()
  odAsPresent: boolean;

  @IsBoolean()
  autoSmsAbsence: boolean;
}
