/// Models for the Discipline Management module.

class DisciplineCase {
  final String id;
  final String caseNo;
  final String studentId;
  final String studentName;
  final String? departmentId;
  final String? departmentName;
  final String reportedById;
  final String category;
  final String severity;
  final String title;
  final String description;
  final String place;
  final String incidentDate;
  final String status;
  final List<String> attachmentUrls;
  final int reviewsCount;
  final int actionsCount;
  final int appealsCount;
  final String createdAt;
  final List<DisciplineReview> reviews;
  final List<DisciplineActionItem> actions;
  final List<DisciplineAppeal> appeals;
  final List<DisciplineReply> replies;

  const DisciplineCase({
    required this.id,
    required this.caseNo,
    required this.studentId,
    required this.studentName,
    this.departmentId,
    this.departmentName,
    required this.reportedById,
    required this.category,
    required this.severity,
    required this.title,
    required this.description,
    required this.place,
    required this.incidentDate,
    required this.status,
    this.attachmentUrls = const [],
    this.reviewsCount = 0,
    this.actionsCount = 0,
    this.appealsCount = 0,
    required this.createdAt,
    this.reviews = const [],
    this.actions = const [],
    this.appeals = const [],
    this.replies = const [],
  });

  bool get isPending => status == 'SUBMITTED' || status == 'UNDER_REVIEW';
  bool get canAppeal => status == 'ACTIONED' || status == 'CLOSED';

