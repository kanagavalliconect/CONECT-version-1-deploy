class ClassRoomModel {
  final String id;
  final String name;
  final String section;
  final String academicYear;
  final int? capacity;
  final String? classTeacherId;
  final int studentCount;

  ClassRoomModel({
    required this.id,
    required this.name,
    required this.section,
    required this.academicYear,
    this.capacity,
    this.classTeacherId,
    this.studentCount = 0,
  });

  factory ClassRoomModel.fromJson(Map<String, dynamic> j) {
    final count = j['_count'] as Map<String, dynamic>? ?? {};

    return ClassRoomModel(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      section: j['section']?.toString() ?? '',
      academicYear: j['academicYear']?.toString() ?? '',
      capacity: (j['capacity'] as num?)?.toInt(),
      classTeacherId: j['classTeacherId']?.toString(),
      studentCount: (count['students'] as num?)?.toInt() ?? 0,
    );
  }

  String get label => '$name - $section';
}
