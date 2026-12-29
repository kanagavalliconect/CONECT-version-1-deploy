import { DeleteObjectCommand, GetObjectCommand, PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { BadGatewayException, ServiceUnavailableException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { extname } from 'node:path';

type R2Configuration = {
  accountId: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucketName: string;
  endpoint: string;
  publicUrl: string;
};

class R2Storage {
  private client?: S3Client;
  private clientConfiguration?: R2Configuration;

  private firstValue(...names: string[]) {
    for (const name of names) {
      const value = process.env[name]?.trim();
      if (value) return value;
    }
    return '';
  }

  private configuration(): R2Configuration | null {
    const accountId = this.firstValue('R2_ACCOUNT_ID', 'CLOUDFLARE_ACCOUNT_ID');
    const accessKeyId = this.firstValue(
      'R2_ACCESS_KEY_ID',
      'CLOUDFLARE_R2_ACCESS_KEY_ID',
      'AWS_ACCESS_KEY_ID',
    );
    const secretAccessKey = this.firstValue(
      'R2_SECRET_ACCESS_KEY',
      'CLOUDFLARE_R2_SECRET_ACCESS_KEY',
      'AWS_SECRET_ACCESS_KEY',
    );
    const bucketName = this.firstValue(
      'R2_BUCKET_NAME',
      'CLOUDFLARE_R2_BUCKET_NAME',
      'AWS_BUCKET_NAME',
    );
    const endpoint = this.firstValue('R2_ENDPOINT', 'CLOUDFLARE_R2_ENDPOINT') ||
      (accountId ? `https://${accountId}.r2.cloudflarestorage.com` : '');
    const rawPublicUrl = this.firstValue(
      'R2_PUBLIC_URL',
      'CLOUDFLARE_R2_PUBLIC_URL',
      'R2_PUBLIC_DOMAIN',
      'CLOUDFLARE_R2_PUBLIC_DOMAIN',
    );
    const publicUrl = rawPublicUrl
      ? /^https?:\/\//i.test(rawPublicUrl)
        ? rawPublicUrl
        : `https://${rawPublicUrl}`
      : '';

    if (!accountId && !accessKeyId && !secretAccessKey && !bucketName && !endpoint && !publicUrl) {
      return null;
    }

    const missing = [
      ...(!accountId && !endpoint ? ['R2_ACCOUNT_ID or R2_ENDPOINT'] : []),
      ...(!accessKeyId ? ['R2_ACCESS_KEY_ID'] : []),
      ...(!secretAccessKey ? ['R2_SECRET_ACCESS_KEY'] : []),
      ...(!bucketName ? ['R2_BUCKET_NAME'] : []),
      ...(!publicUrl ? ['R2_PUBLIC_URL'] : []),
    ];
    if (missing.length) {
      throw new ServiceUnavailableException(
        `Cloudflare R2 is not fully configured. Set: ${missing.join(', ')}.`,
      );
    }

    return {
      accountId,
      accessKeyId,
      secretAccessKey,
      bucketName,
      endpoint,
      publicUrl: publicUrl.replace(/\/+$/, ''),
    };
  }

  hasConfiguration(): boolean {
    return this.configuration() !== null;
  }

  private s3(configuration: R2Configuration): S3Client {
    if (
      !this.client ||
      this.clientConfiguration?.endpoint !== configuration.endpoint ||
      this.clientConfiguration?.accessKeyId !== configuration.accessKeyId
    ) {
      this.client?.destroy();
      this.clientConfiguration = configuration;
      this.client = new S3Client({
        region: 'auto',
        endpoint: configuration.endpoint,
        forcePathStyle: true,
        credentials: {
          accessKeyId: configuration.accessKeyId,
          secretAccessKey: configuration.secretAccessKey,
        },
      });
    }
    return this.client;
  }

  private objectKey(ownerId: string, originalName: string, folder = 'uploads') {
    const owner = ownerId.replace(/[^a-zA-Z0-9_-]/g, '_').slice(0, 80) || 'user';
    const safeFolder = folder.split('/').map((part) => part.replace(/[^a-zA-Z0-9_-]/g, '_')).filter(Boolean).join('/') || 'uploads';
    const extension = extname(originalName)
      .toLowerCase()
      .replace(/[^a-z0-9.]/g, '')
      .slice(0, 12);
    return `${safeFolder}/${owner}/${Date.now()}-${randomUUID()}${extension}`;
  }

  private publicObjectUrl(publicUrl: string, key: string) {
    const safeKey = key.split('/').map(encodeURIComponent).join('/');
    return `${publicUrl}/${safeKey}`;
  }

  private async putObject(
    configuration: R2Configuration,
    key: string,
    body: Buffer | ReturnType<typeof createReadStream>,
    contentType: string,
    contentLength: number,
    cacheControl = 'public, max-age=31536000, immutable',
  ) {
    try {
      await this.s3(configuration).send(
        new PutObjectCommand({
          Bucket: configuration.bucketName,
          Key: key,
          Body: body,
          ContentType: contentType,
          ContentLength: contentLength,
          CacheControl: cacheControl,
        }),
      );
      return this.publicObjectUrl(configuration.publicUrl, key);
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Unknown storage error';
      throw new BadGatewayException(`Cloudflare R2 upload failed: ${message}`);
    }
  }

  async uploadFile(input: {
    path: string;
    ownerId: string;
    originalName: string;
    contentType: string;
    contentLength: number;
    folder?: string;
  }) {
    const configuration = this.configuration();
    if (!configuration) {
      throw new ServiceUnavailableException('Cloudflare R2 is not configured.');
    }
    const key = this.objectKey(input.ownerId, input.originalName, input.folder ?? 'feeds');
    return this.putObject(
      configuration,
      key,
      createReadStream(input.path),
      input.contentType || 'application/octet-stream',
      input.contentLength,
    );
  }

  async uploadBuffer(input: {
    buffer: Buffer;
    ownerId: string;
    originalName: string;
    contentType: string;
    folder: string;
  }) {
    const configuration = this.configuration();
    if (!configuration) throw new ServiceUnavailableException('Cloudflare R2 is not configured.');
    if (!input.buffer.length) throw new BadGatewayException('The uploaded file is empty.');
    const key = this.objectKey(input.ownerId, input.originalName, input.folder);
    return this.putObject(configuration, key, input.buffer, input.contentType || 'application/octet-stream', input.buffer.length);
  }

  async uploadPrivateBuffer(input: {
    buffer: Buffer;
    ownerId: string;
    originalName: string;
    contentType: string;
    folder: string;
  }) {
    const configuration = this.configuration();
    if (!configuration) throw new ServiceUnavailableException('Cloudflare R2 is not configured.');
    if (!input.buffer.length) throw new BadGatewayException('The uploaded file is empty.');
    const key = this.objectKey(input.ownerId, input.originalName, input.folder);
    await this.putObject(configuration, key, input.buffer, input.contentType || 'application/octet-stream', input.buffer.length, 'private, no-store');
    return key;
  }

  async signedReadUrl(key: string, expiresIn = 900) {
    const configuration = this.configuration();
    if (!configuration) throw new ServiceUnavailableException('Cloudflare R2 is not configured.');
    return getSignedUrl(this.s3(configuration), new GetObjectCommand({ Bucket: configuration.bucketName, Key: key }), { expiresIn });
  }

  async deleteObject(key: string) {
    const configuration = this.configuration();
    if (!configuration) throw new ServiceUnavailableException('Cloudflare R2 is not configured.');
    await this.s3(configuration).send(new DeleteObjectCommand({ Bucket: configuration.bucketName, Key: key }));
  }

  async uploadDataUri(dataUri: string, ownerId: string, folder: string, originalName = 'upload') {
    const match = /^data:([^;,]+);base64,([\s\S]+)$/i.exec(dataUri.trim());
    if (!match) throw new BadGatewayException('The uploaded file has an invalid data URI.');
    const contentType = match[1].toLowerCase();
    const body = Buffer.from(match[2], 'base64');
    return this.uploadBuffer({ buffer: body, ownerId, originalName, contentType, folder });
  }
}

export const r2Storage = new R2Storage();
export const feedR2Storage = r2Storage;
