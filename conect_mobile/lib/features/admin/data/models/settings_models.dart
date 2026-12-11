class InstitutionProfileModel {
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
  final String? country;
  final String? pincode;
  final String academicYear;
  final String? sessionStartDate;
  final String? sessionEndDate;
  final List<String> workingDays;

  InstitutionProfileModel({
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
    this.country,
    this.pincode,
    required this.academicYear,
    this.sessionStartDate,
    this.sessionEndDate,
    required this.workingDays,
  });

  factory InstitutionProfileModel.fromJson(Map<String, dynamic> j) =>
      InstitutionProfileModel(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        code: j['code']?.toString() ?? '',
        type: j['type']?.toString() ?? 'High School',
        board: j['board']?.toString(),
        establishedYear: (j['establishedYear'] as num?)?.toInt(),
        logoUrl: j['logoUrl']?.toString(),
        description: j['description']?.toString(),
        website: j['website']?.toString(),
        email: j['email']?.toString(),
        phone: j['phone']?.toString(),
        altPhone: j['altPhone']?.toString(),
        addressLine1: j['addressLine1']?.toString(),
        addressLine2: j['addressLine2']?.toString(),
        city: j['city']?.toString(),
        district: j['district']?.toString(),
        state: j['state']?.toString(),
        country: j['country']?.toString(),
        pincode: j['pincode']?.toString(),
        academicYear: j['academicYear']?.toString() ?? '',
        sessionStartDate: j['sessionStartDate']?.toString(),
        sessionEndDate: j['sessionEndDate']?.toString(),
        workingDays: ((j['workingDays'] as List?) ?? [])
            .map((e) => e.toString())
            .toList(),
      );
}

class AdminUserModel {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final bool active;
  final DateTime createdAt;

  AdminUserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    required this.active,
    required this.createdAt,
  });

  factory AdminUserModel.fromJson(Map<String, dynamic> j) => AdminUserModel(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        role: j['role']?.toString() ?? 'STUDENT',
        avatarUrl: j['avatarUrl']?.toString(),
        active: j['active'] == true,
        createdAt: DateTime.parse(j['createdAt'].toString()),
      );
}

class AuditLogEntry {
  final String id;
  final String action;
  final String targetType;
  final String targetId;
  final Map<String, dynamic>? metadata;
  final DateTime createdAt;
  final String actorName;
  final String actorRole;

  AuditLogEntry({
    required this.id,
    required this.action,
    required this.targetType,
    required this.targetId,
    this.metadata,
    required this.createdAt,
    required this.actorName,
    required this.actorRole,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> j) => AuditLogEntry(
        id: j['id'].toString(),
        action: j['action']?.toString() ?? '',
        targetType: j['targetType']?.toString() ?? '',
        targetId: j['targetId']?.toString() ?? '',
        metadata: j['metadata'] as Map<String, dynamic>?,
        createdAt: DateTime.parse(j['createdAt'].toString()),
        actorName: j['actorName']?.toString() ?? 'Unknown',
        actorRole: j['actorRole']?.toString() ?? '',
      );
}

class AuditLogPageResult {
  final int total;
  final int page;
  final int limit;
  final List<AuditLogEntry> items;

  AuditLogPageResult({
    required this.total,
    required this.page,
    required this.limit,
    required this.items,
  });

  factory AuditLogPageResult.fromJson(Map<String, dynamic> j) {
    final raw = (j['items'] as List?) ?? [];
    return AuditLogPageResult(
      total: (j['total'] as num?)?.toInt() ?? 0,
      page: (j['page'] as num?)?.toInt() ?? 1,
      limit: (j['limit'] as num?)?.toInt() ?? 50,
      items: raw
          .map((e) => AuditLogEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class NotificationPreferencesModel {
  final bool attendanceAlerts;
  final bool feeReminders;
  final bool examResults;
  final bool announcements;
  final bool weeklyDigest;

  NotificationPreferencesModel({
    required this.attendanceAlerts,
    required this.feeReminders,
    required this.examResults,
    required this.announcements,
    required this.weeklyDigest,
  });

  factory NotificationPreferencesModel.fromJson(Map<String, dynamic> j) =>
      NotificationPreferencesModel(
        attendanceAlerts: j['attendanceAlerts'] != false,
        feeReminders: j['feeReminders'] != false,
        examResults: j['examResults'] != false,
        announcements: j['announcements'] != false,
        weeklyDigest: j['weeklyDigest'] == true,
      );

  Map<String, dynamic> toJson() => {
        'attendanceAlerts': attendanceAlerts,
        'feeReminders': feeReminders,
        'examResults': examResults,
        'announcements': announcements,
        'weeklyDigest': weeklyDigest,
      };

  NotificationPreferencesModel copyWith({
    bool? attendanceAlerts,
    bool? feeReminders,
    bool? examResults,
    bool? announcements,
    bool? weeklyDigest,
  }) {
    return NotificationPreferencesModel(
      attendanceAlerts: attendanceAlerts ?? this.attendanceAlerts,
      feeReminders: feeReminders ?? this.feeReminders,
      examResults: examResults ?? this.examResults,
      announcements: announcements ?? this.announcements,
      weeklyDigest: weeklyDigest ?? this.weeklyDigest,
    );
  }
}
