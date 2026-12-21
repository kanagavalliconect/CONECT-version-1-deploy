import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';

const DAY_MS = 24 * 60 * 60 * 1000;

@Injectable()
export class LessonPlanRemindersService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(LessonPlanRemindersService.name);
  private timer?: NodeJS.Timeout;

  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}

  onModuleInit() {
    void this.runSafely();
    this.timer = setInterval(() => void this.runSafely(), 60 * 60 * 1000);
    this.timer.unref?.();
  }

  onModuleDestroy() {
    if (this.timer) clearInterval(this.timer);
  }

  private async runSafely() {
    try {
      await this.sendDeadlineReminders();
      await this.sendUpcomingLessonReminders();
    } catch (error) {
      this.logger.error(`Lesson plan reminders failed: ${String(error)}`);
    }
  }

  private async sendDeadlineReminders() {
    const now = new Date();
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const schools = await this.prisma.school.findMany({
      where: { institutionType: 'SCHOOL' },
      select: { id: true, lessonPlanTerms: { where: { isActive: true, submissionDeadline: { lte: new Date(now.getTime() + DAY_MS) } }, select: { id: true, name: true, academicYear: true, submissionDeadline: true } } },
    });
    for (const school of schools) {
      for (const term of school.lessonPlanTerms) {
        if (!term.submissionDeadline) continue;
        const overdue = term.submissionDeadline < now;
        const notificationType = overdue ? 'LESSON_PLAN_SUBMISSION_OVERDUE' : 'LESSON_PLAN_DEADLINE_APPROACHING';
        const teachers = await this.prisma.teacherProfile.findMany({
          where: { schoolId: school.id, status: 'ACTIVE', classSubjects: { some: { isActive: true, classRoom: { schoolId: school.id, academicYear: term.academicYear } } } },
          select: { userId: true },
        });
        if (!teachers.length) continue;
        const submitted = await this.prisma.lessonPlan.findMany({
          where: { schoolId: school.id, academicYear: term.academicYear, term: term.name, submittedAt: { not: null }, teacherId: { in: teachers.map((teacher) => teacher.userId) } },
          select: { teacherId: true }, distinct: ['teacherId'],
        });
        const submittedIds = new Set(submitted.map((item) => item.teacherId));
        const outstanding = teachers.map((teacher) => teacher.userId).filter((id) => !submittedIds.has(id));
        if (!outstanding.length) continue;
        const existing = await this.prisma.notification.findMany({
          where: { recipientId: { in: outstanding }, type: notificationType, entityId: term.id, entityType: 'LESSON_PLAN_TERM', createdAt: { gte: today } },
          select: { recipientId: true },
        });
        const notified = new Set(existing.map((item) => item.recipientId));
        const recipients = outstanding.filter((id) => !notified.has(id));
        if (recipients.length) await this.notifications.createNotifications(recipients, {
          type: notificationType,
          title: overdue ? 'Lesson plan submission overdue' : 'Lesson plan deadline approaching',
          message: `${term.name} lesson plans for ${term.academicYear} are due ${overdue ? 'overdue' : 'within 24 hours'}.`,
          entityId: term.id,
          entityType: 'LESSON_PLAN_TERM',
        });
        const admins = await this.prisma.user.findMany({ where: { schoolId: school.id, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
        const adminType = overdue ? 'LESSON_PLAN_TEACHERS_OVERDUE' : 'LESSON_PLAN_DEADLINE_APPROACHING';
        const existingAdmins = await this.prisma.notification.findMany({
          where: { recipientId: { in: admins.map((admin) => admin.id) }, type: adminType, entityId: term.id, entityType: 'LESSON_PLAN_TERM', createdAt: { gte: today } },
          select: { recipientId: true },
        });
        const notifiedAdmins = new Set(existingAdmins.map((item) => item.recipientId));
        const adminRecipients = admins.map((admin) => admin.id).filter((id) => !notifiedAdmins.has(id));
        if (adminRecipients.length) await this.notifications.createNotifications(adminRecipients, {
          type: adminType,
          title: overdue ? 'Teachers have overdue lesson plans' : 'Lesson plan deadline approaching',
          message: `${outstanding.length} teacher(s) have not submitted ${term.name} lesson plans for ${term.academicYear}.`,
          entityId: term.id,
          entityType: 'LESSON_PLAN_TERM',
        });
      }
    }
  }

  private async sendUpcomingLessonReminders() {
    const now = new Date();
    const tomorrow = new Date(now.getTime() + DAY_MS);
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const schools = await this.prisma.school.findMany({ where: { institutionType: 'SCHOOL' }, select: { id: true } });
    for (const school of schools) {
      const plans = await this.prisma.lessonPlan.findMany({
        where: { schoolId: school.id, approvalStatus: 'APPROVED', executionStatus: { not: 'COMPLETED' }, plannedStartDate: { gte: now, lte: tomorrow } },
        select: { id: true, title: true, teacherId: true, classRoomId: true },
        take: 100,
      });
      for (const plan of plans) {
        const students = await this.prisma.studentProfile.findMany({ where: { schoolId: school.id, classRoomId: plan.classRoomId, status: 'ACTIVE' }, select: { userId: true } });
        const studentIds = students.map((student) => student.userId);
        const parents = studentIds.length ? await this.prisma.parentChild.findMany({ where: { childId: { in: studentIds } }, select: { parentId: true } }) : [];
        const allRecipients = [...new Set([plan.teacherId, ...studentIds, ...parents.map((parent) => parent.parentId)])];
        const existing = await this.prisma.notification.findMany({
          where: { recipientId: { in: allRecipients }, type: 'LESSON_PLAN_UPCOMING', entityId: plan.id, entityType: 'LESSON_PLAN', createdAt: { gte: today } },
          select: { recipientId: true },
        });
        const notified = new Set(existing.map((item) => item.recipientId));
        const recipients = allRecipients.filter((id) => !notified.has(id));
        if (recipients.length) await this.notifications.createNotifications(recipients, {
          type: 'LESSON_PLAN_UPCOMING',
          title: 'Upcoming lesson',
          message: `${plan.title} is planned within the next 24 hours.`,
          entityId: plan.id,
          entityType: 'LESSON_PLAN',
        });
      }
    }
  }
}
