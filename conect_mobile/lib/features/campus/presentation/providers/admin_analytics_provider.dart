import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final schoolFeeCollectionProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return [];
  final res = await DioClient.instance.client
      .get('/schools/${user.schoolId}/analytics/fee-collection');
  return (res.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
});

final schoolAttendanceTrendProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return [];
  final res = await DioClient.instance.client
      .get('/schools/${user.schoolId}/analytics/attendance-trend');
  return (res.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
});

final schoolFeeStatusProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return [];
  final res = await DioClient.instance.client
      .get('/schools/${user.schoolId}/analytics/fee-status');
  return (res.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
});
