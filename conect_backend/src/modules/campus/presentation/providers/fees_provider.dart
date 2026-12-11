import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

class FeeItem {
  final String id;
  final String title;
  final int amount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidAt;
  final int daysUntilDue;

  FeeItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    required this.dueDate,
    this.paidAt,
    required this.daysUntilDue,
  });

  factory FeeItem.fromJson(Map<String, dynamic> json) => FeeItem(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? 'PENDING',
        dueDate: DateTime.parse(json['dueDate'].toString()),
        paidAt: json['paidAt'] != null
            ? DateTime.tryParse(json['paidAt'].toString())
            : null,
        daysUntilDue: (json['daysUntilDue'] as num?)?.toInt() ?? 0,
      );
}

class FeesSummary {
  final int totalPending;
  final int totalOverdue;
  final int totalPaid;
  final int pendingCount;
  final int overdueCount;
  final int paidCount;
  final int totalCount;

  FeesSummary({
    required this.totalPending,
    required this.totalOverdue,
    required this.totalPaid,
    required this.pendingCount,
    required this.overdueCount,
    required this.paidCount,
    required this.totalCount,
  });

  factory FeesSummary.fromJson(Map<String, dynamic> json) => FeesSummary(
        totalPending: (json['totalPending'] as num?)?.toInt() ?? 0,
        totalOverdue: (json['totalOverdue'] as num?)?.toInt() ?? 0,
        totalPaid: (json['totalPaid'] as num?)?.toInt() ?? 0,
        pendingCount: (json['pendingCount'] as num?)?.toInt() ?? 0,
        overdueCount: (json['overdueCount'] as num?)?.toInt() ?? 0,
        paidCount: (json['paidCount'] as num?)?.toInt() ?? 0,
        totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      );

  int get totalDue => totalPending + totalOverdue;
}

class FeesData {
  final List<FeeItem> fees;
  final FeesSummary summary;

  FeesData({required this.fees, required this.summary});

  factory FeesData.fromJson(Map<String, dynamic> json) => FeesData(
        fees: ((json['fees'] as List?) ?? [])
            .map((e) => FeeItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        summary: FeesSummary.fromJson(
            json['summary'] as Map<String, dynamic>),
      );
}

class FeesNotifier extends StateNotifier<AsyncValue<FeesData>> {
  FeesNotifier() : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    if (state is! AsyncData) state = const AsyncValue.loading();
    try {
      final res = await DioClient.instance.client.get('/campus/fees');
      state = AsyncValue.data(
        FeesData.fromJson(res.data as Map<String, dynamic>),
      );
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> payFee(String feeId) async {
    try {
      await DioClient.instance.client.post('/campus/fees/$feeId/pay');
      await load();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> refresh() => load();
}

final feesProvider =
    StateNotifierProvider<FeesNotifier, AsyncValue<FeesData>>(
  (ref) => FeesNotifier(),
);