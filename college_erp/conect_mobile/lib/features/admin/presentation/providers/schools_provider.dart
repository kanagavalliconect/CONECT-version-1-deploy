import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

class SchoolStats {
  final int total;
  final int active;
  final int pending;
  final int suspended;
  final int totalUsers;

  SchoolStats({
    required this.total,
    required this.active,
    required this.pending,
    required this.suspended,
    required this.totalUsers,
  });

  factory SchoolStats.fromJson(Map<String, dynamic> json) => SchoolStats(
        total: (json['total'] as num?)?.toInt() ?? 0,
        active: (json['active'] as num?)?.toInt() ?? 0,
        pending: (json['pending'] as num?)?.toInt() ?? 0,
        suspended: (json['suspended'] as num?)?.toInt() ?? 0,
        totalUsers: (json['totalUsers'] as num?)?.toInt() ?? 0,
      );
}

class SchoolListItem {
  final String id;
  final String name;
  final String code;
  final String type;
  final String? city;
  final String? state;
  final String? logoUrl;
  final String status;
  final String subscriptionPlan;
  final DateTime? subscriptionEnd;
  final int studentCount;
  final int modulesEnabled;
  final DateTime createdAt;

  SchoolListItem({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    this.city,
    this.state,
    this.logoUrl,
    required this.status,
    required this.subscriptionPlan,
    this.subscriptionEnd,
    required this.studentCount,
    required this.modulesEnabled,
    required this.createdAt,
  });

  factory SchoolListItem.fromJson(Map<String, dynamic> json) =>
      SchoolListItem(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        code: json['code']?.toString() ?? '',
        type: json['type']?.toString() ?? 'High School',
        city: json['city']?.toString(),
        state: json['state']?.toString(),
        logoUrl: json['logoUrl']?.toString(),
        status: json['status']?.toString() ?? 'PENDING',
        subscriptionPlan:
            json['subscriptionPlan']?.toString() ?? 'Basic',
        subscriptionEnd: json['subscriptionEnd'] != null
            ? DateTime.tryParse(json['subscriptionEnd'].toString())
            : null,
        studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
        modulesEnabled:
            (json['modulesEnabled'] as num?)?.toInt() ?? 0,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'].toString())
            : DateTime.now(),
      );
}

class SchoolDetail {
  final String id;
  final String name;
  final String code;
  final String type;
  final String? board;
  final int? establishedYear;
  final String? logoUrl;
  final String? description;
  final String? website;
  final String? email;
  final String? phone;
  final String? altPhone;
  final String? addressLine1;
  final String? addressLine2;
  final String? city;
  final String? district;
  final String? state;
  final String country;
  final String? pincode;
  final String academicYear;
  final List<String> classesOffered;
  final List<String> sections;
  final String medium;
  final int? studentCapacity;
  final int? staffCapacity;
  final List<String> workingDays;
  final String subscriptionPlan;
  final String status;
  final DateTime? subscriptionStart;
  final DateTime? subscriptionEnd;
  final DateTime createdAt;
  final Map<String, bool> modules;
  final int userCount;

  SchoolDetail({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    this.board,
    this.establishedYear,
    this.logoUrl,
    this.description,
    this.website,
    this.email,
    this.phone,
    this.altPhone,
    this.addressLine1,
    this.addressLine2,
    this.city,
    this.district,
    this.state,
    required this.country,
    this.pincode,
    required this.academicYear,
    required this.classesOffered,
    required this.sections,
    required this.medium,
    this.studentCapacity,
    this.staffCapacity,
    required this.workingDays,
    required this.subscriptionPlan,
    required this.status,
    this.subscriptionStart,
    this.subscriptionEnd,
    required this.createdAt,
    required this.modules,
    required this.userCount,
  });

  factory SchoolDetail.fromJson(Map<String, dynamic> json) {
    final modulesList = (json['modules'] as List?) ?? [];
    final modulesMap = <String, bool>{};
    for (final m in modulesList) {
      modulesMap[m['moduleKey']?.toString() ?? ''] =
          m['enabled'] == true;
    }

    return SchoolDetail(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      type: json['type']?.toString() ?? 'High School',
      board: json['board']?.toString(),
      establishedYear:
          (json['establishedYear'] as num?)?.toInt(),
      logoUrl: json['logoUrl']?.toString(),
      description: json['description']?.toString(),
      website: json['website']?.toString(),
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      altPhone: json['altPhone']?.toString(),
      addressLine1: json['addressLine1']?.toString(),
      addressLine2: json['addressLine2']?.toString(),
      city: json['city']?.toString(),
      district: json['district']?.toString(),
      state: json['state']?.toString(),
      country: json['country']?.toString() ?? 'India',
      pincode: json['pincode']?.toString(),
      academicYear:
          json['academicYear']?.toString() ?? '2026-2027',
      classesOffered: List<String>.from(json['classesOffered'] ?? []),
      sections: List<String>.from(json['sections'] ?? []),
      medium: json['medium']?.toString() ?? 'English',
      studentCapacity:
          (json['studentCapacity'] as num?)?.toInt(),
      staffCapacity: (json['staffCapacity'] as num?)?.toInt(),
      workingDays: List<String>.from(json['workingDays'] ?? []),
      subscriptionPlan:
          json['subscriptionPlan']?.toString() ?? 'Basic',
      status: json['status']?.toString() ?? 'PENDING',
      subscriptionStart: json['subscriptionStart'] != null
          ? DateTime.tryParse(json['subscriptionStart'].toString())
          : null,
      subscriptionEnd: json['subscriptionEnd'] != null
          ? DateTime.tryParse(json['subscriptionEnd'].toString())
          : null,
      createdAt: DateTime.parse(json['createdAt'].toString()),
      modules: modulesMap,
      userCount:
          (json['_count']?['users'] as num?)?.toInt() ?? 0,
    );
  }
}

final schoolsListProvider =
    FutureProvider.autoDispose<List<SchoolListItem>>((ref) async {
  final res = await DioClient.instance.client.get('/schools');
  final raw = (res.data as List?) ?? [];
  return raw
      .map((e) => SchoolListItem.fromJson(e as Map<String, dynamic>))
      .toList();
});

final schoolsStatsProvider =
    FutureProvider.autoDispose<SchoolStats>((ref) async {
  final res = await DioClient.instance.client.get('/schools/stats');
  return SchoolStats.fromJson(res.data as Map<String, dynamic>);
});

final schoolDetailProvider = FutureProvider.autoDispose
    .family<SchoolDetail, String>((ref, id) async {
  final res = await DioClient.instance.client.get('/schools/$id');
  return SchoolDetail.fromJson(res.data as Map<String, dynamic>);
});

class CollegeAdmin {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final DateTime createdAt;

  CollegeAdmin({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    required this.createdAt,
  });

  factory CollegeAdmin.fromJson(Map<String, dynamic> json) => CollegeAdmin(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        role: json['role']?.toString() ?? 'COLLEGE_ADMIN',
        avatarUrl: json['avatarUrl']?.toString(),
        createdAt: DateTime.parse(json['createdAt'].toString()),
      );
}

final collegeAdminsProvider = FutureProvider.autoDispose
    .family<List<CollegeAdmin>, String>((ref, collegeId) async {
  final res = await DioClient.instance.client.get('/colleges/$collegeId/admins');
  final raw = (res.data as List?) ?? [];
  return raw.map((e) => CollegeAdmin.fromJson(e as Map<String, dynamic>)).toList();
});