import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

// ─── Models ───
class ManagerItem {
  final String id;
  final String name;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final String? status;
  final String? schoolId;
  final String? schoolName;
  final String? schoolCode;
  final String? schoolType;
  final DateTime createdAt;

  ManagerItem({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.avatarUrl,
    this.status,
    this.schoolId,
    this.schoolName,
    this.schoolCode,
    this.schoolType,
    required this.createdAt,
  });

  factory ManagerItem.fromJson(Map<String, dynamic> json) {
    final school = json['school'] as Map<String, dynamic>?;
    return ManagerItem(
      id: json['id'],
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'],
      avatarUrl: json['avatarUrl'],
      status: json['status'] ?? 'ACTIVE',
      schoolId: school?['id'],
      schoolName: school?['name'],
      schoolCode: school?['code'],
      schoolType: school?['institutionType'] ?? school?['type'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}

// ─── Providers ───
final managersListProvider =
    FutureProvider.autoDispose<List<ManagerItem>>((ref) async {
  final res = await DioClient.instance.client.get('/users/managers');
  final List data = res.data['managers'];
  return data.map((json) => ManagerItem.fromJson(json)).toList();
});

final managerStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/users/managers/stats');
  return res.data as Map<String, dynamic>;
});

final managerDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) async {
  final res = await DioClient.instance.client.get('/users/managers/$id');
  return res.data as Map<String, dynamic>;
});

final allAssignmentsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res =
      await DioClient.instance.client.get('/users/managers/assignments/all');
  return res.data as Map<String, dynamic>;
});
final managerActivityProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
  (ref, managerId) async {
    final res = await DioClient.instance.client
        .get('/users/managers/$managerId/activity');
    final List data = res.data;
    return data.cast<Map<String, dynamic>>();
  },
);

final managersExportProvider = FutureProvider.autoDispose<String>((ref) async {
  final res = await DioClient.instance.client.get('/users/managers/export/csv');
  return res.data['csv'] as String;
});

final allPermissionsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res =
      await DioClient.instance.client.get('/users/managers/permissions/all');
  final List data = res.data['managers'];
  return data.cast<Map<String, dynamic>>();
});

final availableSchoolsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res =
      await DioClient.instance.client.get('/users/managers/available-schools');
  final List data = res.data;
  return data.cast<Map<String, dynamic>>();
});
