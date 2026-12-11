import '../../../../../core/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/fee_models.dart';
import '../../data/repositories/admin_fees_repository.dart';

final adminFeesRepositoryProvider = Provider<AdminFeesRepository>((ref) {
  return AdminFeesRepository();
});

final assignableStudentsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref.watch(adminFeesRepositoryProvider).assignableStudents();
});

final feeAssignmentHistoryProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref.watch(adminFeesRepositoryProvider).assignmentHistory();
});

final assignFeesProvider = Provider<
    Future<Map<String, dynamic>> Function({
      required String title,
      required String category,
      required int amount,
      required DateTime dueDate,
      required String assignTo,
      String? classRoomId,
      List<String>? studentUserIds,
      List<Map<String, dynamic>>? installments,
    })>((ref) {
  return ({
    required String title,
    required String category,
    required int amount,
    required DateTime dueDate,
    required String assignTo,
    String? classRoomId,
    List<String>? studentUserIds,
    List<Map<String, dynamic>>? installments,
  }) {
    return ref.read(adminFeesRepositoryProvider).assignFees(
          title: title,
          category: category,
          amount: amount,
          dueDate: dueDate,
          assignTo: assignTo,
          classRoomId: classRoomId,
          studentUserIds: studentUserIds,
          installments: installments,
        );
  };
});

final classFeeDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String classRoomId, String? status})>(
        (ref, args) async {
  final res = await DioClient.instance.client.get(
    '/admin/fees/by-class/${args.classRoomId}',
    queryParameters: {
      if (args.status != null) 'status': args.status,
    },
  );
  return res.data as Map<String, dynamic>;
});

final feesDashboardProvider =
    FutureProvider.autoDispose<FeeDashboardModel>((ref) async {
  return ref.watch(adminFeesRepositoryProvider).dashboard();
});

final feesAnalyticsProvider =
    FutureProvider.autoDispose<FeeAnalyticsModel>((ref) async {
  return ref.watch(adminFeesRepositoryProvider).analytics();
});

class FeesFilter {
  final String? status;
  final String? search;
  final int page;

  const FeesFilter({this.status, this.search, this.page = 1});

  FeesFilter copyWith({
    String? status,
    String? search,
    int? page,
    bool clearStatus = false,
    bool clearSearch = false,
  }) {
    return FeesFilter(
      status: clearStatus ? null : (status ?? this.status),
      search: clearSearch ? null : (search ?? this.search),
      page: page ?? this.page,
    );
  }
}

final feesFilterProvider =
    StateProvider<FeesFilter>((ref) => const FeesFilter());

final feesListProvider =
    FutureProvider.autoDispose<FeeListPageResult>((ref) async {
  final f = ref.watch(feesFilterProvider);
  return ref.watch(adminFeesRepositoryProvider).list(
        status: f.status,
        search: f.search,
        page: f.page,
      );
});

final pendingFeePaymentsProvider =
    FutureProvider.autoDispose<List<PendingFeePaymentModel>>((ref) async {
  return ref.watch(adminFeesRepositoryProvider).pendingPayments();
});

final feeTransactionsReportProvider = FutureProvider.autoDispose.family<
    Map<String, dynamic>, ({DateTime from, DateTime to})>((ref, dates) async {
  return ref.watch(adminFeesRepositoryProvider).transactionReport(
        from: dates.from,
        to: dates.to,
      );
});

final feeDetailProvider =
    FutureProvider.autoDispose.family<FeeDetailModel, String>((ref, id) async {
  return ref.watch(adminFeesRepositoryProvider).detail(id);
});
