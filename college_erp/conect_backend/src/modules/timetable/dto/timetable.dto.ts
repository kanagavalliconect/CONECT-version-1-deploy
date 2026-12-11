import {
  IsString,
  IsNotEmpty,
  IsInt,
  IsBoolean,
  IsArray,
  IsOptional,
  ValidateNested,
  ArrayNotEmpty,
  Min,
  Max,
} from 'class-validator';
import { Type } from 'class-transformer';

export class SaveTimetableConfigDto {
  @IsString()
  @IsNotEmpty()
  courseOfferingId: string;

  @IsString()
  @IsNotEmpty()
  semesterId: string;

  @IsInt()
  @Min(1)
  @Max(12)
  periodsPerDay: number;

  @IsInt()
  @Min(10)
  @Max(180)
  periodDuration: number;

  @IsString()
  @IsNotEmpty()
  startTime: string;

  @IsBoolean()
  showBreaks: boolean;

  @IsArray()
  @IsString({ each: true })
  workingDays: string[];
}

export class TimetableEntryDto {
  @IsString()
  @IsNotEmpty()
  dayOfWeek: string;

  @IsInt()
  @Min(1)
  period: number;

  @IsString()
  @IsNotEmpty()
  subjectId: string;

  @IsOptional()
  @IsString()
  staffId?: string;

  @IsOptional()
  @IsString()
  room?: string;
}

export class SaveTimetableDto {
  @IsString()
  @IsNotEmpty()
  courseOfferingId: string;

  @IsString()
  @IsNotEmpty()
  semesterId: string;

  @IsArray()
  @ArrayNotEmpty()
  @ValidateNested({ each: true })
  @Type(() => TimetableEntryDto)
  entries: TimetableEntryDto[];
}
