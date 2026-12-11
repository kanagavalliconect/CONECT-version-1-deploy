import { IsString, IsOptional, IsBoolean, IsNotEmpty } from 'class-validator';

export class CreateTeachingAssignmentDto {
  @IsString()
  @IsNotEmpty()
  staffId: string;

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
  @IsBoolean()
  isPrimary?: boolean;
}
