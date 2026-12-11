import { Injectable, Logger } from '@nestjs/common';
import { RedisService } from '../../redis/redis.service';

const OTP_TTL_SECONDS = 5 * 60;

@Injectable()
export class OtpService {
  private readonly logger = new Logger(OtpService.name);
  private resend: any = null;

  constructor(private readonly redis: RedisService) {
    const key = process.env.RESEND_API_KEY;
    if (key && key.startsWith('re_')) {
      try {
        // eslint-disable-next-line @typescript-eslint/no-var-requires
        const { Resend } = require('resend');
        this.resend = new Resend(key);
        this.logger.log('✅ Resend email provider initialized');
      } catch (e) {
        this.logger.warn(
          '⚠️ Resend package not installed — run: npm install resend',
        );
      }
    } else {
      this.logger.warn(
        '⚠️ RESEND_API_KEY not set — OTPs will print to console (dev mode)',
      );
    }
  }

  generate(): string {
    return Math.floor(100000 + Math.random() * 900000).toString();
  }

  async save(key: string, otp: string): Promise<void> {
    await this.redis.set(key, otp, OTP_TTL_SECONDS);
  }

  async verify(key: string, input: string): Promise<boolean> {
    const stored = await this.redis.get(key);
    if (stored && stored === input) {
      await this.redis.del(key);
      return true;
    }
    return false;
  }

  /**
   * Send the OTP via Resend.
   * Resend's SDK returns { data, error } — it does NOT throw on send failures.
   * Always check `error` explicitly.
   */
  async send(email: string, otp: string): Promise<void> {
    // Always log so you have a fallback in dev
    this.logger.log(`📧 OTP for ${email}: ${otp}`);

    if (!this.resend) {
      this.logger.warn(
        'No email provider — OTP only logged above (use the code from the terminal)',
      );
      return;
    }

    // ⚠️ Correct usage: destructure { data, error }
    const { data, error } = await this.resend.emails.send({
      from: 'Conect <noreply@yourdomain.com>', // ← was onboarding@resend.dev // Required for free testing tier
      to: email, // MUST be your Resend account email on free tier
      subject: 'Your Conect OTP',
      html: `
        <div style="font-family:sans-serif;padding:24px;max-width:500px">
          <h2 style="color:#172033">Your Conect OTP</h2>
          <div style="font-size:36px;font-weight:800;letter-spacing:10px;color:#3478F6;padding:20px 0;text-align:center">
            ${otp}
          </div>
          <p style="color:#71809A;font-size:14px">Valid for 5 minutes. Do not share this code.</p>
        </div>
      `,
    });

    // ✅ Explicitly check the error returned by Resend
    if (error) {
      this.logger.error(`❌ Resend error [${error.name}]: ${error.message}`);
      // Common Resend errors:
      // - validation_error: recipient is not your account email (free tier)
      // - missing_api_key / invalid_api_key: key is wrong
      // - rate_limit_exceeded: too many emails in a short time
      return;
    }

    this.logger.log(`✅ OTP email sent to ${email} — Resend id: ${data?.id}`);
  }

  // Legacy alias in case some code calls sendEmail()
  sendEmail(to: string, otp: string) {
    return this.send(to, otp);
  }
}
