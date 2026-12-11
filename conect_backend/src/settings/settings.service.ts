import { Injectable } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service';

@Injectable()
export class SettingsService {
  constructor(private prisma: PrismaService) {}

  async getPlatformSettings() {
    let settings = await this.prisma.platformSettings.findUnique({
      where: { id: 'global' },
    });

    if (!settings) {
      settings = await this.prisma.platformSettings.create({
        data: { id: 'global' },
      });
    }
    return settings;
  }

  async updatePlatformSettings(data: {
    platformName?: string;
    supportEmail?: string;
    supportPhone?: string;
    maintenanceMode?: boolean;
  }) {
    return this.prisma.platformSettings.upsert({
      where: { id: 'global' },
      update: data,
      create: { id: 'global', ...data },
    });
  }
}

