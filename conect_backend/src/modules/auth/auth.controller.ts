import {
  Controller,
  Post,
  Get,
  Body,
  UseGuards,
  HttpCode,
  HttpStatus,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';

import { AuthService } from './auth.service';
import { OtpService } from './otp.service';
import { GoogleLoginDto } from './dto/google-login.dto';
import { LoginDto } from './dto/login.dto';
import { RegisterDto } from './dto/register.dto';
import { RegisterPublicDto } from './dto/register-public.dto';
import { RefreshTokenDto } from './dto/refresh-token.dto';
import { ForgotPasswordDto } from './dto/forgot-password.dto';
import { VerifyOtpDto } from './dto/verify-otp.dto';
import { ResetPasswordDto } from './dto/reset-password.dto';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('auth')
export class AuthController {
  constructor(
    private readonly authService: AuthService,
    private readonly otpService: OtpService,
    private readonly jwtService: JwtService,
  ) {}

  @Post('google')
  @HttpCode(HttpStatus.OK)
  googleLogin(@Body() dto: GoogleLoginDto) {
    return this.authService.loginWithGoogle(dto.idToken);
  }

  @Post('login')
  @HttpCode(HttpStatus.OK)
  login(@Body() dto: LoginDto) {
    return this.authService.login(dto.email, dto.password, dto.role);
  }

  @Post('register')
  @HttpCode(HttpStatus.CREATED)
  register(@Body() dto: RegisterDto) {
    return this.authService.register(dto);
  }
  @Post('register-public')
  @HttpCode(HttpStatus.CREATED)
  registerPublic(@Body() dto: RegisterPublicDto) {
    return this.authService.registerPublic(dto);
  }

  @Post('refresh')
  @HttpCode(HttpStatus.OK)
  refresh(@Body() dto: RefreshTokenDto) {
    return this.authService.refresh(dto.refreshToken);
  }

  @Post('logout')
  @UseGuards(JwtAuthGuard)
  @HttpCode(HttpStatus.OK)
  logout(@CurrentUser() user: JwtUser) {
    return this.authService.logout(user.id);
  }

  // ═══════════════════════════════════════════════════════════
  // LINK-BASED FORGOT PASSWORD
  // ═══════════════════════════════════════════════════════════
  @Post('forgot-password')
  @HttpCode(HttpStatus.OK)
  async forgotPassword(@Body() dto: ForgotPasswordDto) {
    const email = dto.email.trim().toLowerCase();
    const user = await this.authService.findByEmailAndRole(email, dto.role);
    if (!user) {
      return { message: 'If that email exists, a reset OTP has been sent' };
    }

    const otp = this.otpService.generate();
    const otpKey = `otp:${dto.role}:${email}`;
    await this.otpService.save(otpKey, otp);

    try {
      await this.otpService.send(user.email, otp);
    } catch (error) {
      await this.otpService.delete(otpKey);
      throw error;
    }

    return { message: 'If that email exists, a reset OTP has been sent' };
  }

  @Post('verify-reset-token')
  @HttpCode(HttpStatus.OK)
  async verifyResetToken(@Body() body: { token: string }) {
    let payload: any;
    try {
      payload = await this.jwtService.verifyAsync(body.token);
    } catch {
      throw new UnauthorizedException('Invalid or expired reset token');
    }
    if (payload?.purpose !== 'reset' || !payload?.sub || !payload?.role) {
      throw new UnauthorizedException('Invalid reset token');
    }
    return { valid: true, email: payload.email };
  }

  @Post('reset-password-with-token')
  @HttpCode(HttpStatus.OK)
  async resetPasswordWithToken(
    @Body() body: { token: string; newPassword: string },
  ) {
    let payload: any;
    try {
      payload = await this.jwtService.verifyAsync(body.token);
    } catch {
      throw new UnauthorizedException('Invalid or expired reset token');
    }
    if (payload?.purpose !== 'reset' || !payload?.sub || !payload?.email || !payload?.role) {
      throw new UnauthorizedException('Invalid reset token');
    }

    const stillValid = await this.otpService.verifyResetToken(
      `reset:${payload.sub}`,
      body.token,
    );
    if (!stillValid) {
      throw new UnauthorizedException('This reset link has already been used');
    }

    await this.authService.resetPassword(
      payload.email,
      body.newPassword,
      payload.role,
      payload.sub,
    );
    await this.otpService.deleteResetToken(`reset:${payload.sub}`);

    return { message: 'Password reset successful' };
  }

  // ═══════════════════════════════════════════════════════════
  // LEGACY OTP ROUTES (kept for backward compatibility)
  // ═══════════════════════════════════════════════════════════
  @Post('verify-otp')
  @HttpCode(HttpStatus.OK)
  async verifyOtp(@Body() dto: VerifyOtpDto) {
    const email = dto.email.trim().toLowerCase();
    const user = await this.authService.findByEmailAndRole(email, dto.role);
    if (!user) throw new UnauthorizedException('Invalid or expired OTP');

    const ok = await this.otpService.verify(
      `otp:${dto.role}:${email}`,
      dto.otp,
    );
    if (!ok) throw new UnauthorizedException('Invalid or expired OTP');

    const resetToken = await this.jwtService.signAsync(
      { sub: user.id, email: user.email, role: user.role, purpose: 'reset' },
      { expiresIn: '10m' },
    );
    return { resetToken };
  }

  @Post('reset-password')
  @HttpCode(HttpStatus.OK)
  async resetPassword(@Body() dto: ResetPasswordDto) {
    let payload: any;
    try {
      payload = await this.jwtService.verifyAsync(dto.resetToken);
    } catch {
      throw new UnauthorizedException('Invalid or expired reset token');
    }
    if (payload?.purpose !== 'reset' || !payload?.email || !payload?.sub || !payload?.role) {
      throw new UnauthorizedException('Invalid reset token');
    }

    await this.authService.resetPassword(
      payload.email,
      dto.newPassword,
      payload.role,
      payload.sub,
    );
    return { message: 'Password reset successful' };
  }

  @Get('me')
  @UseGuards(JwtAuthGuard)
  me(@CurrentUser() user: JwtUser) {
    return this.authService.getMe(user.id, user.email);
  }
}
