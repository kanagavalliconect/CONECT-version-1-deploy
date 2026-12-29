class SchoolTransportBoardingStudent {
  const SchoolTransportBoardingStudent({
    required this.assignmentId,
    required this.name,
    required this.stopName,
    this.events = const {},
  });

  final String assignmentId;
  final String name;
  final String stopName;
  final Set<String> events;

  factory SchoolTransportBoardingStudent.fromJson(Map<String, dynamic> json) =>
      SchoolTransportBoardingStudent(
        assignmentId: json['assignmentId'] as String,
        name: json['name'] as String,
        stopName: json['stopName'] as String,
        events: (json['records'] as List? ?? const [])
            .whereType<Map>()
            .map((r) => r['event'])
            .whereType<String>()
            .toSet(),
      );
}
