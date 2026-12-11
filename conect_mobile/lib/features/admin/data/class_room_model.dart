class ClassRoomModel {
  final String id;
  final String name;
  final String section;
  final String academicYear;
  final int? capacity;
  final String? classTeacherId;

  ClassRoomModel({
    required this.id,
    required this.name,
    required this.section,
    required this.academicYear,
    this.capacity,
    this.classTeacherId,
  });

  factory ClassRoomModel.fromJson(Map<String, dynamic> j) => ClassRoomModel(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        section: j['section']?.toString() ?? '',
        academicYear: j['academicYear']?.toString() ?? '',
        capacity: (j['capacity'] as num?)?.toInt(),
        classTeacherId: j['classTeacherId']?.toString(),
      );

  String get label => '$name-$section';
}