  factory DisciplineCase.fromJson(Map<String, dynamic> j) => DisciplineCase(
        id: j['id']?.toString() ?? '',
        caseNo: j['caseNo']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        studentName: j['studentName']?.toString() ?? '',
        departmentId: j['departmentId']?.toString(),
        departmentName: j['departmentName']?.toString(),
        reportedById: j['reportedById']?.toString() ?? '',
        category: j['category']?.toString() ?? 'GENERAL',
        severity: j['severity']?.toString() ?? 'LOW',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        place: j['place']?.toString() ?? '',
        incidentDate: j['incidentDate']?.toString() ?? '',
        status: j['status']?.toString() ?? 'SUBMITTED',
        attachmentUrls: (j['attachmentUrls'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        reviewsCount: (j['reviewsCount'] as num?)?.toInt() ?? 0,
        actionsCount: (j['actionsCount'] as num?)?.toInt() ?? 0,
        appealsCount: (j['appealsCount'] as num?)?.toInt() ?? 0,
        createdAt: j['createdAt']?.toString() ?? '',
        reviews: (j['reviews'] as List?)
                ?.map((e) => DisciplineReview.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        actions: (j['actions'] as List?)
                ?.map((e) => DisciplineActionItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        appeals: (j['appeals'] as List?)
                ?.map((e) => DisciplineAppeal.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        replies: (j['replies'] as List?)
                ?.map((e) => DisciplineReply.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class DisciplineReview {
  final String id;
  final String reviewerId;
  final String decision;
  final String? remarks;
  final String createdAt;
  const DisciplineReview({
    required this.id,
    required this.reviewerId,
    required this.decision,
    this.remarks,
    required this.createdAt,
  });
  factory DisciplineReview.fromJson(Map<String, dynamic> j) => DisciplineReview(
        id: j['id']?.toString() ?? '',
        reviewerId: j['reviewerId']?.toString() ?? '',
        decision: j['decision']?.toString() ?? '',
        remarks: j['remarks']?.toString(),
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class DisciplineActionItem {
  final String id;
  final String type;
  final String? details;
  final int? durationDays;
  final double? fineAmount;
  final String decidedById;
  final String decidedAt;
  const DisciplineActionItem({
    required this.id,
    required this.type,
    this.details,
    this.durationDays,
    this.fineAmount,
    required this.decidedById,
    required this.decidedAt,
  });
  factory DisciplineActionItem.fromJson(Map<String, dynamic> j) =>
      DisciplineActionItem(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        details: j['details']?.toString(),
        durationDays: (j['durationDays'] as num?)?.toInt(),
        fineAmount: (j['fineAmount'] as num?)?.toDouble(),
        decidedById: j['decidedById']?.toString() ?? '',
        decidedAt: j['decidedAt']?.toString() ?? '',
      );
}

class DisciplineAppeal {
  final String id;
  final String studentId;
  final String reason;
  final String status;
  final String? decidedById;
  final String? decidedAt;
  final String createdAt;
  const DisciplineAppeal({
    required this.id,
    required this.studentId,
    required this.reason,
    required this.status,
    this.decidedById,
    this.decidedAt,
    required this.createdAt,
  });
  factory DisciplineAppeal.fromJson(Map<String, dynamic> j) => DisciplineAppeal(
        id: j['id']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        reason: j['reason']?.toString() ?? '',
        status: j['status']?.toString() ?? 'PENDING',
        decidedById: j['decidedById']?.toString(),
        decidedAt: j['decidedAt']?.toString(),
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class DisciplineStats {
  final int total;
  final int pending;
  final int approved;
  final int actioned;
  final int appeals;
  const DisciplineStats({
    required this.total,
    required this.pending,
    required this.approved,
    required this.actioned,
    required this.appeals,
  });
  factory DisciplineStats.fromJson(Map<String, dynamic> j) => DisciplineStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        pending: (j['pending'] as num?)?.toInt() ?? 0,
        approved: (j['approved'] as num?)?.toInt() ?? 0,
        actioned: (j['actioned'] as num?)?.toInt() ?? 0,
        appeals: (j['appeals'] as num?)?.toInt() ?? 0,
      );
}

class DisciplineAnalyticsStats {
  final int total;
  final List<DisciplineAnalyticsBucket> severity;
  final List<DisciplineAnalyticsBucket> category;
  final List<DisciplineAnalyticsBucket> monthly;
  final List<DisciplineAnalyticsBucket> status;

  const DisciplineAnalyticsStats({
    required this.total,
    required this.severity,
    required this.category,
    required this.monthly,
    required this.status,
  });

  factory DisciplineAnalyticsStats.fromJson(Map<String, dynamic> j) {
    return DisciplineAnalyticsStats(
      total: (j['total'] as num?)?.toInt() ?? 0,
      severity: ((j['severity'] as List?) ?? [])
          .map((e) => DisciplineAnalyticsBucket.fromJson(e as Map<String, dynamic>))
          .toList(),
      category: ((j['category'] as List?) ?? [])
          .map((e) => DisciplineAnalyticsBucket.fromJson(e as Map<String, dynamic>))
          .toList(),
      monthly: ((j['monthly'] as List?) ?? [])
          .map((e) => DisciplineAnalyticsBucket.fromJson(e as Map<String, dynamic>))
          .toList(),
      status: ((j['status'] as List?) ?? [])
          .map((e) => DisciplineAnalyticsBucket.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DisciplineAnalyticsBucket {
  final String label;
  final int count;
  const DisciplineAnalyticsBucket({required this.label, required this.count});
  factory DisciplineAnalyticsBucket.fromJson(Map<String, dynamic> j) =>
      DisciplineAnalyticsBucket(
        label: j['label']?.toString() ?? j['severity']?.toString() ?? j['category']?.toString() ?? j['month']?.toString() ?? j['status']?.toString() ?? '',
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class DisciplineReply {
  final String id;
  final String caseId;
  final String userId;
  final String userName;
  final String message;
  final String createdAt;

  const DisciplineReply({
    required this.id,
    required this.caseId,
    required this.userId,
    required this.userName,
    required this.message,
    required this.createdAt,
  });

  factory DisciplineReply.fromJson(Map<String, dynamic> j) => DisciplineReply(
        id: j['id']?.toString() ?? '',
        caseId: j['caseId']?.toString() ?? '',
        userId: j['userId']?.toString() ?? '',
        userName: j['userName']?.toString() ?? 'Unknown',
        message: j['message']?.toString() ?? '',
        createdAt: j['createdAt']?.toString() ?? '',
      );
}