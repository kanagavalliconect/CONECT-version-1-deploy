class CollegeListItem {
  final String id;
  final String name;
  final String code;
  final String type;
  final String category;
  final String? affiliatedUniversity;
  final String? city;
  final String? state;
  final String? logoUrl;
  final String status;
  final String subscriptionPlan;
  final DateTime? subscriptionEnd;
  final int studentCount;
  final int modulesEnabled;
  final DateTime createdAt;

  CollegeListItem({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    this.category = 'OTHER',
    this.affiliatedUniversity,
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

  factory CollegeListItem.fromJson(Map<String, dynamic> j) => CollegeListItem(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Unnamed College',
        code: j['code']?.toString() ?? '',
        type: j['type']?.toString() ?? 'College',
        category: j['category']?.toString() ?? 'OTHER',
        affiliatedUniversity: j['affiliatedUniversity']?.toString(),
        city: j['city']?.toString(),
        state: j['state']?.toString(),
        logoUrl: j['logoUrl']?.toString(),
        status: (j['status']?.toString() ?? 'PENDING').toUpperCase(),
        subscriptionPlan: j['subscriptionPlan']?.toString() ?? 'Basic',
        subscriptionEnd: j['subscriptionEnd'] != null
            ? DateTime.tryParse(j['subscriptionEnd'].toString())
            : null,
        studentCount: (j['studentCount'] as num?)?.toInt() ?? 0,
        modulesEnabled: (j['modulesEnabled'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

class CollegeStats {
  final int total;
  final int active;
  final int pending;
  final int suspended;
  final int expired;
  final int totalUsers;

  CollegeStats({
    required this.total,
    required this.active,
    required this.pending,
    required this.suspended,
    required this.expired,
    required this.totalUsers,
  });

  factory CollegeStats.fromJson(Map<String, dynamic> j) => CollegeStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        active: (j['active'] as num?)?.toInt() ?? 0,
        pending: (j['pending'] as num?)?.toInt() ?? 0,
        suspended: (j['suspended'] as num?)?.toInt() ?? 0,
        expired: (j['expired'] as num?)?.toInt() ?? 0,
        totalUsers: (j['totalUsers'] as num?)?.toInt() ?? 0,
      );

  static CollegeStats empty() => CollegeStats(
        total: 0, active: 0, pending: 0, suspended: 0, expired: 0, totalUsers: 0,
      );
}

class ModuleItem {
  final String moduleKey;
  final String name;
  final String description;
  final String category;
  final String? icon;
  final int defaultPrice;
  final bool isCore;
  final bool enabled;
  final DateTime? activatedAt;
  final DateTime? expiresAt;
  final int? price;
  final String? remarks;

  ModuleItem({
    required this.moduleKey,
    required this.name,
    required this.description,
    required this.category,
    this.icon,
    required this.defaultPrice,
    required this.isCore,
    required this.enabled,
    this.activatedAt,
    this.expiresAt,
    this.price,
    this.remarks,
  });

  factory ModuleItem.fromJson(Map<String, dynamic> j) => ModuleItem(
        moduleKey: j['moduleKey']?.toString() ?? j['key']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        category: j['category']?.toString() ?? 'General',
        icon: j['icon']?.toString(),
        defaultPrice: (j['defaultPrice'] as num?)?.toInt() ?? 0,
        isCore: j['isCore'] == true,
        enabled: j['enabled'] == true,
        activatedAt: j['activatedAt'] != null
            ? DateTime.tryParse(j['activatedAt'].toString())
            : null,
        expiresAt: j['expiresAt'] != null
            ? DateTime.tryParse(j['expiresAt'].toString())
            : null,
        price: (j['price'] as num?)?.toInt(),
        remarks: j['remarks']?.toString(),
      );
}