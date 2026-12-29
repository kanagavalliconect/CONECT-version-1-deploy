class VirtualClassroomSession {
  const VirtualClassroomSession({
    required this.id,
    required this.title,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.durationMinutes,
    required this.classRoomId,
    required this.className,
    required this.section,
    required this.subjectId,
    required this.subjectName,
    required this.teacherId,
    required this.teacherName,
    required this.waitingRoomEnabled,
    required this.recordingEnabled,
    required this.attendanceCount,
    this.description,
  });

  final String id;
  final String title;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;
  final int durationMinutes;
  final String classRoomId;
  final String className;
  final String section;
  final String subjectId;
  final String subjectName;
  final String teacherId;
  final String teacherName;
  final bool waitingRoomEnabled;
  final bool recordingEnabled;
  final int attendanceCount;
  final String? description;

  factory VirtualClassroomSession.fromJson(Map<String, dynamic> json) {
    final classroom = _map(json['classRoom']);
    final subject = _map(json['subject']);
    final teacher = _map(json['teacher']);
    final counts = _map(json['_count']);
    return VirtualClassroomSession(
      id: _text(json['id']),
      title: _text(json['title'], fallback: 'Online class'),
      status: _text(json['status'], fallback: 'SCHEDULED').toUpperCase(),
      startsAt: DateTime.tryParse(_text(json['startsAt']))?.toLocal() ??
          DateTime.now(),
      endsAt:
          DateTime.tryParse(_text(json['endsAt']))?.toLocal() ?? DateTime.now(),
      durationMinutes: _number(json['durationMinutes'], fallback: 45),
      classRoomId: _text(json['classRoomId']),
      className: _text(classroom['name'], fallback: 'Class'),
      section: _text(classroom['section']),
      subjectId: _text(json['subjectId']),
      subjectName: _text(subject['name'], fallback: 'Subject'),
      teacherId: _text(json['teacherId']),
      teacherName: _text(teacher['name'], fallback: 'Teacher'),
      waitingRoomEnabled: json['waitingRoomEnabled'] == true,
      recordingEnabled: json['recordingEnabled'] == true,
      attendanceCount: _number(counts['attendance']),
      description: json['description']?.toString(),
    );
  }

  String get classLabel =>
      section.isEmpty ? className : '$className - $section';
}

class VirtualClassroomDashboard {
  const VirtualClassroomDashboard(
      {required this.counts, required this.classes});
  final Map<String, int> counts;
  final List<VirtualClassroomSession> classes;

  factory VirtualClassroomDashboard.fromJson(Map<String, dynamic> json) {
    final rawCounts = _map(json['counts']);
    final rawClasses = json['classes'];
    return VirtualClassroomDashboard(
      counts: rawCounts.map((key, value) => MapEntry(key, _number(value))),
      classes: rawClasses is List
          ? rawClasses
              .whereType<Map>()
              .map((item) => VirtualClassroomSession.fromJson(
                  Map<String, dynamic>.from(item)))
              .toList()
          : const [],
    );
  }
}

class VirtualClassroomCatalog {
  const VirtualClassroomCatalog(
      {required this.classRooms,
      required this.subjects,
      required this.teachers,
      required this.assignments});
  final List<Map<String, dynamic>> classRooms;
  final List<Map<String, dynamic>> subjects;
  final List<Map<String, dynamic>> teachers;
  final List<Map<String, dynamic>> assignments;

  factory VirtualClassroomCatalog.fromJson(Map<String, dynamic> json) =>
      VirtualClassroomCatalog(
        classRooms: _rows(json['classRooms']),
        subjects: _rows(json['subjects']),
        teachers: _rows(json['teachers']),
        assignments: _rows(json['assignments']),
      );
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};
List<Map<String, dynamic>> _rows(dynamic value) => value is List
    ? value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList()
    : const [];
String _text(dynamic value, {String fallback = ''}) =>
    value?.toString() ?? fallback;
int _number(dynamic value, {int fallback = 0}) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? fallback;
