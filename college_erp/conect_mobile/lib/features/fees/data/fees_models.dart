// ═══════════════════════════════════════════════════════════════════════════
//  FEES MODELS — mirror the backend /colleges/:id/fees responses.
// ═══════════════════════════════════════════════════════════════════════════

String _s(dynamic v) => v?.toString() ?? '';
double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;

/// Normalize academic-year strings to the backend's canonical ASCII-hyphen
/// form (e.g. "2026–2027" with en-dash → "2026-2027"). The backend stores
/// and matches exact strings, so en-dashes must never reach it.
String normalizeAcademicYear(String raw) =>
    raw.replaceAll('–', '-').replaceAll('—', '-').trim();

// ── Dashboard ──────────────────────────────────────────────
class FeesSummary {
  final double collected;
  final double pending;
  final int totalStudents;
  final int fullyPaid;
  final int fullyPaidPercent;
  final String currency;
  const FeesSummary({
    required this.collected,
    required this.pending,
    required this.totalStudents,
    required this.fullyPaid,
    required this.fullyPaidPercent,
    required this.currency,
  });

  factory FeesSummary.fromJson(Map<String, dynamic> j) => FeesSummary(
        collected: _d(j['collected']),
        pending: _d(j['pending']),
        totalStudents: _i(j['totalStudents']),
        fullyPaid: _i(j['fullyPaid']),
        fullyPaidPercent: _i(j['fullyPaidPercent']),
        currency: _s(j['currency']).isEmpty ? 'INR' : _s(j['currency']),
      );

  static final FeesSummary empty = FeesSummary(
      collected: 0, pending: 0, totalStudents: 0, fullyPaid: 0, fullyPaidPercent: 0, currency: 'INR');
}

class CollectionPoint {
  final String label;
  final double amount;
  const CollectionPoint(this.label, this.amount);
  factory CollectionPoint.fromJson(Map<String, dynamic> j) =>
      CollectionPoint(_s(j['label']), _d(j['amount']));
}

class DeptShare {
  final String name;
  final double percent;
  final double amount;
  final String color; // hex color like #RRGGBB
  const DeptShare(this.name, this.percent, this.amount, this.color);
  factory DeptShare.fromJson(Map<String, dynamic> j) => DeptShare(
        _s(j['name']),
        _d(j['percent']),
        _d(j['amount']),
        _s(j['color']),
      );
}

class FeesTransaction {
  final String id;
  final String receiptNo;
  final String name;
  final String studentId;
  final String mode;
  final double amount;
  final String time;
  final String status; // SUCCESS | REFUNDED | FAILED
  final String type; // upi | bank | refund
  const FeesTransaction({
    required this.id,
    required this.receiptNo,
    required this.name,
    required this.studentId,
    required this.mode,
    required this.amount,
    required this.time,
    required this.status,
    required this.type,
  });
  factory FeesTransaction.fromJson(Map<String, dynamic> j) => FeesTransaction(
        id: _s(j['id']),
        receiptNo: _s(j['receiptNo']),
        name: _s(j['name']),
        studentId: _s(j['studentId']),
        mode: _s(j['mode']),
        amount: _d(j['amount']),
        time: _s(j['time']),
        status: _s(j['status']),
        type: _s(j['type']),
      );

  bool get isRefund => type == 'refund' || status == 'REFUNDED';
  String get displayStatus {
    if (status == 'REFUNDED') return 'Refunded';
    if (status == 'SUCCESS') return 'Successful';
    if (status == 'FAILED') return 'Failed';
    return status;
  }
}

class FeesDashboard {
  final FeesSummary summary;
  final List<CollectionPoint> collection;
  final List<DeptShare> departments;
  final List<FeesTransaction> transactions;
  const FeesDashboard({
    required this.summary,
    required this.collection,
    required this.departments,
    required this.transactions,
  });

