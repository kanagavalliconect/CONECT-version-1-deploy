
class AdmissionPaymentModel {
  final String id;
  final String applicationId;
  final String? transactionId;
  final String? receiptNumber;
  final double amount;
  final String status;
  final String? paymentMethod;
  final String? gateway;
  final String? remarks;
  final DateTime? paidAt;
  final DateTime? createdAt;

  const AdmissionPaymentModel({
    required this.id,
    required this.applicationId,
    this.transactionId,
    this.receiptNumber,
    required this.amount,
    required this.status,
    this.paymentMethod,
    this.gateway,
    this.remarks,
    this.paidAt,
    this.createdAt,
  });

  factory AdmissionPaymentModel.fromJson(Map<String, dynamic> json) {
    return AdmissionPaymentModel(
      id: json['id']?.toString() ?? '',
      applicationId: json['applicationId']?.toString() ?? '',
      transactionId: json['transactionId']?.toString(),
      receiptNumber: json['receiptNumber']?.toString(),
      amount: double.tryParse('${json['amount'] ?? 0}') ?? 0,
      status: json['status']?.toString() ?? 'PENDING',
      paymentMethod: json['paymentMethod']?.toString(),
      gateway: json['gateway']?.toString(),
      remarks: json['remarks']?.toString(),
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  bool get isSuccessful => status == 'SUCCESS';
  bool get isPending =>
      status == 'PENDING' || status == 'INITIATED';
  bool get isFailed => status == 'FAILED';
  bool get isRefunded => status == 'REFUNDED';
}

class AdmissionPaymentSummary {
  final double applicationFee;
  final double totalPaid;
  final double balance;
  final String paymentStatus;
  final List<AdmissionPaymentModel> payments;

  const AdmissionPaymentSummary({
    required this.applicationFee,
    required this.totalPaid,
    required this.balance,
    required this.paymentStatus,
    required this.payments,
  });

  factory AdmissionPaymentSummary.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawPayments = json['payments'];

    return AdmissionPaymentSummary(
      applicationFee:
          double.tryParse('${json['applicationFee'] ?? 0}') ?? 0,
      totalPaid: double.tryParse('${json['totalPaid'] ?? 0}') ?? 0,
      balance: double.tryParse('${json['balance'] ?? 0}') ?? 0,
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      payments: rawPayments is List
          ? rawPayments
              .map((item) => AdmissionPaymentModel.fromJson(
                    Map<String, dynamic>.from(item as Map),
                  ))
              .toList()
          : [],
    );
  }
}
