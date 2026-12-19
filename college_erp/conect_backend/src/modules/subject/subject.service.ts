import {
  Injectable,
  NotFoundException,
  ConflictException,
  BadRequestException,
  ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CreateSubjectDto } from './dto/create-subject.dto';
import * as fs from 'fs';

@Injectable()
export class SubjectService {
  constructor(private prisma: PrismaService) {}

  // ═════════════════════════════════════════════════════════════
  // SINGLE SUBJECT CRUD
  // ═════════════════════════════════════════════════════════════

  async create(actor: JwtUser, dto: CreateSubjectDto) {
    if (actor.role !== 'SUPER_ADMIN' && actor.collegeId !== dto.collegeId) {
      throw new ConflictException(
        'Access denied: You can only manage your own college subjects',
      );
    }

    const existing = await this.prisma.subject.findFirst({
      where: { collegeId: dto.collegeId, code: dto.code },
    });
    if (existing) {
      throw new ConflictException(`Subject code "${dto.code}" already exists`);
    }

    return this.prisma.subject.create({
      data: {
        collegeId: dto.collegeId,
        name: dto.name,
        code: dto.code,
        type: dto.type,
        credits: dto.credits,
        isActive: true,
      },
    });
  }

  async list(user: JwtUser, collegeId?: string) {
    const cid = collegeId || user.collegeId;
    if (user.role !== 'SUPER_ADMIN' && user.collegeId !== cid) {
      throw new ConflictException('Access denied');
    }

    return this.prisma.subject.findMany({
      where: { collegeId: cid, isActive: true },
      orderBy: { name: 'asc' },
    });
  }