  factory FeesDashboard.fromJson(Map<String, dynamic> j) => FeesDashboard(
        summary: FeesSummary.fromJson(
            (j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
        collection: ((j['collection'] as List?) ?? [])
            .map((e) => CollectionPoint.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        departments: ((j['departments'] as List?) ?? [])
            .map((e) => DeptShare.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        transactions: ((j['transactions'] as List?) ?? [])
            .map((e) => FeesTransaction.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );

  static FeesDashboard empty() => FeesDashboard(
        summary: FeesSummary.empty,
        collection: const [],
        departments: const [],
        transactions: const [],
      );
}

// ── Students (collect / due) ───────────────────────────────
class FeeStudentRow {
  final String studentFeeId;
  final String studentId;
  final String name;
  final String admissionNo;
  final String? course;
  final String? department;
  final String? semester;
  final String academicYear;
  final String feeType;
  final double total;
  final double paid;
  final double pending;
  final String dueDate;
  final String status; // PAID | PARTIAL | PENDING | OVERDUE
  const FeeStudentRow({
    required this.studentFeeId,
    required this.studentId,
    required this.name,
    required this.admissionNo,
    this.course,
    this.department,
    this.semester,
    required this.academicYear,
    required this.feeType,
    required this.total,
    required this.paid,
    required this.pending,
    required this.dueDate,
    required this.status,
  });
  factory FeeStudentRow.fromJson(Map<String, dynamic> j) {
    return FeeStudentRow(
      studentFeeId: _s(j['studentFeeId']),
      studentId: _s(j['studentId']),
      name: _s(j['name']),
      admissionNo: _s(j['admissionNo']),
      course: j['course']?.toString(),
      department: j['department']?.toString(),
      semester: j['semester']?.toString(),
      academicYear: _s(j['academicYear']),
      feeType: _s(j['feeType']),
      total: _d(j['total']),
      paid: _d(j['paid']),
      pending: _d(j['pending']),
      dueDate: _s(j['dueDate']),
      status: _s(j['status']),
    );
  }

  bool get isPaid => status == 'PAID' || pending <= 0;
  String get displayStatus {
    switch (status) {
      case 'PAID':
        return 'Fully Paid';
      case 'PARTIAL':
        return 'Partially Paid';
      case 'OVERDUE':
        return 'Overdue';
      default:
        return 'Pending';
    }
  }
}

class FeeStudentsSummary {
  final double totalOutstanding;
  final int overdue;
  final int dueSoon;
  final int total;
  const FeeStudentsSummary({
    required this.totalOutstanding,
    required this.overdue,
    required this.dueSoon,
    required this.total,
  });
  factory FeeStudentsSummary.fromJson(Map<String, dynamic> j) =>
      FeeStudentsSummary(
        totalOutstanding: _d(j['totalOutstanding']),
        overdue: _i(j['overdue']),
        dueSoon: _i(j['dueSoon']),
        total: _i(j['total']),
      );
  static const FeeStudentsSummary empty =
      FeeStudentsSummary(totalOutstanding: 0, overdue: 0, dueSoon: 0, total: 0);
}

class FeeStudentsResult {
  final List<FeeStudentRow> students;
  final FeeStudentsSummary summary;
  const FeeStudentsResult({required this.students, required this.summary});
  factory FeeStudentsResult.fromJson(Map<String, dynamic> j) => FeeStudentsResult(
        students: ((j['students'] as List?) ?? [])
            .map((e) => FeeStudentRow.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        summary: FeeStudentsSummary.fromJson(
            (j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
  static FeeStudentsResult empty() =>
      const FeeStudentsResult(students: [], summary: FeeStudentsSummary.empty);
}

// ── Receipts ───────────────────────────────────────────────
class ReceiptRow {
  final String id;
  final String receiptNo;
  final String name;
  final String admissionNo;
  final String? course;
  final String mode;
  final double amount;
  final String? reference;
  final String status;
  final String paidAt;
  const ReceiptRow({
    required this.id,
    required this.receiptNo,
    required this.name,
    required this.admissionNo,
    this.course,
    required this.mode,
    required this.amount,
    this.reference,
    required this.status,
    required this.paidAt,
  });
  factory ReceiptRow.fromJson(Map<String, dynamic> j) => ReceiptRow(
        id: _s(j['id']),
        receiptNo: _s(j['receiptNo']),
        name: _s(j['name']),
        admissionNo: _s(j['admissionNo']),
        course: j['course']?.toString(),
        mode: _s(j['mode']),
        amount: _d(j['amount']),
        reference: j['reference']?.toString(),
        status: _s(j['status']),
        paidAt: _s(j['paidAt']),
      );

  bool get isRefunded => status == 'REFUNDED';
  String get displayStatus => status == 'SUCCESS' ? 'Paid' : status == 'REFUNDED' ? 'Refunded' : status;
}

class ReceiptsSummary {
  final double totalPaid;
  final double totalRefunded;
  final int paidCount;
  const ReceiptsSummary({
    required this.totalPaid,
    required this.totalRefunded,
    required this.paidCount,
  });
  factory ReceiptsSummary.fromJson(Map<String, dynamic> j) => ReceiptsSummary(
        totalPaid: _d(j['totalPaid']),
        totalRefunded: _d(j['totalRefunded']),
        paidCount: _i(j['paidCount']),
      );
  static const ReceiptsSummary empty = ReceiptsSummary(totalPaid: 0, totalRefunded: 0, paidCount: 0);
}

class ReceiptsResult {
  final List<ReceiptRow> receipts;
  final ReceiptsSummary summary;
  const ReceiptsResult({required this.receipts, required this.summary});
  factory ReceiptsResult.fromJson(Map<String, dynamic> j) => ReceiptsResult(
        receipts: ((j['receipts'] as List?) ?? [])
            .map((e) => ReceiptRow.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        summary: ReceiptsSummary.fromJson(
            (j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
  static ReceiptsResult empty() =>
      const ReceiptsResult(receipts: [], summary: ReceiptsSummary.empty);
}

class ReceiptDetail {
  final String id;
  final String receiptNo;
  final String name;
  final String admissionNo;
  final String? course;
  final String? semester;
  final String? academicYear;
  final double amount;
  final String mode;
  final String? reference;
  final String? note;
  final String status;
  final String paidAt;
  final String? collectedBy;
  const ReceiptDetail({
    required this.id,
    required this.receiptNo,
    required this.name,
    required this.admissionNo,
    this.course,
    this.semester,
    this.academicYear,
    required this.amount,
    required this.mode,
    this.reference,
    this.note,
    required this.status,
    required this.paidAt,
    this.collectedBy,
  });
  factory ReceiptDetail.fromJson(Map<String, dynamic> j) => ReceiptDetail(
        id: _s(j['id']),
        receiptNo: _s(j['receiptNo']),
        name: _s(j['name']),
        admissionNo: _s(j['admissionNo']),
        course: j['course']?.toString(),
        semester: j['semester']?.toString(),
        academicYear: j['academicYear']?.toString(),
        amount: _d(j['amount']),
        mode: _s(j['mode']),
        reference: j['reference']?.toString(),
        note: j['note']?.toString(),
        status: _s(j['status']),
        paidAt: _s(j['paidAt']),
        collectedBy: j['collectedBy']?.toString(),
      );
}

// ── Reports ────────────────────────────────────────────────
class ReportPoint {
  final String label;
  final double amount;
  const ReportPoint(this.label, this.amount);
  factory ReportPoint.fromJson(Map<String, dynamic> j) =>
      ReportPoint(_s(j['label']), _d(j['amount']));
}

class ReportSummary {
  final double totalCollected;
  final double totalBilled;
  final double best;
  final double average;
  final int periods;
  const ReportSummary({
    required this.totalCollected,
    required this.totalBilled,
    required this.best,
    required this.average,
    required this.periods,
  });
  factory ReportSummary.fromJson(Map<String, dynamic> j) => ReportSummary(
        totalCollected: _d(j['totalCollected']),
        totalBilled: _d(j['totalBilled']),
        best: _d(j['best']),
        average: _d(j['average']),
        periods: _i(j['periods']),
      );
  static const ReportSummary empty =
      ReportSummary(totalCollected: 0, totalBilled: 0, best: 0, average: 0, periods: 0);
}

class FeesReport {
  final String period;
  final List<ReportPoint> points;
  final List<DeptShare> departments;
  final ReportSummary summary;
  const FeesReport({
    required this.period,
    required this.points,
    required this.departments,
    required this.summary,
  });
  factory FeesReport.fromJson(Map<String, dynamic> j) => FeesReport(
        period: _s(j['period']),
        points: ((j['points'] as List?) ?? [])
            .map((e) => ReportPoint.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        departments: ((j['departments'] as List?) ?? [])
            .map((e) => DeptShare.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        summary: ReportSummary.fromJson(
            (j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
  static FeesReport empty(String period) => FeesReport(
        period: period,
        points: const [],
        departments: const [],
        summary: ReportSummary.empty,
      );
  }

// ════════════════════════════════════════════════════════════════════════
// NEW REPORT MODELS (8 Reports)
// ════════════════════════════════════════════════════════════════════════

// 1. Fee Collection Report
class FeeCollectionReceipt {
  final String id;
  final String receiptNo;
  final String studentName;
  final String studentId;
  final String? admissionNo;
  final String feeType;
  final String academicYear;
  final int semester;
  final String mode;
  final double amount;
  final String reference;
  final String note;
  final String paidAt;
  final String status;
  final String collectedBy;
  const FeeCollectionReceipt({
    required this.id, required this.receiptNo, required this.studentName,
    required this.studentId, this.admissionNo, required this.feeType, required this.academicYear,
    required this.semester, required this.mode, required this.amount,
    required this.reference, required this.note, required this.paidAt,
    required this.status, required this.collectedBy,
  });
  factory FeeCollectionReceipt.fromJson(Map<String, dynamic> j) => FeeCollectionReceipt(
    id: _s(j['id']), receiptNo: _s(j['receiptNo']), studentName: _s(j['studentName']),
    studentId: _s(j['studentId']), admissionNo: j['admissionNo']?.toString(), feeType: _s(j['feeType']), academicYear: _s(j['academicYear']),
    semester: _i(j['semester']), mode: _s(j['mode']), amount: _d(j['amount']),
    reference: _s(j['reference']), note: _s(j['note']), paidAt: _s(j['paidAt']),
    status: _s(j['status']), collectedBy: _s(j['collectedBy']),
  );
}

class FeeTypeSummary {
  final String feeType;
  final double amount;
  final int count;
  const FeeTypeSummary({required this.feeType, required this.amount, required this.count});
  factory FeeTypeSummary.fromJson(Map<String, dynamic> j) => FeeTypeSummary(
    feeType: _s(j['feeType']), amount: _d(j['amount']), count: _i(j['count']),
  );
}

class PaymentModeSummary {
  final String mode;
  final double amount;
  final int count;
  const PaymentModeSummary({required this.mode, required this.amount, required this.count});
  factory PaymentModeSummary.fromJson(Map<String, dynamic> j) => PaymentModeSummary(
    mode: _s(j['mode']), amount: _d(j['amount']), count: _i(j['count']),
  );
}

class FeeCollectionReport {
  final String collegeId;
  final List<FeeCollectionReceipt> receipts;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final double totalCollected;
  final int receiptCount;
  final List<FeeTypeSummary> byFeeType;
  final List<PaymentModeSummary> byPaymentMode;
  const FeeCollectionReport({
    required this.collegeId, required this.receipts, required this.total,
    required this.page, required this.limit, required this.totalPages,
    required this.totalCollected, required this.receiptCount,
    required this.byFeeType, required this.byPaymentMode,
  });
  factory FeeCollectionReport.fromJson(Map<String, dynamic> j) => FeeCollectionReport(
    collegeId: _s(j['collegeId']),
    receipts: ((j['receipts'] as List?) ?? []).map((e) => FeeCollectionReceipt.fromJson((e as Map).cast<String, dynamic>())).toList(),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
    totalCollected: _d(j['summary']?['totalCollected']), receiptCount: _i(j['summary']?['receiptCount']),
    byFeeType: ((j['summary']?['byFeeType'] as List?) ?? []).map((e) => FeeTypeSummary.fromJson((e as Map).cast<String, dynamic>())).toList(),
    byPaymentMode: ((j['summary']?['byPaymentMode'] as List?) ?? []).map((e) => PaymentModeSummary.fromJson((e as Map).cast<String, dynamic>())).toList(),
  );
}

// 2. Pending Fees Report
class PendingFeeRow {
  final String studentFeeId;
  final String studentId;
  final String rollNumber;
  final String name;
  final String department;
  final String course;
  final int semester;
  final String academicYear;
  final String feeType;
  final double totalFee;
  final double paid;
  final double outstanding;
  final String dueDate;
  final int overdueDays;
  final bool isOverdue;
  final String status;
  const PendingFeeRow({
    required this.studentFeeId, required this.studentId, required this.rollNumber,
    required this.name, required this.department, required this.course,
    required this.semester, required this.academicYear, required this.feeType,
    required this.totalFee, required this.paid, required this.outstanding,
    required this.dueDate, required this.overdueDays, required this.isOverdue,
    required this.status,
  });
  factory PendingFeeRow.fromJson(Map<String, dynamic> j) => PendingFeeRow(
    studentFeeId: _s(j['studentFeeId']), studentId: _s(j['studentId']), rollNumber: _s(j['rollNumber']),
    name: _s(j['name']), department: _s(j['department']), course: _s(j['course']),
    semester: _i(j['semester']), academicYear: _s(j['academicYear']), feeType: _s(j['feeType']),
    totalFee: _d(j['totalFee']), paid: _d(j['paid']), outstanding: _d(j['outstanding']),
    dueDate: _s(j['dueDate']), overdueDays: _i(j['overdueDays']), isOverdue: j['isOverdue'] == true,
    status: _s(j['status']),
  );
}

class PendingFeesSummary {
  final int totalStudents;
  final double totalOutstanding;
  final int overdueCount;
  final double overdueAmount;
  const PendingFeesSummary({required this.totalStudents, required this.totalOutstanding, required this.overdueCount, required this.overdueAmount});
  factory PendingFeesSummary.fromJson(Map<String, dynamic> j) => PendingFeesSummary(
    totalStudents: _i(j['totalStudents']), totalOutstanding: _d(j['totalOutstanding']),
    overdueCount: _i(j['overdueCount']), overdueAmount: _d(j['overdueAmount']),
  );
}

class PendingFeesReport {
  final String collegeId;
  final List<PendingFeeRow> rows;
  final PendingFeesSummary summary;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  const PendingFeesReport({required this.collegeId, required this.rows, required this.summary, required this.total, required this.page, required this.limit, required this.totalPages});
  factory PendingFeesReport.fromJson(Map<String, dynamic> j) => PendingFeesReport(
    collegeId: _s(j['collegeId']),
    rows: ((j['rows'] as List?) ?? []).map((e) => PendingFeeRow.fromJson((e as Map).cast<String, dynamic>())).toList(),
    summary: PendingFeesSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
  );
}

// 3. Student-wise Fee Report
class StudentFeeBreakdown {
  final String studentFeeId;
  final String feeType;
  final double total;
  final double paid;
  final double balance;
  final String dueDate;
  final String status;
  const StudentFeeBreakdown({required this.studentFeeId, required this.feeType, required this.total, required this.paid, required this.balance, required this.dueDate, required this.status});
  factory StudentFeeBreakdown.fromJson(Map<String, dynamic> j) => StudentFeeBreakdown(
    studentFeeId: _s(j['studentFeeId']), feeType: _s(j['feeType']), total: _d(j['total']), paid: _d(j['paid']), balance: _d(j['balance']), dueDate: _s(j['dueDate']), status: _s(j['status']),
  );
}

class StudentWiseFeeRow {
  final String studentId;
  final String rollNumber;
  final String name;
  final String department;
  final String course;
  final String academicYear;
  final int semester;
  final List<StudentFeeBreakdown> fees;
  final double totalDemand;
  final double totalPaid;
  final double totalBalance;
  final String status;
  const StudentWiseFeeRow({
    required this.studentId, required this.rollNumber, required this.name,
    required this.department, required this.course, required this.academicYear,
    required this.semester, required this.fees, required this.totalDemand,
    required this.totalPaid, required this.totalBalance, required this.status,
  });
  factory StudentWiseFeeRow.fromJson(Map<String, dynamic> j) => StudentWiseFeeRow(
    studentId: _s(j['studentId']), rollNumber: _s(j['rollNumber']), name: _s(j['name']),
    department: _s(j['department']), course: _s(j['course']), academicYear: _s(j['academicYear']),
    semester: _i(j['semester']),
    fees: ((j['fees'] as List?) ?? []).map((e) => StudentFeeBreakdown.fromJson((e as Map).cast<String, dynamic>())).toList(),
    totalDemand: _d(j['totalDemand']), totalPaid: _d(j['totalPaid']), totalBalance: _d(j['totalBalance']),
    status: _s(j['status']),
  );
}

class StudentWiseFeeSummary {
  final int totalStudents;
  final double totalDemand;
  final double totalPaid;
  final double totalBalance;
  const StudentWiseFeeSummary({required this.totalStudents, required this.totalDemand, required this.totalPaid, required this.totalBalance});
  factory StudentWiseFeeSummary.fromJson(Map<String, dynamic> j) => StudentWiseFeeSummary(
    totalStudents: _i(j['totalStudents']), totalDemand: _d(j['totalDemand']), totalPaid: _d(j['totalPaid']), totalBalance: _d(j['totalBalance']),
  );
}

class StudentWiseFeeReport {
  final String collegeId;
  final List<StudentWiseFeeRow> rows;
  final StudentWiseFeeSummary summary;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  const StudentWiseFeeReport({required this.collegeId, required this.rows, required this.summary, required this.total, required this.page, required this.limit, required this.totalPages});
  factory StudentWiseFeeReport.fromJson(Map<String, dynamic> j) => StudentWiseFeeReport(
    collegeId: _s(j['collegeId']),
    rows: ((j['rows'] as List?) ?? []).map((e) => StudentWiseFeeRow.fromJson((e as Map).cast<String, dynamic>())).toList(),
    summary: StudentWiseFeeSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
  );
}

// 4. Individual Student Fee Statement
class StudentProfile {
  final String id;
  final String studentId;
  final String admissionNo;
  final String name;
  final String email;
  final String phone;
  final String department;
  final String course;
  final int semester;
  final String rollNumber;
  final String status;
  const StudentProfile({required this.id, required this.studentId, required this.admissionNo, required this.name, required this.email, required this.phone, required this.department, required this.course, required this.semester, required this.rollNumber, required this.status});
  factory StudentProfile.fromJson(Map<String, dynamic> j) => StudentProfile(
    id: _s(j['id']), studentId: _s(j['studentId']), admissionNo: _s(j['admissionNo']), name: _s(j['name']), email: _s(j['email']), phone: _s(j['phone']), department: _s(j['department']), course: _s(j['course']), semester: _i(j['semester']), rollNumber: _s(j['rollNumber']), status: _s(j['status']),
  );
}

class StudentFeeDetail {
  final String studentFeeId;
  final String? feeHeadName;
  final String? feeHeadCode;
  final String feeType;
  final String academicYear;
  final int semester;
  final double demand;
  final double paid;
  final double balance;
  final String dueDate;
  final String status;
  final List<FeeCollectionReceipt> payments;
  final List<Map<String, dynamic>> refunds;
  const StudentFeeDetail({
    required this.studentFeeId, this.feeHeadName, this.feeHeadCode, required this.feeType,
    required this.academicYear, required this.semester, required this.demand, required this.paid,
    required this.balance, required this.dueDate, required this.status,
    required this.payments, required this.refunds,
  });
  factory StudentFeeDetail.fromJson(Map<String, dynamic> j) => StudentFeeDetail(
    studentFeeId: _s(j['studentFeeId']), feeHeadName: j['feeHead']?['name']?.toString(), feeHeadCode: j['feeHead']?['code']?.toString(),
    feeType: _s(j['feeType']), academicYear: _s(j['academicYear']), semester: _i(j['semester']),
    demand: _d(j['demand']), paid: _d(j['paid']), balance: _d(j['balance']), dueDate: _s(j['dueDate']), status: _s(j['status']),
    payments: ((j['payments'] as List?) ?? []).map((e) => FeeCollectionReceipt.fromJson((e as Map).cast<String, dynamic>())).toList(),
    refunds: ((j['refunds'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList(),
  );
}

class StudentFeeStatementSummary {
  final double totalDemand;
  final double totalPaid;
  final double totalConcession;
  final double totalBalance;
  final String? nextDueDate;
  final String paymentStatus;
  const StudentFeeStatementSummary({required this.totalDemand, required this.totalPaid, required this.totalConcession, required this.totalBalance, required this.nextDueDate, required this.paymentStatus});
  factory StudentFeeStatementSummary.fromJson(Map<String, dynamic> j) => StudentFeeStatementSummary(
    totalDemand: _d(j['totalDemand']), totalPaid: _d(j['totalPaid']), totalConcession: _d(j['totalConcession']), totalBalance: _d(j['totalBalance']), nextDueDate: j['nextDueDate']?.toString(), paymentStatus: _s(j['paymentStatus']),
  );
}

class IndividualStudentFeeStatement {
  final String collegeId;
  final StudentProfile student;
  final List<StudentFeeDetail> breakdown;
  final StudentFeeStatementSummary summary;
  const IndividualStudentFeeStatement({required this.collegeId, required this.student, required this.breakdown, required this.summary});
  factory IndividualStudentFeeStatement.fromJson(Map<String, dynamic> j) => IndividualStudentFeeStatement(
    collegeId: _s(j['collegeId']),
    student: StudentProfile.fromJson((j['student'] as Map?)?.cast<String, dynamic>() ?? {}),
    breakdown: ((j['breakdown'] as List?) ?? []).map((e) => StudentFeeDetail.fromJson((e as Map).cast<String, dynamic>())).toList(),
    summary: StudentFeeStatementSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
  );
}

// Department / course / semester wise student fee statement list (report)
class StudentFeeStatementsResponse {
  final String collegeId;
  final List<IndividualStudentFeeStatement> students;
  final int totalStudents;
  final StudentFeeStatementSummary summary;
  const StudentFeeStatementsResponse({required this.collegeId, required this.students, required this.totalStudents, required this.summary});
  factory StudentFeeStatementsResponse.fromJson(Map<String, dynamic> j) => StudentFeeStatementsResponse(
    collegeId: _s(j['collegeId']),
    students: ((j['students'] as List?) ?? []).map((e) => IndividualStudentFeeStatement.fromJson((e as Map).cast<String, dynamic>())).toList(),
    totalStudents: _i(j['totalStudents']),
    summary: StudentFeeStatementSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
  );
}

// 5. Date-wise Transaction Report
class DateWiseTransactionRow {
  final String id;
  final String receiptNo;
  final String date;
  final String time;
  final String studentName;
  final String studentId;
  final String? admissionNo;
  final String feeType;
  final String mode;
  final double amount;
  final String status;
  final String reference;
  final String collectedBy;
  const DateWiseTransactionRow({required this.id, required this.receiptNo, required this.date, required this.time, required this.studentName, required this.studentId, this.admissionNo, required this.feeType, required this.mode, required this.amount, required this.status, required this.reference, required this.collectedBy});
  factory DateWiseTransactionRow.fromJson(Map<String, dynamic> j) => DateWiseTransactionRow(
    id: _s(j['id']), receiptNo: _s(j['receiptNo']), date: _s(j['date']), time: _s(j['time']),
    studentName: _s(j['studentName']), studentId: _s(j['studentId']), admissionNo: j['admissionNo']?.toString(), feeType: _s(j['feeType']),
    mode: _s(j['mode']), amount: _d(j['amount']), status: _s(j['status']),
    reference: _s(j['reference']), collectedBy: _s(j['collectedBy']),
  );
}

class DayWiseSummary {
  final String date;
  final double amount;
  final int count;
  const DayWiseSummary({required this.date, required this.amount, required this.count});
  factory DayWiseSummary.fromJson(Map<String, dynamic> j) => DayWiseSummary(date: _s(j['date']), amount: _d(j['amount']), count: _i(j['count']));
}

class DateWiseTransactionReport {
  final String collegeId;
  final List<DateWiseTransactionRow> rows;
  final int totalTransactions;
  final double totalAmount;
  final List<DayWiseSummary> dayWise;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  const DateWiseTransactionReport({required this.collegeId, required this.rows, required this.totalTransactions, required this.totalAmount, required this.dayWise, required this.total, required this.page, required this.limit, required this.totalPages});
  factory DateWiseTransactionReport.fromJson(Map<String, dynamic> j) => DateWiseTransactionReport(
    collegeId: _s(j['collegeId']),
    rows: ((j['rows'] as List?) ?? []).map((e) => DateWiseTransactionRow.fromJson((e as Map).cast<String, dynamic>())).toList(),
    totalTransactions: _i(j['summary']?['totalTransactions']), totalAmount: _d(j['summary']?['totalAmount']),
    dayWise: ((j['summary']?['dayWise'] as List?) ?? []).map((e) => DayWiseSummary.fromJson((e as Map).cast<String, dynamic>())).toList(),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
  );
}

// 6. Concession & Scholarship Report
class ScholarshipSummary {
  final String id;
  final String name;
  final String type;
  final double amount;
  const ScholarshipSummary({required this.id, required this.name, required this.type, required this.amount});
  factory ScholarshipSummary.fromJson(Map<String, dynamic> j) => ScholarshipSummary(id: _s(j['id']), name: _s(j['name']), type: _s(j['type']), amount: _d(j['amount']));
}

class ConcessionScholarshipRow {
  final String studentFeeId;
  final String studentId;
  final String? admissionNo;
  final String name;
  final String department;
  final String course;
  final String academicYear;
  final int semester;
  final String feeType;
  final double totalFee;
  final String concessionType;
  final double concessionAmount;
  final String sanctionedBy;
  final String? sanctionDate;
  final double netPayable;
  final double paid;
  final double balance;
  final String status;
  const ConcessionScholarshipRow({required this.studentFeeId, required this.studentId, this.admissionNo, required this.name, required this.department, required this.course, required this.academicYear, required this.semester, required this.feeType, required this.totalFee, required this.concessionType, required this.concessionAmount, required this.sanctionedBy, this.sanctionDate, required this.netPayable, required this.paid, required this.balance, required this.status});
  factory ConcessionScholarshipRow.fromJson(Map<String, dynamic> j) => ConcessionScholarshipRow(
    studentFeeId: _s(j['studentFeeId']), studentId: _s(j['studentId']), admissionNo: j['admissionNo']?.toString(), name: _s(j['name']),
    department: _s(j['department']), course: _s(j['course']), academicYear: _s(j['academicYear']),
    semester: _i(j['semester']), feeType: _s(j['feeType']), totalFee: _d(j['totalFee']),
    concessionType: _s(j['concessionType']), concessionAmount: _d(j['concessionAmount']),
    sanctionedBy: _s(j['sanctionedBy']), sanctionDate: j['sanctionDate']?.toString(),
    netPayable: _d(j['netPayable']), paid: _d(j['paid']), balance: _d(j['balance']), status: _s(j['status']),
  );
}

class ConcessionScholarshipReport {
  final String collegeId;
  final List<ConcessionScholarshipRow> rows;
  final List<ScholarshipSummary> scholarships;
  final double totalConcession;
  final double totalNetPayable;
  final int totalStudents;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  const ConcessionScholarshipReport({required this.collegeId, required this.rows, required this.scholarships, required this.totalConcession, required this.totalNetPayable, required this.totalStudents, required this.total, required this.page, required this.limit, required this.totalPages});
  factory ConcessionScholarshipReport.fromJson(Map<String, dynamic> j) => ConcessionScholarshipReport(
    collegeId: _s(j['collegeId']),
    rows: ((j['rows'] as List?) ?? []).map((e) => ConcessionScholarshipRow.fromJson((e as Map).cast<String, dynamic>())).toList(),
    scholarships: ((j['scholarships'] as List?) ?? []).map((e) => ScholarshipSummary.fromJson((e as Map).cast<String, dynamic>())).toList(),
    totalConcession: _d(j['summary']?['totalConcession']), totalNetPayable: _d(j['summary']?['totalNetPayable']), totalStudents: _i(j['summary']?['totalStudents']),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
  );
}

// 7. Refund Report
class RefundRow {
  final String id;
  final String receiptNo;
  final String studentName;
  final String studentId;
  final String? admissionNo;
  final String feeType;
  final String reason;
  final double grossRefund;
  final double deduction;
  final double netRefunded;
  final String status;
  final String? approvedBy;
  final String? approvedAt;
  final String? processedBy;
  final String? processedAt;
  final String createdAt;
  const RefundRow({required this.id, required this.receiptNo, required this.studentName, required this.studentId, this.admissionNo, required this.feeType, required this.reason, required this.grossRefund, required this.deduction, required this.netRefunded, required this.status, this.approvedBy, this.approvedAt, this.processedBy, this.processedAt, required this.createdAt});
  factory RefundRow.fromJson(Map<String, dynamic> j) => RefundRow(
    id: _s(j['id']), receiptNo: _s(j['receiptNo']), studentName: _s(j['studentName']), studentId: _s(j['studentId']), admissionNo: j['admissionNo']?.toString(),
    feeType: _s(j['feeType']), reason: _s(j['reason']), grossRefund: _d(j['grossRefund']),
    deduction: _d(j['deduction']), netRefunded: _d(j['netRefunded']), status: _s(j['status']),
    approvedBy: j['approvedBy']?.toString(), approvedAt: j['approvedAt']?.toString(),
    processedBy: j['processedBy']?.toString(), processedAt: j['processedAt']?.toString(),
    createdAt: _s(j['createdAt']),
  );
}

class RefundSummary {
  final int totalRefunds;
  final double grossRefund;
  final double totalDeduction;
  final double netRefunded;
  const RefundSummary({required this.totalRefunds, required this.grossRefund, required this.totalDeduction, required this.netRefunded});
  factory RefundSummary.fromJson(Map<String, dynamic> j) => RefundSummary(
    totalRefunds: _i(j['totalRefunds']), grossRefund: _d(j['grossRefund']), totalDeduction: _d(j['totalDeduction']), netRefunded: _d(j['netRefunded']),
  );
}

class RefundReport {
  final String collegeId;
  final List<RefundRow> rows;
  final RefundSummary summary;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  const RefundReport({required this.collegeId, required this.rows, required this.summary, required this.total, required this.page, required this.limit, required this.totalPages});
  factory RefundReport.fromJson(Map<String, dynamic> j) => RefundReport(
    collegeId: _s(j['collegeId']),
    rows: ((j['rows'] as List?) ?? []).map((e) => RefundRow.fromJson((e as Map).cast<String, dynamic>())).toList(),
    summary: RefundSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
  );
}

// 8. Advance Payment Report
class AdvancePaymentRow {
  final String studentFeeId;
  final String studentId;
  final String? admissionNo;
  final String name;
  final String department;
  final String course;
  final String academicYear;
  final int semester;
  final String feeType;
  final double feeDue;
  final double amountPaid;
  final double advanceExcess;
  final double carriedForward;
  final double refunded;
  final double refundPending;
  final double balance;
  final String status;
  const AdvancePaymentRow({required this.studentFeeId, required this.studentId, this.admissionNo, required this.name, required this.department, required this.course, required this.academicYear, required this.semester, required this.feeType, required this.feeDue, required this.amountPaid, required this.advanceExcess, required this.carriedForward, required this.refunded, required this.refundPending, required this.balance, required this.status});
  factory AdvancePaymentRow.fromJson(Map<String, dynamic> j) => AdvancePaymentRow(
    studentFeeId: _s(j['studentFeeId']), studentId: _s(j['studentId']), admissionNo: j['admissionNo']?.toString(), name: _s(j['name']),
    department: _s(j['department']), course: _s(j['course']), academicYear: _s(j['academicYear']),
    semester: _i(j['semester']), feeType: _s(j['feeType']), feeDue: _d(j['feeDue']), amountPaid: _d(j['amountPaid']),
    advanceExcess: _d(j['advanceExcess']), carriedForward: _d(j['carriedForward']), refunded: _d(j['refunded']),
    refundPending: _d(j['refundPending']), balance: _d(j['balance']), status: _s(j['status']),
  );
}

class AdvancePaymentSummary {
  final int totalStudents;
  final double totalDue;
  final double totalPaid;
  final double totalAdvance;
  final double totalCarriedForward;
  final double totalRefunded;
  final double totalRefundPending;
  const AdvancePaymentSummary({required this.totalStudents, required this.totalDue, required this.totalPaid, required this.totalAdvance, required this.totalCarriedForward, required this.totalRefunded, required this.totalRefundPending});
  factory AdvancePaymentSummary.fromJson(Map<String, dynamic> j) => AdvancePaymentSummary(
    totalStudents: _i(j['totalStudents']), totalDue: _d(j['totalDue']), totalPaid: _d(j['totalPaid']),
    totalAdvance: _d(j['totalAdvance']), totalCarriedForward: _d(j['totalCarriedForward']),
    totalRefunded: _d(j['totalRefunded']), totalRefundPending: _d(j['totalRefundPending']),
  );
}

class AdvancePaymentReport {
  final String collegeId;
  final List<AdvancePaymentRow> rows;
  final AdvancePaymentSummary summary;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  const AdvancePaymentReport({required this.collegeId, required this.rows, required this.summary, required this.total, required this.page, required this.limit, required this.totalPages});
  factory AdvancePaymentReport.fromJson(Map<String, dynamic> j) => AdvancePaymentReport(
    collegeId: _s(j['collegeId']),
    rows: ((j['rows'] as List?) ?? []).map((e) => AdvancePaymentRow.fromJson((e as Map).cast<String, dynamic>())).toList(),
    summary: AdvancePaymentSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? {}),
    total: _i(j['total']), page: _i(j['page']), limit: _i(j['limit']), totalPages: _i(j['totalPages']),
  );
}

// ── Settings ───────────────────────────────────────────────
class FeeSettings {
  final String currency;
  final String receiptPrefix;
  final String defaultPaymentMode;
  final int lateFeeAmount;
  final int graceDays;
  final bool requireReceiptNo;
  final bool smsOnDue;
  final bool emailOnDue;
  final bool whatsappOnPayment;
  final bool allowPartial;
  final bool lockAfterDue;
  final bool refundApproval;
  const FeeSettings({
    required this.currency,
    required this.receiptPrefix,
    required this.defaultPaymentMode,
    required this.lateFeeAmount,
    required this.graceDays,
    required this.requireReceiptNo,
    required this.smsOnDue,
    required this.emailOnDue,
    required this.whatsappOnPayment,
    required this.allowPartial,
    required this.lockAfterDue,
    required this.refundApproval,
  });

  factory FeeSettings.fromJson(Map<String, dynamic> j) => FeeSettings(
        currency: _s(j['currency']),
        receiptPrefix: _s(j['receiptPrefix']),
        defaultPaymentMode: _s(j['defaultPaymentMode']),
        lateFeeAmount: _i(j['lateFeeAmount']),
        graceDays: _i(j['graceDays']),
        requireReceiptNo: j['requireReceiptNo'] == true,
        smsOnDue: j['smsOnDue'] == true,
        emailOnDue: j['emailOnDue'] == true,
        whatsappOnPayment: j['whatsappOnPayment'] == true,
        allowPartial: j['allowPartial'] == true,
        lockAfterDue: j['lockAfterDue'] == true,
        refundApproval: j['refundApproval'] == true,
      );

  Map<String, dynamic> toJson() => {
        'currency': currency,
        'receiptPrefix': receiptPrefix,
        'defaultPaymentMode': defaultPaymentMode,
        'lateFeeAmount': lateFeeAmount,
        'graceDays': graceDays,
        'requireReceiptNo': requireReceiptNo,
        'smsOnDue': smsOnDue,
        'emailOnDue': emailOnDue,
        'whatsappOnPayment': whatsappOnPayment,
        'allowPartial': allowPartial,
        'lockAfterDue': lockAfterDue,
        'refundApproval': refundApproval,
      };

  factory FeeSettings.fromDb(Map<String, dynamic> db) => FeeSettings(
        currency: _s(db['currency']),
        receiptPrefix: _s(db['receiptPrefix']),
        defaultPaymentMode: _s(db['defaultPaymentMode']),
        lateFeeAmount: _i(db['lateFeeAmount']),
        graceDays: _i(db['graceDays']),
        requireReceiptNo: db['requireReceiptNo'] == true,
        smsOnDue: db['smsOnDue'] == true,
        emailOnDue: db['emailOnDue'] == true,
        whatsappOnPayment: db['whatsappOnPayment'] == true,
        allowPartial: db['allowPartial'] == true,
        lockAfterDue: db['lockAfterDue'] == true,
        refundApproval: db['refundApproval'] == true,
      );

  static FeeSettings defaults() => const FeeSettings(
        currency: 'INR',
        receiptPrefix: 'RCP',
        defaultPaymentMode: 'UPI',
        lateFeeAmount: 500,
        graceDays: 15,
        requireReceiptNo: true,
        smsOnDue: true,
        emailOnDue: false,
        whatsappOnPayment: true,
        allowPartial: true,
        lockAfterDue: false,
        refundApproval: true,
      );
}

// ── Filter options (distinct values from backend) ───────────
class FeesFilters {
  final List<String> academicYears;
  final List<String> departments;
  final List<String> courses;
  final List<SemesterOption> semesters;
  const FeesFilters({
    required this.academicYears,
    required this.departments,
    required this.courses,
    required this.semesters,
  });

  factory FeesFilters.fromJson(Map<String, dynamic> j) => FeesFilters(
        academicYears: ((j['academicYears'] as List?) ?? [])
            .map((e) => e.toString())
            .toList(),
        departments: ((j['departments'] as List?) ?? [])
            .map((e) => e.toString())
            .toList(),
        courses: ((j['courses'] as List?) ?? [])
            .map((e) => e.toString())
            .toList(),
        semesters: ((j['semesters'] as List?) ?? [])
            .map((e) => SemesterOption.fromJson(
                (e as Map).cast<String, dynamic>()))
            .toList(),
      );

  static final FeesFilters empty = FeesFilters(
    academicYears: [],
    departments: [],
    courses: [],
    semesters: [],
  );
}

class SemesterOption {
  final int value;
  final String label;
  const SemesterOption({required this.value, required this.label});
  factory SemesterOption.fromJson(Map<String, dynamic> j) => SemesterOption(
        value: _i(j['value']),
        label: _s(j['label']),
      );
}

// ── Request payload helpers ────────────────────────────────
class CollectPaymentRequest {
  final String mode;
  final String? reference;
  final String? note;
  final List<CollectPaymentItem> payments;
  const CollectPaymentRequest({
    required this.mode,
    this.reference,
    this.note,
    required this.payments,
  });
  Map<String, dynamic> toJson() => {
        'mode': mode,
        if (reference != null) 'reference': reference,
        if (note != null) 'note': note,
        'payments': payments.map((p) => p.toJson()).toList(),
      };
}

class CollectPaymentItem {
  final String studentFeeId;
  final double amount;
  const CollectPaymentItem({required this.studentFeeId, required this.amount});
  Map<String, dynamic> toJson() =>
      {'studentFeeId': studentFeeId, 'amount': amount.round()};
}

class AssignFeesRequest {
  final String feeType;
  final String academicYear;
  final int semester;
  final String dueDate;
  final List<AssignFeeItem> students;
  const AssignFeesRequest({
    required this.feeType,
    required this.academicYear,
    required this.semester,
    required this.dueDate,
    required this.students,
  });
  Map<String, dynamic> toJson() => {
        'feeType': feeType,
        'academicYear': normalizeAcademicYear(academicYear),
        'semester': semester,
        'dueDate': dueDate,
        'students': students.map((s) => s.toJson()).toList(),
      };
}

class AssignFeeItem {
  final String studentId;
  final double amount;
  final double? discount;
  const AssignFeeItem({
    required this.studentId,
    required this.amount,
    this.discount,
  });
  Map<String, dynamic> toJson() => {
        'studentId': studentId,
        'amount': amount.round(),
        if (discount != null) 'discount': discount!.round(),
      };
}
