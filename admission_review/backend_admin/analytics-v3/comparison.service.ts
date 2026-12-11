import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';

@Injectable()
export class ComparisonService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  /**
   * Compare 2+ classes side by side: strength, attendance %, fee %.
   * Real data only. If a class has no students / no fees, values are 0.
   */
  async compareClasses(user: JwtUser, classRoomIds: string[]) {
    const { schoolId } = this.schoolScope.scope(user);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tmr = new Date(today.getTime() + 86400000);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId, id: { in: classRoomIds } },
      include: {
        students: { where: { status: 'ACTIVE' }, select: { id: true, gender: true } },
      },
    });

    const studentToClass: Record<string, string> = {};
    for (const c of classes) {
      for (const s of c.students) studentToClass[s.id] = c.id;
    }
    const allIds = Object.keys(studentToClass);

    const [attGroups, feeGroups] = await Promise.all([
      allIds.length === 0 ? [] : this.prisma.attendance.groupBy({
        by: ['studentId', 'status'],
        where: {
          schoolId,
          studentId: { in: allIds },
          date: { gte: today, lt: tmr },
        },
        _count: { _all: true },
      }),
      allIds.length === 0 ? [] : this.prisma.fee.groupBy({
        by: ['studentId'],
        where: { schoolId, studentId: { in: allIds } },
        _sum: { amount: true, paidAmount: true },
      }),
    ]);

    const presentByStudent = new Set<string>();
    const absentByStudent = new Set<string>();
    for (const g of attGroups) {
      if (g.status === 'PRESENT' || g.status === 'LATE' || g.status === 'HALF_DAY') {
        presentByStudent.add(g.studentId);
      } else if (g.status === 'ABSENT') {
        absentByStudent.add(g.studentId);
      }
    }
    const feeByStudent: Record<string, { expected: number; paid: number }> = {};
    for (const f of feeGroups) {
      feeByStudent[f.studentId] = {
        expected: f._sum.amount ?? 0,
        paid: f._sum.paidAmount ?? 0,
      };
    }

    return classes.map((c) => {
      const total = c.students.length;
      const boys = c.students.filter((s) => s.gender === 'MALE').length;
      const girls = c.students.filter((s) => s.gender === 'FEMALE').length;
      let present = 0, absent = 0;
      let expected = 0, paid = 0;
      for (const s of c.students) {
        if (presentByStudent.has(s.id)) present++;
        else if (absentByStudent.has(s.id)) absent++;
        const f = feeByStudent[s.id];
        if (f) { expected += f.expected; paid += f.paid; }
      }
      const marked = present + absent;
      return {
        classId: c.id,
        label: `${c.name}-${c.section}`,
        total, boys, girls,
        present, absent,
        attendancePercent: marked > 0 ? Math.round((present / marked) * 100) : 0,
        expected, paid,
        feePercent: expected > 0 ? Math.round((paid / expected) * 100) : 0,
      };
    });
  }
}