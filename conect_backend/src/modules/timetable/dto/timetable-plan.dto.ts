import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsInt,
  IsNotEmpty,
  IsObject,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';

export class TimetableAllocationDto {
  @IsOptional() @IsString() @MaxLength(120) id?: string;
  @IsString() @IsNotEmpty() @MaxLength(120) classRoomId!: string;
  @IsOptional() @IsString() @MaxLength(160) classLabel?: string;
  @IsOptional() @IsString() @MaxLength(120) classSubjectId?: string;

  @IsInt() @Min(1) @Max(7) dayOfWeek!: number;
  @IsInt() @Min(1) @Max(16) period!: number;
  @IsString() @IsNotEmpty() @MaxLength(120) subject!: string;

  @IsOptional() @IsString() @MaxLength(120) teacherId?: string | null;
  @IsString() @Matches(/^([01]\d|2[0-3]):[0-5]\d$/) startTime!: string;
  @IsString() @Matches(/^([01]\d|2[0-3]):[0-5]\d$/) endTime!: string;
  @IsOptional() @IsString() @MaxLength(120) room?: string | null;
}

export class TimetablePlanDto {
  @IsString() @IsNotEmpty() @MaxLength(120) classRoomId!: string;
  @IsString() @IsNotEmpty() @MaxLength(32) academicYear!: string;

  @IsArray() @ArrayMinSize(1) @ArrayMaxSize(7)
  @IsInt({ each: true }) @Min(1, { each: true }) @Max(7, { each: true })
  workingDays!: number[];

  @IsObject() configuration!: Record<string, unknown>;

  @IsArray() @ArrayMaxSize(500)
  @ValidateNested({ each: true }) @Type(() => TimetableAllocationDto)
  allocations!: TimetableAllocationDto[];
}

export class TimetableEntryDto extends TimetableAllocationDto {}

export class TimetableValidationDto extends TimetableEntryDto {
  @IsOptional() @IsString() @MaxLength(120) excludeId?: string;
}

export class TimetableEntryUpdateDto {
  @IsOptional() @IsString() @IsNotEmpty() @MaxLength(120) classRoomId?: string;
  @IsOptional() @IsInt() @Min(1) @Max(7) dayOfWeek?: number;
  @IsOptional() @IsInt() @Min(1) @Max(16) period?: number;
  @IsOptional() @IsString() @IsNotEmpty() @MaxLength(120) subject?: string;
  @IsOptional() @IsString() @MaxLength(120) teacherId?: string | null;
  @IsOptional() @IsString() @Matches(/^([01]\d|2[0-3]):[0-5]\d$/) startTime?: string;
  @IsOptional() @IsString() @Matches(/^([01]\d|2[0-3]):[0-5]\d$/) endTime?: string;
  @IsOptional() @IsString() @MaxLength(120) room?: string | null;
}

