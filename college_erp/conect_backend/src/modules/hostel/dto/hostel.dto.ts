import {
  IsArray,
  IsBoolean,
  IsDateString,
  IsEnum,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsString,
  Min,
} from 'class-validator';

export class CreateHostelDto {
  @IsString()
  @IsNotEmpty()
  name: string;

  @IsString()
  @IsNotEmpty()
  type: string; // 'BOYS' | 'GIRLS'

  @IsString()
  @IsNotEmpty()
  address: string;

  @IsString()
  @IsOptional()
  wardenName?: string;

  @IsString()
  @IsOptional()
  contactNo?: string;
}

export class UpdateHostelDto {
  @IsString()
  @IsOptional()
  name?: string;

  @IsString()
  @IsOptional()
  type?: string;

  @IsString()
  @IsOptional()
  address?: string;

  @IsString()
  @IsOptional()
  wardenName?: string;

  @IsString()
  @IsOptional()
  contactNo?: string;

  @IsBoolean()
  @IsOptional()
  isActive?: boolean;
}

export class CreateRoomDto {
  @IsString()
  @IsNotEmpty()
  roomNumber: string;

  @IsNumber()
  @Min(0)
  floor: number;

  @IsNumber()
  @Min(1)
  capacity: number;

  @IsString()
  @IsOptional()
  status?: string;
}

export class UpdateRoomDto {
  @IsString()
  @IsOptional()
  roomNumber?: string;

  @IsNumber()
  @Min(0)
  @IsOptional()
  floor?: number;

  @IsNumber()
  @Min(1)
  @IsOptional()
  capacity?: number;

  @IsString()
  @IsOptional()
  status?: string;
}

export class CreateBedDto {
  @IsString()
  @IsNotEmpty()
  bedNumber: string;

  @IsString()
  @IsNotEmpty()
  roomId: string;
}

export class AllotBedDto {
  @IsString()
  @IsNotEmpty()
  studentId: string;

  @IsString()
  @IsNotEmpty()
  hostelId: string;

  @IsString()
  @IsNotEmpty()
  roomId: string;

  @IsString()
  @IsNotEmpty()
  bedId: string;

  @IsDateString()
  allotmentDate: string;
}

export class VacateBedDto {
  @IsString()
  @IsNotEmpty()
  allotmentId: string;
}

export class CreateApplicationDto {
  @IsString()
  @IsNotEmpty()
  hostelType: string; // 'BOYS' | 'GIRLS'

  @IsString()
  @IsOptional()
  hostelId?: string;
}

export class ReviewApplicationDto {
  @IsEnum(['APPROVED', 'REJECTED'])
  status: 'APPROVED' | 'REJECTED';

  @IsString()
  @IsOptional()
  remarks?: string;
}

export class HostelQueryDto {
  @IsString()
  @IsOptional()
  overrideCollegeId?: string;

  @IsString()
  @IsOptional()
  type?: string;

  @IsString()
  @IsOptional()
  status?: string;

  @IsString()
  @IsOptional()
  page?: string;

  @IsString()
  @IsOptional()
  take?: string;
}
