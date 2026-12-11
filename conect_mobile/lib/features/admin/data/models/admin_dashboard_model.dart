class AdminDashboardModel {
  final int totalStudents;
  final int totalTeachers;
  final int totalParents;
  final int totalClasses;
  final int todayStudentAttendance;
  final int todayTeacherAttendance;
  final int studentsAbsentToday;
  final int pendingFeesAmount;
  final int pendingFeesCount;
  final int totalFeeCollection;
  final int upcomingExamsCount;
  final List<UpcomingExam> upcomingExams;
  final List<RecentActivity> recentActivities;
  final List<UpcomingEvent> upcomingEvents;

  AdminDashboardModel({
    required this.totalStudents,
    required this.totalTeachers,
    required this.totalParents,
    required this.totalClasses,
    required this.todayStudentAttendance,
    required this.todayTeacherAttendance,
    required this.studentsAbsentToday,
    required this.pendingFeesAmount,
    required this.pendingFeesCount,
    required this.totalFeeCollection,
    required this.upcomingExamsCount,
    required this.upcomingExams,
    required this.recentActivities,
    required this.upcomingEvents,
  });

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) {
    final s = json['stats'] as Map<String, dynamic>? ?? {};
    return AdminDashboardModel(
      totalStudents: (s['totalStudents'] as num?)?.toInt() ?? 0,
      totalTeachers: (s['totalTeachers'] as num?)?.toInt() ?? 0,
      totalParents: (s['totalParents'] as num?)?.toInt() ?? 0,
      totalClasses: (s['totalClasses'] as num?)?.toInt() ?? 0,
      todayStudentAttendance:
          (s['todayStudentAttendance'] as num?)?.toInt() ?? 0,
      todayTeacherAttendance:
          (s['todayTeacherAttendance'] as num?)?.toInt() ?? 0,
      studentsAbsentToday: (s['studentsAbsentToday'] as num?)?.toInt() ?? 0,
      pendingFeesAmount: (s['pendingFeesAmount'] as num?)?.toInt() ?? 0,
      pendingFeesCount: (s['pendingFeesCount'] as num?)?.toInt() ?? 0,
      totalFeeCollection: (s['totalFeeCollection'] as num?)?.toInt() ?? 0,
      upcomingExamsCount: (s['upcomingExamsCount'] as num?)?.toInt() ?? 0,
      upcomingExams: ((json['upcomingExams'] as List?) ?? [])
          .map((e) => UpcomingExam.fromJson(e as Map<String, dynamic>))
          .toList(),
      recentActivities: ((json['recentActivities'] as List?) ?? [])
          .map((e) => RecentActivity.fromJson(e as Map<String, dynamic>))
          .toList(),
      upcomingEvents: ((json['upcomingEvents'] as List?) ?? [])
          .map((e) => UpcomingEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class UpcomingExam {
  final String id;
  final String name;
  final String classRoom;
  final DateTime startDate;
  UpcomingExam(
      {required this.id,
      required this.name,
      required this.classRoom,
      required this.startDate});
  factory UpcomingExam.fromJson(Map<String, dynamic> j) => UpcomingExam(
        id: j['id'].toString(),
        name: j['name'].toString(),
        classRoom: j['class']?.toString() ?? '',
        startDate: DateTime.parse(j['startDate'].toString()),
      );
}

class RecentActivity {
  final String id;
  final String action;
  final String targetType;
  final DateTime createdAt;
  RecentActivity(
      {required this.id,
      required this.action,
      required this.targetType,
      required this.createdAt});
  factory RecentActivity.fromJson(Map<String, dynamic> j) => RecentActivity(
        id: j['id'].toString(),
        action: j['action'].toString(),
        targetType: j['targetType'].toString(),
        createdAt: DateTime.parse(j['createdAt'].toString()),
      );
}

class UpcomingEvent {
  final String id;
  final String title;
  final DateTime startAt;
  final String location;
  UpcomingEvent(
      {required this.id,
      required this.title,
      required this.startAt,
      required this.location});
  factory UpcomingEvent.fromJson(Map<String, dynamic> j) => UpcomingEvent(
        id: j['id'].toString(),
        title: j['title'].toString(),
        startAt: DateTime.parse(j['startAt'].toString()),
        location: j['location']?.toString() ?? '',
      );
}
