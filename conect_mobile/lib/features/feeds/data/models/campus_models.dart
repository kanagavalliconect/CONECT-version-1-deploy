class FeeModel {
  final String id;
  final int amount;
  final DateTime dueDate;
  final DateTime? paidAt;
  final String status;
  final String description;

  FeeModel({
    required this.id,
    required this.amount,
    required this.dueDate,
    this.paidAt,
    required this.status,
    required this.description,
  });

  factory FeeModel.fromJson(Map<String, dynamic> json) => FeeModel(
        id: json['id'] ?? '',
        amount: json['amount'] ?? 0,
        dueDate: DateTime.parse(json['dueDate']),
        paidAt: json['paidAt'] != null ? DateTime.parse(json['paidAt']) : null,
        status: json['status'] ?? 'pending',
        description: json['description'] ?? '',
      );
}

class AttendanceRecord {
  final DateTime date;
  final String status;

  AttendanceRecord({required this.date, required this.status});

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        date: DateTime.parse(json['date']),
        status: json['status'] ?? 'absent',
      );
}

class HomeworkModel {
  final String id;
  final String subject;
  final String title;
  final String description;
  final DateTime dueDate;

  HomeworkModel({
    required this.id,
    required this.subject,
    required this.title,
    required this.description,
    required this.dueDate,
  });

  factory HomeworkModel.fromJson(Map<String, dynamic> json) => HomeworkModel(
        id: json['id'] ?? '',
        subject: json['subject'] ?? '',
        title: json['title'] ?? '',
        description: json['description'] ?? '',
        dueDate: DateTime.parse(json['dueDate']),
      );
}
