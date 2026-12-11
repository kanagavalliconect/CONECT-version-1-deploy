import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../../database/prisma.service';

@Injectable()
export class ReportsService {
  constructor(private prisma: PrismaService) {}

  async overview() {
    const [
      totalInstitutions, activeInstitutions, totalAdmins,
      totalTeachers, totalStudents, totalParents, totalUsers,
    ] = await this.prisma.$transaction([
      this.prisma.school.count(),
      this.prisma.school.count({ where: { status: 'ACTIVE' } }),
      this.prisma.user.count({ where: { role: 'ADMIN' } }),
      this.prisma.user.count({ where: { role: 'TEACHER' } }),
      this.prisma.user.count({ where: { role: 'STUDENT' } }),
      this.prisma.user.count({ where: { role: 'PARENT' } }),
      this.prisma.user.count(),
    ]);
    return { totalInstitutions, activeInstitutions, totalAdmins,
             totalTeachers, totalStudents, totalParents, totalUsers };
  }

  async registrationTrend(months: number) {
    const since = new Date();
    since.setMonth(since.getMonth() - months + 1);
    since.setDate(1); since.setHours(0, 0, 0, 0);

    const rows = await this.prisma.school.findMany({
      where: { createdAt: { gte: since } },
      select: { createdAt: true },
      orderBy: { createdAt: 'asc' },
    });
    const buckets: Record<string, number> = {};
    for (let i = 0; i < months; i++) {
      const d = new Date(since);
      d.setMonth(since.getMonth() + i);
      buckets[`${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`] = 0;
    }
    for (const r of rows) {
      const k = `${r.createdAt.getFullYear()}-${String(r.createdAt.getMonth() + 1).padStart(2, '0')}`;
      if (k in buckets) buckets[k]++;
    }
    return Object.entries(buckets).map(([month, count]) => ({ month, count }));
  }

  async usersByRole() {
    const grouped = await this.prisma.user.groupBy({
      by: ['role'], _count: { _all: true },
    });
    return grouped.map((g) => ({ role: g.role, count: g._count._all }));
  }

  async feeCollection(months: number) {
    const since = new Date();
    since.setMonth(since.getMonth() - months + 1);
    since.setDate(1); since.setHours(0, 0, 0, 0);

    const fees = await this.prisma.fee.findMany({
      where: { status: 'PAID', paidAt: { gte: since, not: null } },
      select: { paidAt: true, amount: true },
    });
    const buckets: Record<string, number> = {};
    for (let i = 0; i < months; i++) {
      const d = new Date(since);
      d.setMonth(since.getMonth() + i);
      buckets[`${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`] = 0;
    }
    for (const f of fees) {
      const d = f.paidAt!;
      const k = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      if (k in buckets) buckets[k] += f.amount;
    }
    return Object.entries(buckets).map(([month, total]) => ({ month, total }));
  }

  async attendanceTrend(days: number) {
    const since = new Date();
    since.setDate(since.getDate() - days + 1);
    since.setHours(0, 0, 0, 0);

    const rows = await this.prisma.attendance.groupBy({
      by: ['date', 'status'],
      where: { date: { gte: since } },
      _count: { _all: true },
    });
    const map: Record<string, { present: number; total: number }> = {};
    for (const r of rows) {
      const k = r.date.toISOString().slice(0, 10);
      map[k] ??= { present: 0, total: 0 };
      map[k].total += r._count._all;
      if (r.status === 'PRESENT') map[k].present += r._count._all;
    }
    return Object.entries(map).sort(([a], [b]) => a.localeCompare(b))
      .map(([date, v]) => ({
        date,
        percent: v.total > 0 ? Math.round((v.present / v.total) * 100) : 0,
      }));
  }

  async feeStatus() {
    const grouped = await this.prisma.fee.groupBy({
      by: ['status'], _count: { _all: true }, _sum: { amount: true },
    });
    return grouped.map((g) => ({
      status: g.status, count: g._count._all, total: g._sum.amount ?? 0,
    }));
  }

  async schoolsBreakdown() {
    const schools = await this.prisma.school.findMany({
      select: {
        id: true, name: true, code: true, status: true,
        institutionType: true, createdAt: true,
        _count: {
          select: { users: true, studentProfiles: true, teacherProfiles: true },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
    return schools.map((s) => ({
      id: s.id, name: s.name, code: s.code, status: s.status,
      type: s.institutionType,
      students: s._count.studentProfiles,
      teachers: s._count.teacherProfiles,
      users: s._count.users,
      createdAt: s.createdAt,
    }));
  }
}
