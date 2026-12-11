import { Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';
import { RedisService } from '../../redis/redis.service';
import { createTransport, Transporter } from 'nodemailer';
import { randomInt } from 'crypto';

const OTP_TTL_SECONDS = 5 * 60;

@Injectable()
export class OtpService {
  private readonly logger = new Logger(OtpService.name);
  private resend: any = null;
  private gmailTransport: Transporter | null = null;
  private readonly emailProvider =
    (process.env.EMAIL_PROVIDER || 'resend').trim().toLowerCase();

  constructor(private readonly redis: RedisService) {
    if (this.emailProvider === 'gmail') {
      const user = process.env.GMAIL_USER?.trim();
      const password = process.env.GMAIL_APP_PASSWORD?.replace(/\s+/g, '');
      if (user && password) {
        this.gmailTransport = createTransport({
          host: 'smtp.gmail.com',
          port: 465,
          secure: true,
          auth: { user, pass: password },
        });
        this.logger.log('Gmail SMTP email provider initialized');
      } else {
        this.logger.warn(
          'EMAIL_PROVIDER=gmail requires GMAIL_USER and GMAIL_APP_PASSWORD.',
        );
      }
      return;
    }

    if (this.emailProvider !== 'resend') {
      this.logger.warn(`Unsupported EMAIL_PROVIDER: ${this.emailProvider}`);
      return;
    }

    const key = process.env.RESEND_API_KEY;
    if (key && key.startsWith('re_')) {
      try {
        // eslint-disable-next-line @typescript-eslint/no-var-requires
        const { Resend } = require('resend');
        this.resend = new Resend(key);
        this.logger.log('✅ Resend email provider initialized');
      } catch (e) {
        this.logger.warn('⚠️ Resend package not installed — run: npm install resend');
      }
    } else {
      this.logger.warn('RESEND_API_KEY not set — password reset emails are unavailable.');
    }
  }

  generate(): string {
    return randomInt(100000, 1000000).toString();
  }

  async save(key: string, otp: string): Promise<void> {
    await this.redis.set(key, otp, OTP_TTL_SECONDS);
  }

  async delete(key: string): Promise<void> {
    await this.redis.del(key);
  }

  async saveResetToken(key: string, hashedToken: string): Promise<void> {
    await this.redis.set(key, hashedToken, 30 * 60); // 30 minutes
  }

  async verifyResetToken(key: string, plainToken: string): Promise<boolean> {
    const stored = await this.redis.get(key);
    if (!stored) return false;
    const bcrypt = await import('bcrypt');
    return bcrypt.compare(plainToken, stored);
  }

  async deleteResetToken(key: string): Promise<void> {
    await this.redis.del(key);
  }

  private async deliverEmail(
    to: string,
    subject: string,
    html: string,
  ): Promise<string | undefined> {
    try {
      if (this.emailProvider === 'gmail') {
        const user = process.env.GMAIL_USER?.trim();
        if (!this.gmailTransport || !user) {
          throw new ServiceUnavailableException(
            'Gmail email is unavailable. Configure GMAIL_USER and GMAIL_APP_PASSWORD.',
          );
        }
        const result = await this.gmailTransport.sendMail({
          from: `Conect <${user}>`,
          to,
          subject,
          html,
        });
        return result.messageId;
      }

      if (this.emailProvider !== 'resend' || !this.resend) {
        throw new ServiceUnavailableException(
          'Password reset email is unavailable. Configure the selected email provider.',
        );
      }

      const from =
        process.env.RESEND_FROM_EMAIL || 'Conect <onboarding@resend.dev>';
      const { data, error } = await this.resend.emails.send({
        from,
        to,
        subject,
        html,
      });
      if (error) {
        this.logger.error(`Resend error [${error.name}]: ${error.message}`);
        throw new ServiceUnavailableException(
          'Could not send the OTP email. Check the Resend sender configuration.',
        );
      }
      return data?.id;
    } catch (error) {
      if (error instanceof ServiceUnavailableException) throw error;
      this.logger.error(
        `${this.emailProvider} email delivery failed: ${error instanceof Error ? error.message : 'Unknown error'}`,
      );
      throw new ServiceUnavailableException(
        'Could not send the email. Check the selected provider settings.',
      );
    }
  }

  async sendResetLink(email: string, resetUrl: string): Promise<void> {
    const messageId = await this.deliverEmail(
      email,
      'Reset your Conect password',
      `
        <div style="font-family:sans-serif;padding:24px;max-width:500px">
          <h2 style="color:#172033">Reset Your Password</h2>
          <p style="color:#71809A;font-size:14px">
            Click the link below to reset your password. This link is valid for 30 minutes.
          </p>
          <div style="text-align:center;padding:24px 0">
            <a href="${resetUrl}" style="background:#0F172A;color:#fff;padding:14px 32px;text-decoration:none;border-radius:8px;font-weight:700">
              Reset Password
            </a>
          </div>
          <p style="color:#71809A;font-size:12px">
            If you didn't request this, ignore this email.
          </p>
        </div>
      `,
    );
    this.logger.log(
      `Password reset link sent to ${email} — message id: ${messageId}`,
    );
  }

  async verify(key: string, input: string): Promise<boolean> {
    const stored = await this.redis.get(key);
    if (stored && stored === input) {
      await this.redis.del(key);
      return true;
    }
    return false;
  }

  /** Send the OTP through the configured provider and fail if delivery is rejected. */
  async send(email: string, otp: string): Promise<void> {
    const messageId = await this.deliverEmail(
      email,
      'Your Conect OTP',
      `
        <div style="font-family:sans-serif;padding:24px;max-width:500px">
          <h2 style="color:#172033">Your Conect OTP</h2>
          <div style="font-size:36px;font-weight:800;letter-spacing:10px;color:#3478F6;padding:20px 0;text-align:center">
            ${otp}
          </div>
          <p style="color:#71809A;font-size:14px">Valid for 5 minutes. Do not share this code.</p>
        </div>
      `,
    );
    this.logger.log(
      `OTP email sent to ${email} using ${this.emailProvider} — message id: ${messageId}`,
    );
  }

  // Legacy alias in case some code calls sendEmail()
  sendEmail(to: string, otp: string) {
    return this.send(to, otp);
  }
}
