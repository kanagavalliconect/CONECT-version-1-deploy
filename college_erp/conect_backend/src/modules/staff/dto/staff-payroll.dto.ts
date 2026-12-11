import { IsString, IsOptional, IsNumber, Min } from 'class-validator';

export class StaffPayrollDto {
  @IsString()
  staffId: string;

  @IsNumber()
  @Min(1)
  month: number;

  @IsNumber()
  @Min(2000)
  year: number;

  @IsNumber()
  @Min(0)
  basic: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  allowances?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  deductions?: number;

  @IsNumber()
  @Min(0)
  netPay: number;
}

export class PayPayrollDto {
  @IsString()
  paymentRef: string;
}
