import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';

@Injectable()
export class HeatmapService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  /**
   * Attendance heatmap: last 30 days × classes, `present/total` ratio per cell.
   * Data comes from Attendance group-by on date. All real.
   */
  async attendanceHeatmap(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const end = new Date();
    end.setHours(23, 59, 59, 999);
    const start = new Date(end.getTime() - 29 * 86400000);
    start.setHours(0, 0, 0, 0);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: {
        students: { where: { status: 'ACTIVE' }, select: { id: true } },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });
    const studentToClass: Record<string, string> = {};
    for (const c of classes) {
      for (const s of c.students) studentToClass[s.id] = c.id;
    }
    const allIds = Object.keys(studentToClass);
    if (allIds.length === 0) {
      return { classes: [], days: [], cells: [] };
    }

    const groups = await this.prisma.attendance.groupBy({
      by: ['date', 'studentId', 'status'],
      where: {
        schoolId,
        studentId: { in: allIds },
        date: { gte: start, lte: end },
      },
    });

    const cellMap: Record<string, { present: number; total: number }> = {};
    for (const g of groups) {
      const cls = studentToClass[g.studentId];
      const day = g.date.toISOString().split('T')[0];
      const key = `${cls}__${day}`;
      if (!cellMap[key]) cellMap[key] = { present: 0, total: 0 };
      cellMap[key].total++;
      if (g.status === 'PRESENT') cellMap[key].present++;
    }

    const days: string[] = [];
    for (let i = 0; i < 30; i++) {
      days.push(new Date(start.getTime() + i * 86400000).toISOString().split('T')[0]);
    }

    const cells: { classId: string; day: string; percent: number }[] = [];
    for (const c of classes) {
      for (const day of days) {
        const key = `${c.id}__${day}`;
        const cell = cellMap[key];
        const percent = cell && cell.total > 0
          ? Math.round((cell.present / cell.total) * 100)
          : -1; // -1 = no data
        cells.push({ classId: c.id, day, percent });
      }
    }

    return {
      classes: classes.map((c) => ({
        id: c.id,
        label: `${c.name}-${c.section}`,
      })),
      days,
      cells,
    };
  }
}