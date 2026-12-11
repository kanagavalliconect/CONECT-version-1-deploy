class AdmissionSeatModel {
  final String id;
  final String academicYear;
  final String className;
  final String? section;
  final int capacity;
  final int reservedCount;

  const AdmissionSeatModel({
    required this.id,
    required this.academicYear,
    required this.className,
    this.section,
    required this.capacity,
    required this.reservedCount,
  });

  int get availableSeats {
    final available = capacity - reservedCount;
    return available < 0 ? 0 : available;
  }

  factory AdmissionSeatModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionSeatModel(
      id: json['id']?.toString() ?? '',
      academicYear: json['academicYear']?.toString() ?? '',
      className: json['className']?.toString() ?? '',
      section: json['section']?.toString(),
      capacity: _int(json['capacity']),
      reservedCount: _int(json['reservedCount']),
    );
  }

  static int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}