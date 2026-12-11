class EventModel {
  final String id;
  final String title;
  final String description;
  final String location;
  final DateTime startAt;
  final DateTime endAt;
  final String schoolName;

  EventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.startAt,
    required this.endAt,
    this.schoolName = '',
  });

  factory EventModel.fromJson(Map<String, dynamic> json) => EventModel(
        id: json['id'] ?? '',
        title: json['title'] ?? '',
        description: json['description'] ?? '',
        location: json['location'] ?? '',
        startAt: DateTime.parse(json['startAt']),
        endAt: DateTime.parse(json['endAt']),
        schoolName: json['schoolName']?.toString() ?? '',
      );
}
