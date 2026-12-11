
class ParentDashboardModel {
  final StudentInfo student;
  final FeeSummary fees;
  final AttendanceSummary attendance;
  final HomeworkSummary homework;
  final EventSummary events;
  final int unreadMessages;
  final int recentPosts;

  const ParentDashboardModel({
    required this.student,
    required this.fees,
    required this.attendance,
    required this.homework,
    required this.events,
    required this.unreadMessages,
    required this.recentPosts,
  });

  factory ParentDashboardModel.fromJson(Map<String, dynamic> json) {
    return ParentDashboardModel(
      student: StudentInfo.fromJson(_map(json['student'])),
      fees: FeeSummary.fromJson(_map(json['fees'])),
      attendance:
          AttendanceSummary.fromJson(_map(json['attendance'])),
      homework: HomeworkSummary.fromJson(_map(json['homework'])),
      events: EventSummary.fromJson(_map(json['events'])),
      unreadMessages: _int(json['unreadMessages']),
      recentPosts: _int(json['recentPosts']),
    );
  }

  static Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    return {};
  }

  static int _int(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _double(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class StudentInfo {
  final String id;
  final String name;
  final String? avatarUrl;

  const StudentInfo({
    required this.id,
    required this.name,
    this.avatarUrl,
  });

  factory StudentInfo.fromJson(Map<String, dynamic> json) {
    return StudentInfo(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Student',
      avatarUrl: json['avatarUrl']?.toString(),
    );
  }
}

class FeeSummary {
  final int totalPending;
  final int totalOverdue;
  final int totalPaid;
  final int pendingCount;

  const FeeSummary({
    required this.totalPending,
    required this.totalOverdue,
    required this.totalPaid,
    required this.pendingCount,
  });

  factory FeeSummary.fromJson(Map<String, dynamic> json) {
    return FeeSummary(
      totalPending: ParentDashboardModel._int(json['totalPending']),
      totalOverdue: ParentDashboardModel._int(json['totalOverdue']),
      totalPaid: ParentDashboardModel._int(json['totalPaid']),
      pendingCount: ParentDashboardModel._int(json['pendingCount']),
    );
  }
}

class AttendanceSummary {
  final int percent;
  final int totalDays;
  final int presentDays;
  final String todayStatus;
  final String? todayCheckIn;

  const AttendanceSummary({
    required this.percent,
    required this.totalDays,
    required this.presentDays,
    required this.todayStatus,
    this.todayCheckIn,
  });

  factory AttendanceSummary.fromJson(Map<String, dynamic> json) {
    return AttendanceSummary(
      percent: ParentDashboardModel._int(json['percent']),
      totalDays: ParentDashboardModel._int(json['totalDays']),
      presentDays: ParentDashboardModel._int(json['presentDays']),
      todayStatus: json['todayStatus']?.toString() ?? 'NO_DATA',
      todayCheckIn: json['todayCheckIn']?.toString(),
    );
  }
}

class HomeworkSummary {
  final int pendingCount;
  final List<HomeworkItem> items;

  const HomeworkSummary({
    required this.pendingCount,
    required this.items,
  });

  factory HomeworkSummary.fromJson(Map<String, dynamic> json) {
    final items = json['items'] as List? ?? [];

    return HomeworkSummary(
      pendingCount: ParentDashboardModel._int(json['pendingCount']),
      items: items
          .whereType<Map>()
          .map((e) => HomeworkItem.fromJson(
                Map<String, dynamic>.from(e),
              ))
          .toList(),
    );
  }
}

class HomeworkItem {
  final String id;
  final String subject;
  final String title;
  final String dueDate;

  const HomeworkItem({
    required this.id,
    required this.subject,
    required this.title,
    required this.dueDate,
  });

  factory HomeworkItem.fromJson(Map<String, dynamic> json) {
    return HomeworkItem(
      id: json['id']?.toString() ?? '',
      subject: json['subject']?.toString() ?? 'General',
      title: json['title']?.toString() ?? 'Homework',
      dueDate: json['dueDate']?.toString() ?? '',
    );
  }
}

class EventSummary {
  final int upcomingCount;
  final List<EventItem> items;

  const EventSummary({
    required this.upcomingCount,
    required this.items,
  });

  factory EventSummary.fromJson(Map<String, dynamic> json) {
    final items = json['items'] as List? ?? [];

    return EventSummary(
      upcomingCount:
          ParentDashboardModel._int(json['upcomingCount']),
      items: items
          .whereType<Map>()
          .map((e) => EventItem.fromJson(
                Map<String, dynamic>.from(e),
              ))
          .toList(),
    );
  }
}

class EventItem {
  final String id;
  final String title;
  final String category;
  final String startAt;
  final String? location;
  final bool rsvp;

  const EventItem({
    required this.id,
    required this.title,
    required this.category,
    required this.startAt,
    this.location,
    required this.rsvp,
  });

  factory EventItem.fromJson(Map<String, dynamic> json) {
    return EventItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'School event',
      category: json['category']?.toString() ?? 'EVENT',
      startAt: json['startAt']?.toString() ?? '',
      location: json['location']?.toString(),
      rsvp: json['rsvp'] == true,
    );
  }
}
