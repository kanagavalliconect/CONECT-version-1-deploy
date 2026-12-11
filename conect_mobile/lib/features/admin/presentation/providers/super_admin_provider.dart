import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

// ─── Model for Institutions ───
class InstitutionModel {
  final String id;
  final String name;
  final String code;
  final String? type;
  final String? status;
  final String? adminName;
  final String? subscriptionPlan;
  final DateTime createdAt;

  InstitutionModel({
    required this.id,
    required this.name,
    required this.code,
    this.type,
    this.status,
    this.adminName,
    this.subscriptionPlan,
    required this.createdAt,
  });

  factory InstitutionModel.fromJson(Map<String, dynamic> json) {
    return InstitutionModel(
      id: json['id'],
      name: json['name'],
      code: json['code'],
      type: json['type'],
      status: json['status'],
      adminName: json['admin']?['name'] ?? json['adminName'],
      subscriptionPlan: json['subscriptionPlan'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}

// ─── Provider: Fetch All Institutions ───
final superAdminInstitutionsProvider =
    FutureProvider<List<InstitutionModel>>((ref) async {
  final res = await DioClient.instance.client.get('/schools/super-admin/all');
  final List data = res.data;
  return data.map((json) => InstitutionModel.fromJson(json)).toList();
});

// ─── Model for Subscription Stats ───
class SubscriptionStatsModel {
  final int activeCount;
  final int expiringCount;
  final int monthlyRevenue;

  SubscriptionStatsModel({
    required this.activeCount,
    required this.expiringCount,
    required this.monthlyRevenue,
  });

  factory SubscriptionStatsModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionStatsModel(
      activeCount: json['activeCount'] ?? 0,
      expiringCount: json['expiringCount'] ?? 0,
      monthlyRevenue: json['monthlyRevenue'] ?? 0,
    );
  }
}

// ─── Provider: Fetch Real Subscription Stats ───
final subscriptionStatsProvider =
    FutureProvider<SubscriptionStatsModel>((ref) async {
  final res = await DioClient.instance.client.get('/schools/super-admin/stats');
  return SubscriptionStatsModel.fromJson(res.data);
});
