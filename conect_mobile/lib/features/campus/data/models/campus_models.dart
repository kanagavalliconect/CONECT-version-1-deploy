// ============================================
// Conect — Campus Data Models
// Used by CampusRepository, providers, and UI screens
// ============================================

class FeeModel {
  final String id;
  final int amount; // stored in paise/cents
  final DateTime dueDate;
  final DateTime? paidAt;
  final String status; // pending | paid | overdue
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
        id: (json['id'] ?? '') as String,
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        dueDate: DateTime.parse(json['dueDate'] as String),
        paidAt: json['paidAt'] != null
            ? DateTime.parse(json['paidAt'] as String)
            : null,
        status: (json['status'] ?? 'ABSENT').toString().toLowerCase(),
        description: (json['title'] ?? json['description'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'dueDate': dueDate.toIso8601String(),
        'paidAt': paidAt?.toIso8601String(),
        'status': status,
        'description': description,
      };

  bool get isPending => status == 'pending';
  bool get isOverdue => status == 'overdue';
  bool get isPaid => status == 'paid';
}

class AttendanceRecord {
  final DateTime date;
  final String status; // present | absent | late | leave

  AttendanceRecord({required this.date, required this.status});

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        date: DateTime.parse(json['date'] as String),
        status: (json['status'] ?? 'absent') as String,
      );

  bool get isPresent => status == 'present';
  bool get isAbsent => status == 'absent';
  bool get isLate => status == 'late';
  bool get isLeave => status == 'leave';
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
        id: (json['id'] ?? '') as String,
        subject: (json['subject'] ?? '') as String,
        title: (json['title'] ?? '') as String,
        description: (json['description'] ?? '') as String,
        dueDate: DateTime.parse(json['dueDate'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'title': title,
        'description': description,
        'dueDate': dueDate.toIso8601String(),
      };

  int get daysLeft => dueDate.difference(DateTime.now()).inDays;
  bool get isUrgent => daysLeft <= 1;
}
