
import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ConflictException,
} from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class AdminFeesService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private remaining(fee: { amount: number; paidAmount: number }) {
    return Math.max(0, fee.amount - fee.paidAmount);
  }

  private feeStatus(fee: {
    amount: number;
    paidAmount: number;
    dueDate: Date;
  }) {
    const balance = this.remaining(fee);

    if (balance <= 0) return 'PAID';
    if (fee.paidAmount > 0) return 'PARTIAL';

    return fee.dueDate < new Date() ? 'OVERDUE' : 'PENDING';
  }

  // --------------------------------------------------
  // ADMIN DASHBOARD
  // --------------------------------------------------

  async dashboard(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const [fees, recent] = await Promise.all([
      this.prisma.fee.findMany({
        where: { schoolId },
        select: {
          id: true,
          amount: true,
          paidAmount: true,
          dueDate: true,
        },
      }),

      this.prisma.fee.findMany({
        where: { schoolId },
        orderBy: { createdAt: 'desc' },
        take: 10,
        include: {
          student: { select: { name: true } },
        },
      }),
    ]);

    let pendingAmount = 0;
    let overdueAmount = 0;
    let collectedAmount = 0;
    let pendingCount = 0;
    let overdueCount = 0;
    let paidCount = 0;

    for (const fee of fees) {
      const balance = this.remaining(fee);
      const status = this.feeStatus(fee);

      collectedAmount += fee.paidAmount;

      if (status === 'PAID') {
        paidCount++;
      } else if (status === 'OVERDUE') {
        overdueAmount += balance;
        overdueCount++;
      } else {
        pendingAmount += balance;
        pendingCount++;
      }
    }

    return {
      pending: {
        amount: pendingAmount,
        count: pendingCount,
      },
      overdue: {
        amount: overdueAmount,
        count: overdueCount,
      },
      collected: {
        amount: collectedAmount,
        count: paidCount,
      },
      totalOutstanding: pendingAmount + overdueAmount,
      recent: recent.map((f) => ({
        id: f.id,
        title: f.title,
        amount: f.amount,
        paidAmount: f.paidAmount,
        remainingAmount: this.remaining(f),
        status: this.feeStatus(f),
        dueDate: f.dueDate.toISOString(),
        paidAt: f.paidAt?.toISOString() ?? null,
        studentName: f.student?.name ?? '',
      })),
    };
  }

  // --------------------------------------------------
  // FEE LIST
  // --------------------------------------------------

  async list(
    user: JwtUser,
    opts: {
      status?: string;
      search?: string;
      page: number;
      limit: number;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const page = Math.max(1, Number(opts.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(opts.limit) || 20));

    const where: any = { schoolId };

    if (opts.search?.trim()) {
      where.OR = [
        {
          title: {
            contains: opts.search.trim(),
            mode: 'insensitive',
          },
        },
        {
          student: {
            name: {
              contains: opts.search.trim(),
              mode: 'insensitive',
            },
          },
        },
      ];
    }

    const [fees, total] = await Promise.all([
      this.prisma.fee.findMany({
        where,
        include: {
          student: {
            select: {
              id: true,
              name: true,
              email: true,
            },
          },
        },
        orderBy: { dueDate: 'asc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.fee.count({ where }),
    ]);

    let items = fees.map((f) => ({
      id: f.id,
      title: f.title,
      amount: f.amount,
      paidAmount: f.paidAmount,
      remainingAmount: this.remaining(f),
      status: this.feeStatus(f),
      dueDate: f.dueDate.toISOString(),
      paidAt: f.paidAt?.toISOString() ?? null,
      studentUserId: f.studentId,
      studentName: f.student?.name ?? '',
      studentEmail: f.student?.email ?? '',
      createdAt: f.createdAt.toISOString(),
    }));

    if (opts.status) {
      items = items.filter((f) => f.status === opts.status);
    }

    return {
      total: opts.status ? items.length : total,
      page,
      limit,
      items,
    };
  }

  // --------------------------------------------------
  // FEE DETAIL
  // --------------------------------------------------

  async detail(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const f = await this.prisma.fee.findFirst({
      where: { id, schoolId },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            email: true,
          },
        },
        payments: {
          where: { status: 'SUCCESS' },
          orderBy: { createdAt: 'desc' },
        },
        installments: {
          orderBy: { dueDate: 'asc' },
        },
      },
    });

    if (!f) {
      throw new NotFoundException('Fee not found');
    }

    const profile = await this.prisma.studentProfile.findUnique({
      where: { userId: f.studentId },
      include: {
        classRoom: {
          select: {
            name: true,
            section: true,
          },
        },
      },
    });

    const school = await this.prisma.school.findUnique({
      where: { id: schoolId },
      select: {
        name: true,
        addressLine1: true,
        city: true,
        state: true,
        phone: true,
        email: true,
        logoUrl: true,
      },
    });

    return {
      id: f.id,
      title: f.title,
      amount: f.amount,
      paidAmount: f.paidAmount,
      remainingAmount: this.remaining(f),
      status: this.feeStatus(f),
      dueDate: f.dueDate.toISOString(),
      paidAt: f.paidAt?.toISOString() ?? null,
      createdAt: f.createdAt.toISOString(),

      student: {
        userId: f.studentId,
        name: f.student?.name ?? '',
        email: f.student?.email ?? '',
        admissionNo: profile?.admissionNo ?? '',
        rollNo: profile?.rollNo ?? '',
        classLabel: profile?.classRoom
          ? `${profile.classRoom.name}-${profile.classRoom.section}`
          : '',
      },

      school: {
        name: school?.name ?? '',
        address: [
          school?.addressLine1,
          school?.city,
          school?.state,
        ].filter(Boolean).join(', '),
        phone: school?.phone ?? '',
        email: school?.email ?? '',
        logoUrl: school?.logoUrl ?? null,
      },

      payments: f.payments.map((p) => ({
        id: p.id,
        amount: p.amount,
        status: p.status,
        paymentMode: p.method,
        receiptNumber: p.reference,
        remarks: p.remarks,
        paidAt: p.paidAt?.toISOString() ?? null,
        createdAt: p.createdAt.toISOString(),
      })),

      installments: f.installments.map((i) => ({
        id: i.id,
        amount: i.amount,
        paidAmount: i.paidAmount,
        remainingAmount: Math.max(0, i.amount - i.paidAmount),
        dueDate: i.dueDate.toISOString(),
        status: i.status,
        paidAt: i.paidAt?.toISOString() ?? null,
        remarks: i.remarks,
      })),
    };
  }

  // --------------------------------------------------
  // ADMIN MANUAL PAYMENT COLLECTION
  // --------------------------------------------------

  async collect(
    user: JwtUser,
    id: string,
    body: {
      amount: number;
      paymentMode?: string;
      note?: string;
      reference?: string;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const amount = Number(body.amount);

    if (!Number.isSafeInteger(amount) || amount <= 0) {
      throw new BadRequestException(
        'Enter a valid payment amount.',
      );
    }

    const allowedModes = [
      'CASH',
      'CHEQUE',
      'BANK_TRANSFER',
      'UPI',
      'OTHER',
    ];

    const paymentMode = (
      body.paymentMode ?? 'CASH'
    ).toUpperCase();

    if (!allowedModes.includes(paymentMode)) {
      throw new BadRequestException('Invalid payment mode.');
    }

    const fee = await this.prisma.fee.findFirst({
      where: { id, schoolId },
    });

    if (!fee) {
      throw new NotFoundException('Fee not found');
    }

    const balance = this.remaining(fee);

    if (balance <= 0) {
      throw new ConflictException('Fee is already fully paid.');
    }

    if (amount > balance) {
      throw new BadRequestException(
        `Payment exceeds the remaining balance of ${balance}.`,
      );
    }

    const now = new Date();
    const receiptNumber = `FEE-${Date.now()}-${randomUUID()
      .slice(0, 8)
      .toUpperCase()}`;

    const result = await this.prisma.$transaction(async (tx) => {
      const updatedPaidAmount = fee.paidAmount + amount;
      const remainingAmount = fee.amount - updatedPaidAmount;

      const newStatus =
        remainingAmount <= 0
          ? 'PAID'
          : updatedPaidAmount > 0
            ? 'PARTIAL'
            : fee.dueDate < now
              ? 'OVERDUE'
              : 'PENDING';

      const payment = await tx.feePayment.create({
        data: {
          schoolId,
          feeId: fee.id,
          studentId: fee.studentId,
          amount,
          status: 'SUCCESS',
          method: paymentMode,
          reference: receiptNumber,
          remarks: body.note ?? null,
          paidAt: now,
        },
      });

      const updatedFee = await tx.fee.update({
        where: { id: fee.id },
        data: {
          paidAmount: updatedPaidAmount,
          status: newStatus,
          paidAt: remainingAmount <= 0 ? now : null,
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'fee.payment_collected',
          targetType: 'FeePayment',
          targetId: payment.id,
          metadata: {
            feeId: fee.id,
            title: fee.title,
            studentUserId: fee.studentId,
            amount,
            paymentMode,
            receiptNumber,
            remainingAmount,
          },
        },
      });

      return {
        payment,
        fee: updatedFee,
        remainingAmount,
      };
    });

    return {
      success: true,
      feeId: result.fee.id,
      paymentId: result.payment.id,
      amount: result.payment.amount,
      totalAmount: result.fee.amount,
      paidAmount: result.fee.paidAmount,
      remainingAmount: result.remainingAmount,
      status: result.fee.status,
      paymentMode: result.payment.method,
      receiptNumber,
      paidAt: result.payment.paidAt?.toISOString() ?? null,
      message: 'Payment recorded successfully.',
    };
  }


  // --------------------------------------------------
  // BULK FEE ASSIGNMENT
  // --------------------------------------------------

  async assign(
    user: JwtUser,
    body: {
      title: string;
      category?: string;
      amount: number;
      dueDate: string;
      assignTo:
        | 'CLASS'
        | 'SELECTED_STUDENTS'
        | 'ALL_ACTIVE_STUDENTS';
      classRoomId?: string;
      studentUserIds?: string[];
      installments?: Array<{
        amount: number;
        dueDate: string;
        remarks?: string;
      }>;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    // Validate basic fee information
    const title = body.title?.trim();
    const amount = Number(body.amount);
    const dueDate = new Date(body.dueDate);

    if (!title) {
      throw new BadRequestException('Fee title is required.');
    }

    if (!Number.isSafeInteger(amount) || amount <= 0) {
      throw new BadRequestException('Enter a valid fee amount.');
    }

    if (!body.dueDate || Number.isNaN(dueDate.getTime())) {
      throw new BadRequestException('Enter a valid due date.');
    }

    if (
      !['CLASS', 'SELECTED_STUDENTS', 'ALL_ACTIVE_STUDENTS'].includes(
        body.assignTo,
      )
    ) {
      throw new BadRequestException('Invalid fee assignment type.');
    }

    // Validate installments
    const installments = body.installments ?? [];

    const preparedInstallments = installments.map((item) => {
      const installmentAmount = Number(item.amount);
      const installmentDueDate = new Date(item.dueDate);

      if (
        !Number.isSafeInteger(installmentAmount) ||
        installmentAmount <= 0
      ) {
        throw new BadRequestException(
          'Every installment must have a valid positive amount.',
        );
      }

      if (
        !item.dueDate ||
        Number.isNaN(installmentDueDate.getTime())
      ) {
        throw new BadRequestException(
          'Every installment must have a valid due date.',
        );
      }

      return {
        amount: installmentAmount,
        dueDate: installmentDueDate,
        remarks: item.remarks?.trim() || null,
      };
    });

    if (
      preparedInstallments.length > 0 &&
      preparedInstallments.reduce((sum, item) => sum + item.amount, 0) !==
        amount
    ) {
      throw new BadRequestException(
        'The total installment amount must equal the fee amount.',
      );
    }

    // Validate class when assigning to a class
    if (body.assignTo === 'CLASS') {
      if (!body.classRoomId?.trim()) {
        throw new BadRequestException('Please select a class.');
      }

      const classRoom = await this.prisma.classRoom.findFirst({
        where: {
          id: body.classRoomId,
          schoolId,
        },
        select: { id: true },
      });

      if (!classRoom) {
        throw new NotFoundException(
          'Class not found in this institution.',
        );
      }
    }

    // Find eligible students belonging to this school
    const profileWhere: any = {
      schoolId,
      status: 'ACTIVE',
      user: {
        schoolId,
        status: 'ACTIVE',
        role: {
          in: ['STUDENT', 'COLLEGE_STUDENT'],
        },
      },
    };

    if (body.assignTo === 'CLASS') {
      profileWhere.classRoomId = body.classRoomId;
    }

    if (body.assignTo === 'SELECTED_STUDENTS') {
      const studentUserIds = [
        ...new Set(body.studentUserIds ?? []),
      ];

      if (studentUserIds.length === 0) {
        throw new BadRequestException(
          'Please select at least one student.',
        );
      }

      profileWhere.userId = {
        in: studentUserIds,
      };
    }

    const profiles = await this.prisma.studentProfile.findMany({
      where: profileWhere,
      select: {
        userId: true,
        user: {
          select: {
            name: true,
          },
        },
      },
    });

    if (profiles.length === 0) {
      throw new BadRequestException(
        'No active students found for this assignment.',
      );
    }

    if (body.assignTo === 'SELECTED_STUDENTS') {
      const requestedIds = new Set(body.studentUserIds ?? []);

      if (profiles.length !== requestedIds.size) {
        throw new BadRequestException(
          'One or more selected students are invalid, inactive, or belong to another institution.',
        );
      }
    }

    // Create one Fee record for each student
    const assignmentBatchId = randomUUID();
    const now = new Date();

    const result = await this.prisma.$transaction(async (tx) => {
      const createdFees: Array<{
  id: string;
  schoolId: string;
  studentId: string;
  title: string;
  category: string;
  assignmentBatchId: string | null;
  amount: number;
  paidAmount: number;
  status: string;
  dueDate: Date;
  paidAt: Date | null;
  createdAt: Date;
}> = [];

      for (const profile of profiles) {
        const fee = await tx.fee.create({
          data: {
            schoolId,
            studentId: profile.userId,
            title,
            category: body.category?.trim() || 'OTHER',
            assignmentBatchId,
            amount,
            paidAmount: 0,
            status: dueDate < now ? 'OVERDUE' : 'PENDING',
            dueDate,
            installments: {
              create: preparedInstallments.map((item) => ({
                amount: item.amount,
                dueDate: item.dueDate,
                status: 'PENDING',
                paidAmount: 0,
                remarks: item.remarks,
              })),
            },
          },
        });

        createdFees.push(fee);
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'fee.bulk_assigned',
          targetType: 'FeeAssignment',
          targetId: assignmentBatchId,
          metadata: {
            title,
            category: body.category?.trim() || 'OTHER',
            amount,
            dueDate: dueDate.toISOString(),
            assignTo: body.assignTo,
            classRoomId: body.classRoomId ?? null,
            studentCount: profiles.length,
            installmentCount: preparedInstallments.length,
            totalAssignedAmount: amount * profiles.length,
          },
        },
      });

      return createdFees;
    });

    return {
      success: true,
      assignmentBatchId,
      title,
      category: body.category?.trim() || 'OTHER',
      amountPerStudent: amount,
      assignedStudents: result.length,
      totalAssignedAmount: amount * result.length,
      installmentsPerStudent: preparedInstallments.length,
      fees: result.map((fee) => ({
        id: fee.id,
        studentUserId: fee.studentId,
        amount: fee.amount,
        status: fee.status,
        dueDate: fee.dueDate.toISOString(),
      })),
      message: `Fee successfully assigned to ${result.length} students.`,
    };
  }


  // --------------------------------------------------
  // GET ASSIGNABLE CLASSES AND STUDENTS
  // --------------------------------------------------

  async assignableStudents(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const [classes, students] = await Promise.all([
      this.prisma.classRoom.findMany({
        where: { schoolId },
        select: {
          id: true,
          name: true,
          section: true,
          academicYear: true,
        },
        orderBy: [
          { name: 'asc' },
          { section: 'asc' },
        ],
      }),

      this.prisma.studentProfile.findMany({
        where: {
          schoolId,
          status: 'ACTIVE',
          user: {
            schoolId,
            status: 'ACTIVE',
            role: {
              in: ['STUDENT', 'COLLEGE_STUDENT'],
            },
          },
        },
        select: {
          id: true,
          userId: true,
          admissionNo: true,
          rollNo: true,
          classRoomId: true,
          user: {
            select: {
              name: true,
              email: true,
            },
          },
          classRoom: {
            select: {
              name: true,
              section: true,
            },
          },
        },
        orderBy: [
          { rollNo: 'asc' },
          { admissionNo: 'asc' },
        ],
      }),
    ]);

    return {
      classes: classes.map((item) => ({
        id: item.id,
        name: item.name,
        section: item.section,
        academicYear: item.academicYear,
        label: `${item.name}-${item.section}`,
      })),

      students: students.map((student) => ({
        profileId: student.id,
        userId: student.userId,
        name: student.user.name,
        email: student.user.email,
        admissionNo: student.admissionNo,
        rollNo: student.rollNo,
        classRoomId: student.classRoomId,
        classLabel: student.classRoom
          ? `${student.classRoom.name}-${student.classRoom.section}`
          : 'Unassigned',
      })),

      summary: {
        totalClasses: classes.length,
        totalActiveStudents: students.length,
      },
    };
  }


  // --------------------------------------------------
  // FEE ASSIGNMENT HISTORY
  // --------------------------------------------------

  async assignmentHistory(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        assignmentBatchId: {
          not: null,
        },
      },
      select: {
        id: true,
        assignmentBatchId: true,
        title: true,
        category: true,
        amount: true,
        dueDate: true,
        createdAt: true,
        studentId: true,
        student: {
          select: {
            name: true,
          },
        },
      },
      orderBy: {
        createdAt: 'desc',
      },
    });

    const batches = new Map<string, any>();

    for (const fee of fees) {
      const batchId = fee.assignmentBatchId!;

      if (!batches.has(batchId)) {
        batches.set(batchId, {
          assignmentBatchId: batchId,
          title: fee.title,
          category: fee.category,
          amountPerStudent: fee.amount,
          dueDate: fee.dueDate.toISOString(),
          assignedAt: fee.createdAt.toISOString(),
          studentCount: 0,
          totalAssignedAmount: 0,
          students: [],
        });
      }

      const batch = batches.get(batchId);

      batch.studentCount++;
      batch.totalAssignedAmount += fee.amount;

      batch.students.push({
        feeId: fee.id,
        studentUserId: fee.studentId,
        studentName: fee.student?.name ?? '',
      });
    }

    return {
      totalAssignments: batches.size,
      assignments: Array.from(batches.values()),
    };
  }


  // --------------------------------------------------
  // CREATE FEE
  // --------------------------------------------------

  async create(
    user: JwtUser,
    body: {
      studentUserId: string;
      title: string;
      amount: number;
      dueDate: string;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    if (!body.studentUserId?.trim()) {
      throw new BadRequestException('Student is required.');
    }

    if (!body.title?.trim()) {
      throw new BadRequestException('Fee title is required.');
    }

    const amount = Number(body.amount);

    if (!Number.isSafeInteger(amount) || amount <= 0) {
      throw new BadRequestException('Enter a valid fee amount.');
    }

    const dueDate = new Date(body.dueDate);

    if (!body.dueDate || Number.isNaN(dueDate.getTime())) {
      throw new BadRequestException('Enter a valid due date.');
    }

    const student = await this.prisma.user.findFirst({
      where: {
        id: body.studentUserId,
        schoolId,
        role: 'STUDENT',
      },
      select: {
        id: true,
      },
    });

    if (!student) {
      throw new NotFoundException(
        'Student not found in this institution.',
      );
    }

    const created = await this.prisma.$transaction(async (tx) => {
      const fee = await tx.fee.create({
        data: {
          schoolId,
          studentId: student.id,
          title: body.title.trim(),
          amount,
          paidAmount: 0,
          status: dueDate < new Date() ? 'OVERDUE' : 'PENDING',
          dueDate,
        },
      });

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'fee.created',
          targetType: 'Fee',
          targetId: fee.id,
          metadata: {
            title: fee.title,
            amount: fee.amount,
            studentUserId: fee.studentId,
          },
        },
      });

      return fee;
    });

    return {
      id: created.id,
      title: created.title,
      amount: created.amount,
      paidAmount: created.paidAmount,
      remainingAmount: created.amount,
      status: created.status,
      dueDate: created.dueDate.toISOString(),
    };
  }

  // --------------------------------------------------
  // CLASS-WISE FEE REPORT
  // --------------------------------------------------

  async classWiseFeeDetail(
    user: JwtUser,
    classRoomId: string,
    status?: string,
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const classRoom = await this.prisma.classRoom.findFirst({
      where: { id: classRoomId, schoolId },
      select: {
        id: true,
        name: true,
        section: true,
      },
    });

    if (!classRoom) {
      throw new NotFoundException('Class not found');
    }

    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        classRoomId,
        status: 'ACTIVE',
      },
      select: {
        id: true,
        userId: true,
        admissionNo: true,
        rollNo: true,
        user: {
          select: {
            name: true,
            email: true,
          },
        },
      },
      orderBy: [
        { rollNo: 'asc' },
        { admissionNo: 'asc' },
      ],
    });

    const userIds = students.map((s) => s.userId);

    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        studentId: { in: userIds },
      },
      orderBy: { dueDate: 'asc' },
    });

    const feesByStudent = new Map<string, typeof fees>();

    for (const fee of fees) {
      const items = feesByStudent.get(fee.studentId) ?? [];
      items.push(fee);
      feesByStudent.set(fee.studentId, items);
    }

    const rows = students.map((student) => {
      const studentFees = feesByStudent.get(student.userId) ?? [];

      const expected = studentFees.reduce(
        (sum, fee) => sum + fee.amount,
        0,
      );

      const paid = studentFees.reduce(
        (sum, fee) => sum + fee.paidAmount,
        0,
      );

      const outstanding = Math.max(0, expected - paid);

      const pending = studentFees.reduce((sum, fee) => {
        return this.feeStatus(fee) === 'PENDING'
          ? sum + this.remaining(fee)
          : sum;
      }, 0);

      const overdue = studentFees.reduce((sum, fee) => {
        return this.feeStatus(fee) === 'OVERDUE'
          ? sum + this.remaining(fee)
          : sum;
      }, 0);

      const partial = studentFees.reduce((sum, fee) => {
        return this.feeStatus(fee) === 'PARTIAL'
          ? sum + this.remaining(fee)
          : sum;
      }, 0);

      let overallStatus:
        | 'PAID'
        | 'PENDING'
        | 'PARTIAL'
        | 'OVERDUE'
        | 'NO_FEES';

      if (studentFees.length === 0) {
        overallStatus = 'NO_FEES';
      } else if (overdue > 0) {
        overallStatus = 'OVERDUE';
      } else if (partial > 0) {
        overallStatus = 'PARTIAL';
      } else if (pending > 0) {
        overallStatus = 'PENDING';
      } else {
        overallStatus = 'PAID';
      }

      const lastPaymentDate = studentFees
        .filter((fee) => fee.paidAt)
        .map((fee) => fee.paidAt as Date)
        .sort((a, b) => b.getTime() - a.getTime())[0];

      return {
        studentProfileId: student.id,
        studentUserId: student.userId,
        name: student.user.name,
        email: student.user.email,
        admissionNo: student.admissionNo,
        rollNo: student.rollNo,
        feesCount: studentFees.length,
        expected,
        paid,
        pending,
        partial,
        overdue,
        outstanding,
        overallStatus,
        lastPaymentDate: lastPaymentDate?.toISOString() ?? null,
      };
    });

    const filtered = status
      ? rows.filter((row) => row.overallStatus === status)
      : rows;

    const totalExpected = rows.reduce(
      (sum, row) => sum + row.expected,
      0,
    );

    const totalPaid = rows.reduce(
      (sum, row) => sum + row.paid,
      0,
    );

    const totalOutstanding = Math.max(
      0,
      totalExpected - totalPaid,
    );

    return {
      classRoom: {
        id: classRoom.id,
        label: `${classRoom.name}-${classRoom.section}`,
        name: classRoom.name,
        section: classRoom.section,
      },

      summary: {
        totalStudents: students.length,
        studentsWithFees: rows.filter((r) => r.feesCount > 0).length,
        fullyPaid: rows.filter((r) => r.overallStatus === 'PAID').length,
        pending: rows.filter((r) => r.overallStatus === 'PENDING').length,
        partial: rows.filter((r) => r.overallStatus === 'PARTIAL').length,
        overdue: rows.filter((r) => r.overallStatus === 'OVERDUE').length,
        noFees: rows.filter((r) => r.overallStatus === 'NO_FEES').length,
        expected: totalExpected,
        paid: totalPaid,
        outstanding: totalOutstanding,
        collectionPercent:
          totalExpected > 0
            ? Math.round((totalPaid / totalExpected) * 100)
            : 0,
      },

      rows: filtered,
    };
  }

  // --------------------------------------------------
  // FEE ANALYTICS
  // --------------------------------------------------

  async analytics(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const fees = await this.prisma.fee.findMany({
      where: { schoolId },
      select: {
        amount: true,
        paidAmount: true,
        dueDate: true,
      },
    });

    let pendingAmount = 0;
    let overdueAmount = 0;
    let paidAmount = 0;
    let pendingCount = 0;
    let overdueCount = 0;
    let paidCount = 0;

    for (const fee of fees) {
      const balance = this.remaining(fee);
      const status = this.feeStatus(fee);

      paidAmount += fee.paidAmount;

      if (status === 'PAID') {
        paidCount++;
      } else if (status === 'OVERDUE') {
        overdueAmount += balance;
        overdueCount++;
      } else {
        pendingAmount += balance;
        pendingCount++;
      }
    }

    const now = new Date();
    const startDate = new Date(
      now.getFullYear(),
      now.getMonth() - 5,
      1,
    );

    const payments = await this.prisma.feePayment.findMany({
      where: {
        schoolId,
        status: 'SUCCESS',
        paidAt: {
          gte: startDate,
          lt: new Date(now.getFullYear(), now.getMonth() + 1, 1),
        },
      },
      select: {
        amount: true,
        paidAt: true,
      },
    });

    const months: {
      month: string;
      collected: number;
      count: number;
    }[] = [];

    for (let i = 5; i >= 0; i--) {
      const date = new Date(
        now.getFullYear(),
        now.getMonth() - i,
        1,
      );

      const year = date.getFullYear();
      const monthIndex = date.getMonth();

      const monthPayments = payments.filter((payment) => {
        if (!payment.paidAt) return false;

        return (
          payment.paidAt.getFullYear() === year &&
          payment.paidAt.getMonth() === monthIndex
        );
      });

      months.push({
        month: `${year}-${String(monthIndex + 1).padStart(2, '0')}`,
        collected: monthPayments.reduce(
          (sum, payment) => sum + payment.amount,
          0,
        ),
        count: monthPayments.length,
      });
    }

    return {
      statusBreakdown: {
        pending: {
          amount: pendingAmount,
          count: pendingCount,
        },
        overdue: {
          amount: overdueAmount,
          count: overdueCount,
        },
        paid: {
          amount: paidAmount,
          count: paidCount,
        },
      },
      monthlyTrend: months,
    };
  }
}
