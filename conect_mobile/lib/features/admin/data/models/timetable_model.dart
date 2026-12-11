class TimetableModel {
  final String id;
  final String classRoomId;
  final int dayOfWeek;
  final int period;
  final String subject;
  final String? classSubjectId;
  final String? teacherId;
  final String startTime;
  final String endTime;
  final String classLabel;
  final String? room;

  const TimetableModel({
    required this.id,
    required this.classRoomId,
    required this.dayOfWeek,
    required this.period,
    required this.subject,
    this.classSubjectId,
    this.teacherId,
    required this.startTime,
    required this.endTime,
    required this.classLabel,
    this.room,
  });

  factory TimetableModel.fromJson(Map<String, dynamic> json) {
    final classroom = json['classRoom'] as Map<String, dynamic>? ?? {};

    return TimetableModel(
      id: json['id']?.toString() ??
          'draft:${json['dayOfWeek']}:${json['period']}',
      classRoomId: json['classRoomId']?.toString() ?? '',
      dayOfWeek: (json['dayOfWeek'] as num?)?.toInt() ?? 1,
      period: (json['period'] as num?)?.toInt() ?? 1,
      subject: json['subject']?.toString() ?? '',
      classSubjectId: json['classSubjectId']?.toString(),
      teacherId: json['teacherId']?.toString(),
      startTime: json['startTime']?.toString() ?? '',
      endTime: json['endTime']?.toString() ?? '',
      room: json['room']?.toString(),
      classLabel: [
        classroom['name']?.toString() ?? '',
        classroom['section']?.toString() ?? '',
      ].where((value) => value.isNotEmpty).join('-'),
    );
  }

  Map<String, dynamic> toPlanJson() => {
        'id': id,
        'classRoomId': classRoomId,
        'classLabel': classLabel,
        'dayOfWeek': dayOfWeek,
        'period': period,
        'subject': subject,
        if (classSubjectId != null) 'classSubjectId': classSubjectId,
        'teacherId': teacherId,
        'startTime': startTime,
        'endTime': endTime,
        if (room != null && room!.isNotEmpty) 'room': room,
      };
}

class TimetableConfigurationModel {
  final String classRoomId;
  final String academicYear;
  final List<int> workingDays;
  final Map<String, dynamic> configuration;
  final List<TimetableModel> allocations;

  const TimetableConfigurationModel({
    required this.classRoomId,
    required this.academicYear,
    required this.workingDays,
    required this.configuration,
    required this.allocations,
  });

  factory TimetableConfigurationModel.fromJson(Map<String, dynamic> json) {
    final classroom =
        Map<String, dynamic>.from(json['classRoom'] as Map? ?? {});
    final config =
        Map<String, dynamic>.from(json['configuration'] as Map? ?? {});
    final rawAllocations = (json['allocations'] as List?) ?? const [];
    return TimetableConfigurationModel(
      classRoomId: classroom['id']?.toString() ?? '',
      academicYear: classroom['academicYear']?.toString() ?? '',
      workingDays: ((json['workingDays'] as List?) ?? const [])
          .map((value) => (value as num).toInt())
          .toList(),
      configuration: config,
      allocations: rawAllocations.map((value) {
        final allocation = Map<String, dynamic>.from(value as Map);
        allocation.putIfAbsent('classRoomId', () => classroom['id']);
        allocation.putIfAbsent('classLabel',
            () => '${classroom['name'] ?? ''}-${classroom['section'] ?? ''}');
        allocation.putIfAbsent('classRoom', () => classroom);
        return TimetableModel.fromJson(allocation);
      }).toList(),
    );
  }
}
