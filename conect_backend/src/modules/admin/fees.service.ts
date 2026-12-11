
import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ConflictException,
} from '@nestjs/common';
import { randomUUID } from 'crypto';
import * as XLSX from 'xlsx';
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
    const now = new Date();
    const todayStart = new Date(now);
    todayStart.setUTCHours(0, 0, 0, 0);
    const monthStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1));

    const [fees, recent, methodTotals, today, month, pendingVerificationCount] = await Promise.all([
      this.prisma.fee.findMany({
        where: { schoolId },
        select: {
          id: true,
          amount: true,
          paidAmount: true,
          dueDate: true,
        },
      }),

      this.prisma.feePayment.findMany({
        where: { schoolId, status: 'SUCCESS' },
        orderBy: { paidAt: 'desc' },
        take: 10,
        include: {
          fee: { select: { id: true, title: true, amount: true, paidAmount: true, dueDate: true } },
          student: { select: { name: true } },
        },
      }),
      this.prisma.feePayment.groupBy({
        by: ['method'],
        where: { schoolId, status: 'SUCCESS' },
        _sum: { amount: true },
        _count: { _all: true },
      }),
      this.prisma.feePayment.aggregate({
        where: { schoolId, status: 'SUCCESS', paidAt: { gte: todayStart } },
        _sum: { amount: true },
      }),
      this.prisma.feePayment.aggregate({
        where: { schoolId, status: 'SUCCESS', paidAt: { gte: monthStart } },
        _sum: { amount: true },
      }),
      this.prisma.feePayment.count({ where: { schoolId, status: 'PENDING' } }),
    ]);

    let pendingAmount = 0;
    let overdueAmount = 0;
    let collectedAmount = 0;
    let pendingCount = 0;
    let overdueCount = 0;
    const totalDemand = fees.reduce((sum, fee) => sum + fee.amount, 0);

    for (const fee of fees) {
      const balance = this.remaining(fee);
      const status = this.feeStatus(fee);

      collectedAmount += fee.paidAmount;

      if (status === 'OVERDUE') {
        overdueAmount += balance;
        overdueCount++;
      } else if (status !== 'PAID') {
        pendingAmount += balance;
        pendingCount++;
      }
    }

    const amountFor = (method: string[]) => methodTotals
      .filter((row) => row.method != null && method.includes(row.method))
      .reduce((sum, row) => sum + (row._sum.amount ?? 0), 0);

    return {
      totalDemand,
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
        count: methodTotals.reduce((count, row) => count + row._count._all, 0),
      },
      todayCollection: today._sum.amount ?? 0,
      monthlyCollection: month._sum.amount ?? 0,
      cashCollection: amountFor(['CASH']),
      bankTransferCollection: amountFor(['BANK_TRANSFER']),
      chequeCollection: amountFor(['CHEQUE']),
      onlineCollection: amountFor(['UPI', 'CARD', 'NETBANKING', 'ONLINE_GATEWAY', 'RAZORPAY']),
      pendingVerificationCount,
      totalOutstanding: pendingAmount + overdueAmount,
      recent: recent.map((payment) => ({
        id: payment.fee.id,
        title: payment.fee.title,
        amount: payment.amount,
        paidAmount: payment.amount,
        remainingAmount: this.remaining(payment.fee),
        status: 'PAID',
        dueDate: payment.fee.dueDate.toISOString(),
        paidAt: payment.paidAt?.toISOString() ?? null,
        studentName: payment.student?.name ?? '',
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
      bankName?: string;
      instrumentNumber?: string;
      instrumentDate?: string;
      proofUrl?: string;
      collectedAt?: string;
    },
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    const amount = Number(body.amount);

    if (!Number.isSafeInteger(amount) || amount <= 0) {
      throw new BadRequestException(
        'Enter a valid payment amount.',
      );
    }

    const allowedModes = ['CASH', 'CHEQUE', 'BANK_TRANSFER', 'UPI'];

    const paymentMode = (
      body.paymentMode ?? 'CASH'
    ).toUpperCase();

    if (!allowedModes.includes(paymentMode)) {
      throw new BadRequestException('Invalid payment mode.');
    }

    const transactionReference = body.reference?.trim() || null;
    const bankName = body.bankName?.trim() || null;
    const instrumentNumber = body.instrumentNumber?.trim() || null;
    const instrumentDate = body.instrumentDate
      ? new Date(body.instrumentDate)
      : null;
    const collectedAt = body.collectedAt
      ? new Date(body.collectedAt)
      : new Date();

    if (paymentMode === 'BANK_TRANSFER' && (!bankName || !transactionReference)) {
      throw new BadRequestException(
        'Bank name and UTR / transaction reference are required.',
      );
    }

    if (paymentMode === 'CHEQUE' && (!bankName || !instrumentNumber || !instrumentDate)) {
      throw new BadRequestException(
        'Cheque number, bank name, and cheque date are required.',
      );
    }

    if (paymentMode === 'UPI' && !transactionReference) {
      throw new BadRequestException('UPI transaction reference is required.');
    }

    if (
      (instrumentDate && Number.isNaN(instrumentDate.getTime())) ||
      Number.isNaN(collectedAt.getTime())
    ) {
      throw new BadRequestException('Enter a valid collection or instrument date.');
    }

    if (transactionReference) {
      const duplicate = await this.prisma.feePayment.findFirst({
        where: { schoolId, method: paymentMode, transactionReference },
        select: { id: true },
      });
      if (duplicate) {
        throw new ConflictException(
          'This transaction reference has already been submitted for this institution.',
        );
      }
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

    const now = paymentMode === 'CASH' ? collectedAt : new Date();
    const receiptNumber = paymentMode === 'CASH'
      ? `FEE-${Date.now()}-${randomUUID().slice(0, 8).toUpperCase()}`
      : null;
    const status = paymentMode === 'CASH' ? 'SUCCESS' : 'PENDING';

    const result = await this.prisma.$transaction(async (tx) => {
      const payment = await tx.feePayment.create({
        data: {
          schoolId,
          feeId: fee.id,
          studentId: fee.studentId,
          amount,
          status,
          method: paymentMode,
          reference: receiptNumber,
          receiptNumber,
          transactionReference,
          bankName,
          instrumentNumber,
          instrumentDate,
          proofUrl: body.proofUrl?.trim() || null,
          remarks: body.note ?? null,
          collectedById: user.id,
          paidAt: status === 'SUCCESS' ? now : null,
        },
      });

      let updatedFee = fee;
      let remainingAmount = balance;

      if (status === 'SUCCESS') {
        const updatedPaidAmount = fee.paidAmount + amount;
        remainingAmount = fee.amount - updatedPaidAmount;
        const newStatus = remainingAmount <= 0
          ? 'PAID'
          : updatedPaidAmount > 0
            ? 'PARTIAL'
            : fee.dueDate < now
              ? 'OVERDUE'
              : 'PENDING';

        const changed = await tx.fee.updateMany({
          where: { id: fee.id, schoolId, paidAmount: fee.paidAmount },
          data: {
            paidAmount: updatedPaidAmount,
            status: newStatus,
            paidAt: remainingAmount <= 0 ? now : null,
          },
        });

        if (changed.count !== 1) {
          throw new ConflictException(
            'This fee changed while collecting payment. Refresh and try again.',
          );
        }

        updatedFee = await tx.fee.findFirstOrThrow({
          where: { id: fee.id, schoolId },
        });
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: status === 'SUCCESS'
            ? 'fee.payment_collected'
            : 'fee.payment_submitted_for_verification',
          targetType: 'FeePayment',
          targetId: payment.id,
          metadata: {
            feeId: fee.id,
            title: fee.title,
            studentUserId: fee.studentId,
            amount,
            paymentMode,
            receiptNumber,
            transactionReference,
            status,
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
      paymentStatus: result.payment.status,
      paymentMode: result.payment.method,
      receiptNumber,
      paidAt: result.payment.paidAt?.toISOString() ?? null,
      message: status === 'SUCCESS'
        ? 'Cash payment recorded successfully.'
        : 'Payment submitted and is awaiting verification. The fee balance has not changed.',
    };
  }

  async pendingPayments(user: JwtUser, page = 1, limit = 30) {
    const { schoolId } = this.schoolScope.scope(user);
    const safePage = Math.max(1, Number(page) || 1);
    const safeLimit = Math.min(100, Math.max(1, Number(limit) || 30));
    const where = { schoolId, status: 'PENDING' as const };

    const [items, total] = await Promise.all([
      this.prisma.feePayment.findMany({
        where,
        include: {
          fee: { select: { id: true, title: true, amount: true, dueDate: true } },
          student: {
            select: {
              id: true,
              name: true,
              studentProfile: {
                select: {
                  admissionNo: true,
                  classRoom: { select: { name: true, section: true } },
                },
              },
            },
          },
        },
        orderBy: { createdAt: 'asc' },
        skip: (safePage - 1) * safeLimit,
        take: safeLimit,
      }),
      this.prisma.feePayment.count({ where }),
    ]);

    return {
      total,
      page: safePage,
      limit: safeLimit,
      items: items.map((payment) => ({
        id: payment.id,
        feeId: payment.feeId,
        studentId: payment.studentId,
        studentName: payment.student.name,
        admissionNo: payment.student.studentProfile?.admissionNo ?? '',
        classLabel: payment.student.studentProfile?.classRoom
          ? `${payment.student.studentProfile.classRoom.name}-${payment.student.studentProfile.classRoom.section}`
          : '',
        feeTitle: payment.fee.title,
        amount: payment.amount,
        paymentMode: payment.method ?? 'OTHER',
        transactionReference: payment.transactionReference,
        bankName: payment.bankName,
        instrumentNumber: payment.instrumentNumber,
        instrumentDate: payment.instrumentDate?.toISOString() ?? null,
        proofUrl: payment.proofUrl,
        remarks: payment.remarks,
        createdAt: payment.createdAt.toISOString(),
      })),
    };
  }

  async transactionReport(user: JwtUser, from?: string, to?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const parseDateBoundary = (value: string) =>
      /^\d{4}-\d{2}-\d{2}$/.test(value)
        ? new Date(`${value}T00:00:00.000Z`)
        : new Date(value);
    const fromDate = from ? parseDateBoundary(from) : null;
    const toDate = to ? parseDateBoundary(to) : null;

    if (!fromDate || !toDate || Number.isNaN(fromDate.getTime()) || Number.isNaN(toDate.getTime())) {
      throw new BadRequestException('Select a valid start and end date.');
    }
    if (fromDate > toDate) {
      throw new BadRequestException('The start date must be before the end date.');
    }

    const endExclusive = new Date(toDate);
    if (/^\d{4}-\d{2}-\d{2}$/.test(to!)) {
      endExclusive.setUTCDate(endExclusive.getUTCDate() + 1);
    }
    const where = {
      schoolId,
      status: 'SUCCESS' as const,
      paidAt: { gte: fromDate, lt: endExclusive },
    };

    const [payments, summary] = await Promise.all([
      this.prisma.feePayment.findMany({
        where,
        orderBy: [{ paidAt: 'desc' }, { createdAt: 'desc' }],
        include: {
          fee: { select: { id: true, title: true } },
          student: {
            select: {
              name: true,
              studentProfile: {
                select: {
                  admissionNo: true,
                  classRoom: { select: { name: true, section: true } },
                },
              },
            },
          },
          collectedBy: { select: { name: true } },
        },
      }),
      this.prisma.feePayment.aggregate({
        where,
        _sum: { amount: true },
        _count: { _all: true },
      }),
    ]);

    return {
      from: fromDate.toISOString(),
      to: new Date(endExclusive.getTime() - 1).toISOString(),
      totalAmount: summary._sum.amount ?? 0,
      totalTransactions: summary._count._all,
      items: payments.map((payment) => {
        const profile = payment.student.studentProfile;
        const classroom = profile?.classRoom;
        return {
          id: payment.id,
          feeId: payment.feeId,
          feeTitle: payment.fee.title,
          studentName: payment.student.name,
          admissionNo: profile?.admissionNo ?? '',
          classLabel: classroom
            ? `${classroom.name}${classroom.section ? `-${classroom.section}` : ''}`
            : '',
          amount: payment.amount,
          paymentMode: payment.method ?? 'OTHER',
          receiptNumber: payment.receiptNumber,
          transactionReference: payment.transactionReference ?? payment.reference,
          collectedBy: payment.collectedBy?.name ?? '',
          paidAt: payment.paidAt?.toISOString() ?? null,
        };
      }),
    };
  }

  async transactionReportWorkbook(user: JwtUser, from?: string, to?: string) {
    const report = await this.transactionReport(user, from, to);
    const columns = [
      'Transaction ID',
      'Student',
      'Admission No.',
      'Class',
      'Fee',
      'Amount (INR)',
      'Payment Method',
      'Receipt Number',
      'Transaction Reference',
      'Collected By',
      'Paid At',
    ];
    const rows: Record<string, string | number>[] = report.items.map((item) => ({
      'Transaction ID': item.id,
      Student: item.studentName,
      'Admission No.': item.admissionNo,
      Class: item.classLabel,
      Fee: item.feeTitle,
      'Amount (INR)': item.amount,
      'Payment Method': item.paymentMode,
      'Receipt Number': item.receiptNumber ?? '',
      'Transaction Reference': item.transactionReference ?? '',
      'Collected By': item.collectedBy,
      'Paid At': item.paidAt
        ? new Date(item.paidAt).toLocaleString('en-IN', { timeZone: 'Asia/Kolkata' })
        : '',
    }));

    const workbook = XLSX.utils.book_new();
    const transactionSheet = XLSX.utils.aoa_to_sheet([
      columns,
      ...rows.map((row) => columns.map((column) => row[column] ?? '')),
    ]);
    transactionSheet['!cols'] = columns.map((column) => ({
      wch: Math.min(
        Math.max(
          column.length + 2,
          ...rows.map((row) => String(row[column] ?? '').length + 2),
        ),
        40,
      ),
    }));
    XLSX.utils.book_append_sheet(workbook, transactionSheet, 'Transactions');

    const summarySheet = XLSX.utils.aoa_to_sheet([
      ['Date-wise Transaction Report'],
      [
        'From',
        new Date(report.from).toLocaleDateString('en-IN', {
          timeZone: 'Asia/Kolkata',
        }),
      ],
      [
        'Through',
        new Date(report.to).toLocaleDateString('en-IN', {
          timeZone: 'Asia/Kolkata',
        }),
      ],
      ['Successful Collections (INR)', report.totalAmount],
      ['Transaction Count', report.totalTransactions],
    ]);
    XLSX.utils.book_append_sheet(workbook, summarySheet, 'Summary');
    return XLSX.write(workbook, { type: 'buffer', bookType: 'xlsx' }) as Buffer;
  }

  async verifyPayment(user: JwtUser, paymentId: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const now = new Date();

    return this.prisma.$transaction(async (tx) => {
      const payment = await tx.feePayment.findFirst({
        where: { id: paymentId, schoolId },
        include: { fee: true },
      });

      if (!payment) throw new NotFoundException('Payment not found.');
      if (payment.status === 'SUCCESS') {
        return { success: true, status: 'SUCCESS', receiptNumber: payment.receiptNumber ?? payment.reference };
      }
      if (payment.status !== 'PENDING') {
        throw new ConflictException('Only pending payments can be verified.');
      }

      const balance = this.remaining(payment.fee);
      if (payment.amount > balance) {
        throw new ConflictException('Payment exceeds the current outstanding balance.');
      }

      const updatedPaidAmount = payment.fee.paidAmount + payment.amount;
      const remainingAmount = payment.fee.amount - updatedPaidAmount;
      const feeStatus = remainingAmount <= 0
        ? 'PAID'
        : updatedPaidAmount > 0
          ? 'PARTIAL'
          : payment.fee.dueDate < now
            ? 'OVERDUE'
            : 'PENDING';
      const receiptNumber = `FEE-${Date.now()}-${randomUUID().slice(0, 8).toUpperCase()}`;

      const feeUpdate = await tx.fee.updateMany({
        where: {
          id: payment.feeId,
          schoolId,
          paidAmount: payment.fee.paidAmount,
        },
        data: {
          paidAmount: updatedPaidAmount,
          status: feeStatus,
          paidAt: remainingAmount <= 0 ? now : null,
        },
      });
      if (feeUpdate.count !== 1) {
        throw new ConflictException('Fee changed during verification. Refresh and retry.');
      }

      const paymentUpdate = await tx.feePayment.updateMany({
        where: { id: payment.id, schoolId, status: 'PENDING' },
        data: {
          status: 'SUCCESS',
          reference: receiptNumber,
          receiptNumber,
          verifiedById: user.id,
          verifiedAt: now,
          paidAt: now,
        },
      });
      if (paymentUpdate.count !== 1) {
        throw new ConflictException('Payment was already processed. Refresh and retry.');
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'fee.payment_verified',
          targetType: 'FeePayment',
          targetId: payment.id,
          metadata: {
            feeId: payment.feeId,
            studentId: payment.studentId,
            amount: payment.amount,
            method: payment.method,
            receiptNumber,
            transactionReference: payment.transactionReference,
            remainingAmount,
          },
        },
      });

      return { success: true, status: 'SUCCESS', receiptNumber, remainingAmount };
    });
  }

  async rejectPayment(user: JwtUser, paymentId: string, reason: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const rejectionReason = reason.trim();
    if (!rejectionReason) {
      throw new BadRequestException('A rejection reason is required.');
    }

    return this.prisma.$transaction(async (tx) => {
      const payment = await tx.feePayment.findFirst({
        where: { id: paymentId, schoolId },
      });
      if (!payment) throw new NotFoundException('Payment not found.');
      if (payment.status !== 'PENDING') {
        throw new ConflictException('Only pending payments can be rejected.');
      }

      const result = await tx.feePayment.updateMany({
        where: { id: payment.id, schoolId, status: 'PENDING' },
        data: {
          status: 'REJECTED',
          rejectionReason,
          verifiedById: user.id,
          verifiedAt: new Date(),
        },
      });
      if (result.count !== 1) {
        throw new ConflictException('Payment was already processed. Refresh and retry.');
      }

      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'fee.payment_rejected',
          targetType: 'FeePayment',
          targetId: payment.id,
          metadata: {
            feeId: payment.feeId,
            studentId: payment.studentId,
            amount: payment.amount,
            method: payment.method,
            transactionReference: payment.transactionReference,
            rejectionReason,
          },
        },
      });

      return { success: true, status: 'REJECTED' };
    });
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
