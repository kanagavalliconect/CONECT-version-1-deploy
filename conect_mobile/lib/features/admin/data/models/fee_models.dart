class FeeDashboardModel {
  final int totalDemand;
  final int todayCollection;
  final int monthlyCollection;
  final int onlineCollection;
  final int cashCollection;
  final int bankTransferCollection;
  final int chequeCollection;
  final int pendingVerificationCount;
  final int pendingAmount;
  final int pendingCount;
  final int overdueAmount;
  final int overdueCount;
  final int collectedAmount;
  final int collectedCount;
  final int totalOutstanding;
  final List<FeeRecentRow> recent;

  FeeDashboardModel({
    this.totalDemand = 0,
    this.todayCollection = 0,
    this.monthlyCollection = 0,
    this.onlineCollection = 0,
    this.cashCollection = 0,
    this.bankTransferCollection = 0,
    this.chequeCollection = 0,
    this.pendingVerificationCount = 0,
    required this.pendingAmount,
    required this.pendingCount,
    required this.overdueAmount,
    required this.overdueCount,
    required this.collectedAmount,
    required this.collectedCount,
    required this.totalOutstanding,
    required this.recent,
  });

  factory FeeDashboardModel.fromJson(Map<String, dynamic> j) {
    final p = j['pending'] as Map<String, dynamic>? ?? {};
    final o = j['overdue'] as Map<String, dynamic>? ?? {};
    final c = j['collected'] as Map<String, dynamic>? ?? {};
    return FeeDashboardModel(
      totalDemand: (j['totalDemand'] as num?)?.toInt() ?? 0,
      todayCollection: (j['todayCollection'] as num?)?.toInt() ?? 0,
      monthlyCollection: (j['monthlyCollection'] as num?)?.toInt() ?? 0,
      onlineCollection: (j['onlineCollection'] as num?)?.toInt() ?? 0,
      cashCollection: (j['cashCollection'] as num?)?.toInt() ?? 0,
      bankTransferCollection:
          (j['bankTransferCollection'] as num?)?.toInt() ?? 0,
      chequeCollection: (j['chequeCollection'] as num?)?.toInt() ?? 0,
      pendingVerificationCount:
          (j['pendingVerificationCount'] as num?)?.toInt() ?? 0,
      pendingAmount: (p['amount'] as num?)?.toInt() ?? 0,
      pendingCount: (p['count'] as num?)?.toInt() ?? 0,
      overdueAmount: (o['amount'] as num?)?.toInt() ?? 0,
      overdueCount: (o['count'] as num?)?.toInt() ?? 0,
      collectedAmount: (c['amount'] as num?)?.toInt() ?? 0,
      collectedCount: (c['count'] as num?)?.toInt() ?? 0,
      totalOutstanding: (j['totalOutstanding'] as num?)?.toInt() ?? 0,
      recent: ((j['recent'] as List?) ?? [])
          .map((e) => FeeRecentRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FeePaymentDetailModel {
  final String id;
  final int amount;
  final String status;
  final String? paymentMode;
  final String? receiptNumber;
  final String? remarks;
  final DateTime? paidAt;
  final DateTime? createdAt;

  const FeePaymentDetailModel({
    required this.id,
    required this.amount,
    required this.status,
    this.paymentMode,
    this.receiptNumber,
    this.remarks,
    this.paidAt,
    this.createdAt,
  });

  factory FeePaymentDetailModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return FeePaymentDetailModel(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? '',
      paymentMode: json['paymentMode']?.toString(),
      receiptNumber: json['receiptNumber']?.toString(),
      remarks: json['remarks']?.toString(),
      paidAt: DateTime.tryParse(
        json['paidAt']?.toString() ?? '',
      ),
      createdAt: DateTime.tryParse(
        json['createdAt']?.toString() ?? '',
      ),
    );
  }
}

class FeeRecentRow {
  final String id;
  final String title;
  final int amount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidAt;
  final String studentName;

  FeeRecentRow({
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    required this.dueDate,
    this.paidAt,
    required this.studentName,
  });

  factory FeeRecentRow.fromJson(Map<String, dynamic> j) => FeeRecentRow(
        id: j['id'].toString(),
        title: j['title'].toString(),
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        status: j['status']?.toString() ?? 'PENDING',
        dueDate: DateTime.parse(j['dueDate'].toString()),
        paidAt: j['paidAt'] != null
            ? DateTime.tryParse(j['paidAt'].toString())
            : null,
        studentName: j['studentName']?.toString() ?? '',
      );
}

class FeeModel {
  final String id;
  final String title;
  final int amount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidAt;
  final String studentUserId;
  final String studentName;
  final String studentEmail;
  final DateTime createdAt;

  FeeModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    required this.dueDate,
    this.paidAt,
    required this.studentUserId,
    required this.studentName,
    required this.studentEmail,
    required this.createdAt,
  });

  factory FeeModel.fromJson(Map<String, dynamic> j) => FeeModel(
        id: j['id'].toString(),
        title: j['title'].toString(),
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        status: j['status']?.toString() ?? 'PENDING',
        dueDate: DateTime.parse(j['dueDate'].toString()),
        paidAt: j['paidAt'] != null
            ? DateTime.tryParse(j['paidAt'].toString())
            : null,
        studentUserId: j['studentUserId']?.toString() ?? '',
        studentName: j['studentName']?.toString() ?? '',
        studentEmail: j['studentEmail']?.toString() ?? '',
        createdAt: j['createdAt'] != null
            ? DateTime.parse(j['createdAt'].toString())
            : DateTime.now(),
      );
}

class FeeListPageResult {
  final int total;
  final int page;
  final int limit;
  final List<FeeModel> items;

  FeeListPageResult({
    required this.total,
    required this.page,
    required this.limit,
    required this.items,
  });

  factory FeeListPageResult.fromJson(Map<String, dynamic> j) {
    final raw = (j['items'] as List?) ?? [];
    return FeeListPageResult(
      total: (j['total'] as num?)?.toInt() ?? 0,
      page: (j['page'] as num?)?.toInt() ?? 1,
      limit: (j['limit'] as num?)?.toInt() ?? 20,
      items:
          raw.map((e) => FeeModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

class FeeDetailModel {
  final String id;
  final String title;
  final int amount;
  final int paidAmount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidAt;
  final DateTime createdAt;
  final FeeStudent student;
  final FeeSchool school;
  final List<FeePaymentDetailModel> payments;

  FeeDetailModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.paidAmount,
    required this.status,
    required this.dueDate,
    this.paidAt,
    required this.createdAt,
    required this.student,
    required this.school,
    this.payments = const [],
  });

  factory FeeDetailModel.fromJson(Map<String, dynamic> j) {
    return FeeDetailModel(
      id: j['id'].toString(),
      title: j['title'].toString(),
      amount: (j['amount'] as num?)?.toInt() ?? 0,
      paidAmount: (j['paidAmount'] as num?)?.toInt() ?? 0,
      status: j['status']?.toString() ?? 'PENDING',
      dueDate: DateTime.parse(j['dueDate'].toString()),
      paidAt: j['paidAt'] != null
          ? DateTime.tryParse(j['paidAt'].toString())
          : null,
      createdAt: DateTime.parse(j['createdAt'].toString()),
      student: FeeStudent.fromJson(
        j['student'] as Map<String, dynamic>,
      ),
      school: FeeSchool.fromJson(
        j['school'] as Map<String, dynamic>,
      ),
      payments: (j['payments'] as List<dynamic>? ?? [])
          .map(
            (item) => FeePaymentDetailModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}

class PendingFeePaymentModel {
  final String id;
  final String feeId;
  final String studentName;
  final String admissionNo;
  final String classLabel;
  final String feeTitle;
  final int amount;
  final String paymentMode;
  final String? transactionReference;
  final String? bankName;
  final String? instrumentNumber;
  final DateTime? instrumentDate;
  final String? remarks;
  final DateTime createdAt;

  const PendingFeePaymentModel({
    required this.id,
    required this.feeId,
    required this.studentName,
    required this.admissionNo,
    required this.classLabel,
    required this.feeTitle,
    required this.amount,
    required this.paymentMode,
    required this.createdAt,
    this.transactionReference,
    this.bankName,
    this.instrumentNumber,
    this.instrumentDate,
    this.remarks,
  });

  factory PendingFeePaymentModel.fromJson(Map<String, dynamic> json) =>
      PendingFeePaymentModel(
        id: json['id']?.toString() ?? '',
        feeId: json['feeId']?.toString() ?? '',
        studentName: json['studentName']?.toString() ?? 'Student',
        admissionNo: json['admissionNo']?.toString() ?? '',
        classLabel: json['classLabel']?.toString() ?? '',
        feeTitle: json['feeTitle']?.toString() ?? 'Fee',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        paymentMode: json['paymentMode']?.toString() ?? 'OTHER',
        transactionReference: json['transactionReference']?.toString(),
        bankName: json['bankName']?.toString(),
        instrumentNumber: json['instrumentNumber']?.toString(),
        instrumentDate:
            DateTime.tryParse(json['instrumentDate']?.toString() ?? ''),
        remarks: json['remarks']?.toString(),
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

class FeeStudent {
  final String userId;
  final String name;
  final String email;
  final String admissionNo;
  final String rollNo;
  final String classLabel;

  FeeStudent({
    required this.userId,
    required this.name,
    required this.email,
    required this.admissionNo,
    required this.rollNo,
    required this.classLabel,
  });

  factory FeeStudent.fromJson(Map<String, dynamic> j) => FeeStudent(
        userId: j['userId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        admissionNo: j['admissionNo']?.toString() ?? '',
        rollNo: j['rollNo']?.toString() ?? '',
        classLabel: j['classLabel']?.toString() ?? '',
      );
}

class FeeSchool {
  final String name;
  final String address;
  final String phone;
  final String email;
  final String? logoUrl;

  FeeSchool({
    required this.name,
    required this.address,
    required this.phone,
    required this.email,
    this.logoUrl,
  });

  factory FeeSchool.fromJson(Map<String, dynamic> j) => FeeSchool(
        name: j['name']?.toString() ?? '',
        address: j['address']?.toString() ?? '',
        phone: j['phone']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        logoUrl: j['logoUrl']?.toString(),
      );
}

class FeeAnalyticsModel {
  final FeeStatusSlice pending;
  final FeeStatusSlice overdue;
  final FeeStatusSlice paid;
  final List<FeeMonthRow> monthlyTrend;

  FeeAnalyticsModel({
    required this.pending,
    required this.overdue,
    required this.paid,
    required this.monthlyTrend,
  });

  factory FeeAnalyticsModel.fromJson(Map<String, dynamic> j) {
    final b = j['statusBreakdown'] as Map<String, dynamic>? ?? {};
    return FeeAnalyticsModel(
      pending:
          FeeStatusSlice.fromJson(b['pending'] as Map<String, dynamic>? ?? {}),
      overdue:
          FeeStatusSlice.fromJson(b['overdue'] as Map<String, dynamic>? ?? {}),
      paid: FeeStatusSlice.fromJson(b['paid'] as Map<String, dynamic>? ?? {}),
      monthlyTrend: ((j['monthlyTrend'] as List?) ?? [])
          .map((e) => FeeMonthRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FeeStatusSlice {
  final int amount;
  final int count;
  FeeStatusSlice({required this.amount, required this.count});
  factory FeeStatusSlice.fromJson(Map<String, dynamic> j) => FeeStatusSlice(
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class FeeMonthRow {
  final String month; // "2026-11"
  final int collected;
  final int count;
  FeeMonthRow(
      {required this.month, required this.collected, required this.count});
  factory FeeMonthRow.fromJson(Map<String, dynamic> j) => FeeMonthRow(
        month: j['month'].toString(),
        collected: (j['collected'] as num?)?.toInt() ?? 0,
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}
