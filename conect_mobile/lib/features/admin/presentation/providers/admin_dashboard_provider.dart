import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/models/admin_dashboard_model.dart';

final adminDashboardProvider =
    FutureProvider.autoDispose<AdminDashboardModel>((ref) async {
  final res = await DioClient.instance.client.get('/admin/dashboard');
  return AdminDashboardModel.fromJson(res.data as Map<String, dynamic>);
});
