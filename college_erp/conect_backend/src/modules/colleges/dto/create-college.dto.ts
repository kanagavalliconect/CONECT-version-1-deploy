import {
  IsArray,
  IsEmail,
  IsInt,
  IsOptional,
  IsString,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

class AdminAccountDto {
  @IsString()
  @MinLength(2)
  name: string;

  @IsEmail()
  email: string;

  @IsString()
  @MinLength(6)
  password: string;

  @IsString()
  @MinLength(3)
  username: string;
}

class ModuleConfigDto {
  @IsString()
  moduleKey: string;

  @IsString()
  enabled: string; // "true" | "false"
}

export class CreateCollegeDto {
  // ── College Information ──
  @IsString()
  @MinLength(2)
  name: string;

  @IsString()
  code: string;

  @IsString()
  type: string; // Engineering, Arts & Science, Medical, Polytechnic, University

  @IsOptional()
  @IsString()
  category?: string; // ENGINEERING | ARTS_SCIENCE | NURSING | MEDICAL | POLYTECHNIC | OTHER

  @IsOptional()
  @IsString()
  affiliatedUniversity?: string;

  @IsOptional()
  @IsString()
  accreditation?: string;

  @IsOptional()
  @IsInt()
  @Min(1800)
  establishedYear?: number;

  @IsOptional()
  @IsString()
  logoUrl?: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsOptional()
  @IsString()
  website?: string;

  // ── Contact / Address ──
  @IsOptional()
  @IsEmail()
  email?: string;

  @IsOptional()
  @IsString()
  phone?: string;

  @IsOptional()
  @IsString()
  altPhone?: string;

  @IsOptional()
  @IsString()
  addressLine1?: string;

  @IsOptional()
  @IsString()
  addressLine2?: string;

  @IsOptional()
  @IsString()
  city?: string;

  @IsOptional()
  @IsString()
  district?: string;

  @IsOptional()
  @IsString()
  state?: string;

  @IsOptional()
  @IsString()
  country?: string;

  @IsOptional()
  @IsString()
  pincode?: string;

  // ── Management Information ──
  @IsOptional()
  @IsString()
  chairmanName?: string;

  @IsOptional()
  @IsString()
  principalName?: string;

  // ── Admin account (the College Admin) ──
  @ValidateNested()
  @Type(() => AdminAccountDto)
  admin: AdminAccountDto;

  // ── Academic Information ──
  @IsOptional()
  @IsString()
  academicYear?: string;

  @IsOptional()
  @IsArray()
  departments?: string[];

  @IsOptional()
  @IsArray()
  courses?: string[];

  @IsOptional()
  @IsString()
  semesterSystem?: string; // Semester | Trimester | Annual

  @IsOptional()
  @IsArray()
  ugPrograms?: string[];

  @IsOptional()
  @IsArray()
  pgPrograms?: string[];

  @IsOptional()
  @IsArray()
  phdPrograms?: string[];

  @IsOptional()
  @IsInt()
  studentCapacity?: number;

  @IsOptional()
  @IsInt()
  staffCapacity?: number;

  // ── Platform Configuration ──
  @IsOptional()
  @IsString()
  subscriptionPlan?: string;

  @IsOptional()
  @IsString()
  subscriptionStart?: string;

  @IsOptional()
  @IsString()
  subscriptionEnd?: string;

  @IsOptional()
  @IsString()
  status?: string; // PENDING | ACTIVE | SUSPENDED

  // ── Modules ──
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ModuleConfigDto)
  modules?: ModuleConfigDto[];
}
