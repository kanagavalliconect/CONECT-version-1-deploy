class NotificationModel {
  final String id;
  final String title;
  final String message;
  final String category;
  final bool isRead;
  final String? createdAt;
  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.isRead,
    this.createdAt,
  });
  factory NotificationModel.fromJson(Map<String, dynamic> j) => NotificationModel(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        message: j['message']?.toString() ?? '',
        category: j['category']?.toString() ?? 'GENERAL',
        isRead: j['isRead'] == true,
        createdAt: j['createdAt']?.toString(),
      );
}

class AnnouncementModel {
  final String id;
  final String title;
  final String message;
  final String category;
  final String audience;
  final String? departmentId;
  final String? courseId;
  final String priority;
  final String? attachmentUrl;
  final String? createdAt;
  AnnouncementModel({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.audience,
    this.departmentId,
    this.courseId,
    required this.priority,
    this.attachmentUrl,
    this.createdAt,
  });
  factory AnnouncementModel.fromJson(Map<String, dynamic> j) => AnnouncementModel(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        message: j['message']?.toString() ?? '',
        category: j['category']?.toString() ?? 'GENERAL',
        audience: j['audience']?.toString() ?? 'ALL',
        departmentId: j['departmentId']?.toString(),
        courseId: j['courseId']?.toString(),
        priority: j['priority']?.toString() ?? 'NORMAL',
        attachmentUrl: j['attachmentUrl']?.toString(),
        createdAt: j['createdAt']?.toString(),
      );
}

class CampusEventModel {
  final String id;
  final String title;
  final String? description;
  final String eventType;
  final String startAt;
  final String? endAt;
  final String venue;
  final String audience;
  final String? imageUrl;
  final String? createdAt;
  CampusEventModel({
    required this.id,
    required this.title,
    this.description,
    required this.eventType,
    required this.startAt,
    this.endAt,
    required this.venue,
    required this.audience,
    this.imageUrl,
    this.createdAt,
  });
  factory CampusEventModel.fromJson(Map<String, dynamic> j) => CampusEventModel(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString(),
        eventType: j['eventType']?.toString() ?? 'ACADEMIC',
        startAt: j['startAt']?.toString() ?? '',
        endAt: j['endAt']?.toString(),
        venue: j['venue']?.toString() ?? '',
        audience: j['audience']?.toString() ?? 'ALL',
        imageUrl: j['imageUrl']?.toString(),
        createdAt: j['createdAt']?.toString(),
      );
}

class CommOptions {
  static const List<String> categories = [
    'GENERAL',
    'ACADEMIC',
    'EXAM',
    'FEE',
    'EVENT',
    'URGENT',
  ];
  static const List<String> audiences = ['ALL', 'STUDENT', 'TEACHER', 'STAFF'];
  static const List<String> eventTypes = [
    'ACADEMIC',
    'CULTURAL',
    'SPORTS',
    'SEMINAR',
    'OTHER',
  ];
}