import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

class CampusSummary {
  final StudentInfo student;
  final FeesInfo fees;
  final AttendanceInfo attendance;
  final HomeworkInfo homework;
  final EventsInfo events;
  final int unreadMessages;
  final int recentPosts;

  CampusSummary({
    required this.student,
    required this.fees,
    required this.attendance,
    required this.homework,
    required this.events,
    required this.unreadMessages,
    required this.recentPosts,
  });

  factory CampusSummary.fromJson(Map<String, dynamic> json) =>
      CampusSummary(
        student: StudentInfo.fromJson(
            json['student'] as Map<String, dynamic>),
        fees: FeesInfo.fromJson(json['fees'] as Map<String, dynamic>),
        attendance: AttendanceInfo.fromJson(
            json['attendance'] as Map<String, dynamic>),
        homework: HomeworkInfo.fromJson(
            json['homework'] as Map<String, dynamic>),
        events: EventsInfo.fromJson(
            json['events'] as Map<String, dynamic>),
        unreadMessages: (json['unreadMessages'] as num?)?.toInt() ?? 0,
        recentPosts: (json['recentPosts'] as num?)?.toInt() ?? 0,
      );
}

class StudentInfo {
  final String id;
  final String name;
  final String? avatarUrl;
  StudentInfo({
    required this.id,
    required this.name,
    this.avatarUrl,
  });
  factory StudentInfo.fromJson(Map<String, dynamic> json) => StudentInfo(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Student',
        avatarUrl: json['avatarUrl']?.toString(),
      );
}

class FeesInfo {
  final int totalPending;
  final int totalOverdue;
  final int totalPaid;
  final int pendingCount;
  FeesInfo({
    required this.totalPending,
    required this.totalOverdue,
    required this.totalPaid,
    required this.pendingCount,
  });
  factory FeesInfo.fromJson(Map<String, dynamic> json) => FeesInfo(
        totalPending: (json['totalPending'] as num?)?.toInt() ?? 0,
        totalOverdue: (json['totalOverdue'] as num?)?.toInt() ?? 0,
        totalPaid: (json['totalPaid'] as num?)?.toInt() ?? 0,
        pendingCount: (json['pendingCount'] as num?)?.toInt() ?? 0,
      );
}

class AttendanceInfo {
  final int percent;
  final int totalDays;
  final int presentDays;
  final String todayStatus;
  final String? todayCheckIn;
  AttendanceInfo({
    required this.percent,
    required this.totalDays,
    required this.presentDays,
    required this.todayStatus,
    this.todayCheckIn,
  });
  factory AttendanceInfo.fromJson(Map<String, dynamic> json) =>
      AttendanceInfo(
        percent: (json['percent'] as num?)?.toInt() ?? 0,
        totalDays: (json['totalDays'] as num?)?.toInt() ?? 0,
        presentDays: (json['presentDays'] as num?)?.toInt() ?? 0,
        todayStatus: json['todayStatus']?.toString() ?? 'NO_DATA',
        todayCheckIn: json['todayCheckIn']?.toString(),
      );
}

class HomeworkInfo {
  final int pendingCount;
  final List<HomeworkItem> items;
  HomeworkInfo({required this.pendingCount, required this.items});
  factory HomeworkInfo.fromJson(Map<String, dynamic> json) =>
      HomeworkInfo(
        pendingCount: (json['pendingCount'] as num?)?.toInt() ?? 0,
        items: ((json['items'] as List?) ?? [])
            .map((e) =>
                HomeworkItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class HomeworkItem {
  final String id;
  final String subject;
  final String title;
  final DateTime dueDate;
  HomeworkItem({
    required this.id,
    required this.subject,
    required this.title,
    required this.dueDate,
  });
  factory HomeworkItem.fromJson(Map<String, dynamic> json) =>
      HomeworkItem(
        id: json['id']?.toString() ?? '',
        subject: json['subject']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        dueDate: DateTime.parse(json['dueDate'].toString()),
      );
}

class EventsInfo {
  final int upcomingCount;
  final List<EventItem> items;
  EventsInfo({required this.upcomingCount, required this.items});
  factory EventsInfo.fromJson(Map<String, dynamic> json) => EventsInfo(
        upcomingCount: (json['upcomingCount'] as num?)?.toInt() ?? 0,
        items: ((json['items'] as List?) ?? [])
            .map((e) =>
                EventItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class EventItem {
  final String id;
  final String title;
  final String category;
  final DateTime startAt;
  final String location;
  final bool rsvp;
  EventItem({
    required this.id,
    required this.title,
    required this.category,
    required this.startAt,
    required this.location,
    required this.rsvp,
  });
  factory EventItem.fromJson(Map<String, dynamic> json) => EventItem(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        category: json['category']?.toString() ?? '',
        startAt: DateTime.parse(json['startAt'].toString()),
        location: json['location']?.toString() ?? '',
        rsvp: json['rsvp'] == true,
      );
}

final campusSummaryProvider =
    FutureProvider.autoDispose<CampusSummary>((ref) async {
  final res = await DioClient.instance.client.get('/campus/summary');
  return CampusSummary.fromJson(res.data as Map<String, dynamic>);
});