  async getById(user: JwtUser, id: string) {
    const s = await this.prisma.subject.findUnique({ where: { id } });
    if (!s) throw new NotFoundException('Subject not found');
    if (user.role !== 'SUPER_ADMIN' && s.collegeId !== user.collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return s;
  }

  async update(user: JwtUser, id: string, body: any) {
    const existing = await this.prisma.subject.findUnique({
      where: { id },
    });
    if (!existing) throw new NotFoundException('Subject not found');
    if (user.role !== 'SUPER_ADMIN' && existing.collegeId !== user.collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return this.prisma.subject.update({ where: { id }, data: body });
  }

  async delete(user: JwtUser, id: string) {
    const existing = await this.prisma.subject.findUnique({
      where: { id },
    });
    if (!existing) throw new NotFoundException('Subject not found');
    if (user.role !== 'SUPER_ADMIN' && existing.collegeId !== user.collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return this.prisma.subject.delete({ where: { id } });
  }

  // ═════════════════════════════════════════════════════════════
  // BULK IMPORT (CSV)
  // ═════════════════════════════════════════════════════════════

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId) {
      throw new ForbiddenException('No college context on token');
    }
    if (
      user.role !== 'SUPER_ADMIN' &&
      override &&
      override !== user.collegeId
    ) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private parseCsv(text: string): Record<string, string>[] {
    const grid: string[][] = [];
    let field = '';
    let row: string[] = [];
    let inQuotes = false;
    for (let i = 0; i < text.length; i++) {
      const c = text[i];
      if (inQuotes) {
        if (c === '"') {
          if (text[i + 1] === '"') {
            field += '"';
            i++;
          } else inQuotes = false;
        } else field += c;
      } else if (c === '"') inQuotes = true;
      else if (c === ',') {
        row.push(field);
        field = '';
      } else if (c === '\n') {
        row.push(field);
        grid.push(row);
        row = [];
        field = '';
      } else if (c !== '\r') field += c;
    }
    if (field.length > 0 || row.length > 0) {
      row.push(field);
      grid.push(row);
    }
    const nonEmpty = grid.filter((r) => r.some((x) => x.trim() !== ''));
    if (nonEmpty.length === 0) return [];
    const headers = nonEmpty[0].map((h) => h.trim().toLowerCase());
    return nonEmpty.slice(1).map((r) => {
      const obj: Record<string, string> = {};
      headers.forEach((h, i) => (obj[h] = (r[i] ?? '').trim()));
      return obj;
    });
  }

  async bulkImport(
    user: JwtUser,
    file: Express.Multer.File | undefined,
    body: any,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!file) throw new BadRequestException('CSV file is required');

    const duplicateStrategy = (body.duplicateStrategy || 'SKIP').toUpperCase();
    if (!['SKIP', 'UPDATE', 'ERROR'].includes(duplicateStrategy)) {
      throw new BadRequestException(
        'duplicateStrategy must be SKIP, UPDATE or ERROR',
      );
    }
    const dryRun = body.dryRun === true || body.dryRun === 'true';

    const csv = file.buffer
      ? file.buffer.toString('utf-8')
      : fs.readFileSync(file.path as string, 'utf-8');
    const parsed = this.parseCsv(csv);
    if (parsed.length === 0) {
      throw new BadRequestException('CSV has no data rows');
    }
    if (parsed.length > 5000) {
      throw new BadRequestException('CSV exceeds the 5000 row limit');
    }

    const validTypes = new Set(['CORE', 'LANGUAGE', 'ELECTIVE']);
    const summary = {
      total: parsed.length,
      created: 0,
      updated: 0,
      skipped: 0,
      failed: 0,
      ready: 0,
    };
    const rows: any[] = [];

    for (let i = 0; i < parsed.length; i++) {
      const r = parsed[i];
      const rowNo = i + 2; // +1 header, +1 for 1-based
      const name = r['name'] ?? '';
      const code = (r['code'] ?? '').toUpperCase();
      const base = { row: rowNo, name, code };

      const fail = (msg: string) => {
        summary.failed++;
        rows.push({ ...base, status: 'ERROR', message: msg });
      };

      if (!name || !code) {
        fail('name and code are required');
        continue;
      }

      const typeRaw = (r['type'] || 'CORE').toUpperCase();
      if (!validTypes.has(typeRaw)) {
        fail(`Invalid type "${typeRaw}" (must be CORE, LANGUAGE or ELECTIVE)`);
        continue;
      }

      const creditsRaw = r['credits'];
      let credits = 3;
      if (creditsRaw) {
        const parsedCredits = Number(creditsRaw);
        if (!Number.isFinite(parsedCredits) || parsedCredits < 0) {
          fail(`Invalid credits "${creditsRaw}"`);
          continue;
        }
        credits = parsedCredits;
      }

      const isActiveRaw = (r['is_active'] ?? '').trim().toLowerCase();
      const isActive =
        isActiveRaw !== 'false' && isActiveRaw !== '0' && isActiveRaw !== 'no';

      try {
        // `code` and `name` are unique per college only (tenant isolation).
        // Another college owning the same code must not block this college.
        const existing = await this.prisma.subject.findFirst({
          where: { OR: [{ collegeId, code }, { collegeId, name }] },
          select: { id: true, code: true, collegeId: true },
        });

        if (existing) {
          if (existing.collegeId !== collegeId) {
            fail(`Subject code "${code}" is already used by another college`);
            continue;
          }
          if (duplicateStrategy === 'ERROR') {
            fail(`Duplicate subject (${existing.code})`);
            continue;
          }
          if (duplicateStrategy === 'SKIP') {
            summary.skipped++;
            rows.push({
              ...base,
              status: 'SKIPPED',
              message: 'Already exists',
            });
            continue;
          }
          // UPDATE
          if (!dryRun) {
            await this.prisma.subject.update({
              where: { id: existing.id },
              data: { name, type: typeRaw, credits, isActive },
            });
          }
          summary.updated++;
          rows.push({
            ...base,
            status: dryRun ? 'READY' : 'UPDATED',
            message: 'Existing subject updated',
          });
          continue;
        }

        // New subject
        if (!dryRun) {
          await this.prisma.subject.create({
            data: { collegeId, name, code, type: typeRaw, credits, isActive },
          });
        }
        summary.created++;
        if (dryRun) summary.ready++;
        rows.push({
          ...base,
          status: dryRun ? 'READY' : 'CREATED',
          message: 'OK',
        });
      } catch (e: any) {
        fail(e?.message ?? 'Unknown error');
      }
    }

    return {
      dryRun,
      duplicateStrategy,
      context: { collegeId },
      summary,
      rows,
    };
  }
}
