class TimetableConfigModel {
  final int periodsPerDay;
  final int periodDuration;
  final String startTime;
  final bool showBreaks;
  final List<String> workingDays;
  final bool isDefault;

  TimetableConfigModel({
    required this.periodsPerDay,
    required this.periodDuration,
    required this.startTime,
    required this.showBreaks,
    required this.workingDays,
    this.isDefault = true,
  });

  factory TimetableConfigModel.fromJson(Map<String, dynamic> json) {
    return TimetableConfigModel(
      periodsPerDay: (json['periodsPerDay'] as num?)?.toInt() ?? 7,
      periodDuration: (json['periodDuration'] as num?)?.toInt() ?? 50,
      startTime: json['startTime']?.toString() ?? '09:00',
      showBreaks: json['showBreaks'] == true,
      workingDays: (json['workingDays'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
      isDefault: json['isDefault'] == true,
    );
  }
}

class TimetableSubjectModel {
  final String subjectId;
  final String name;
  final String code;
  final String? staffId;
  final String? staffName;
  final bool hasTeacher;

  TimetableSubjectModel({
    required this.subjectId,
    required this.name,
    required this.code,
    this.staffId,
    this.staffName,
    this.hasTeacher = false,
  });

  factory TimetableSubjectModel.fromJson(Map<String, dynamic> json) {
    return TimetableSubjectModel(
      subjectId: json['subjectId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      staffId: json['staffId']?.toString(),
      staffName: json['staffName']?.toString(),
      hasTeacher: json['hasTeacher'] == true,
    );
  }
}

class TimetableEntryModel {
  final String? id;
  final String dayOfWeek;
  final int period;
  final String subjectId;
  final String? subjectName;
  final String? subjectCode;
  final String? staffId;
  final String? staffName;
  final String? room;

  TimetableEntryModel({
    this.id,
    required this.dayOfWeek,
    required this.period,
    required this.subjectId,
    this.subjectName,
    this.subjectCode,
    this.staffId,
    this.staffName,
    this.room,
  });

  factory TimetableEntryModel.fromJson(Map<String, dynamic> json) {
    return TimetableEntryModel(
      id: json['id']?.toString(),
      dayOfWeek: json['dayOfWeek']?.toString() ?? '',
      period: (json['period'] as num?)?.toInt() ?? 1,
      subjectId: json['subjectId']?.toString() ?? '',
      subjectName: json['subjectName']?.toString(),
      subjectCode: json['subjectCode']?.toString(),
      staffId: json['staffId']?.toString(),
      staffName: json['staffName']?.toString(),
      room: json['room']?.toString(),
    );
  }
}