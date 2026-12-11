import 'package:flutter_riverpod/flutter_riverpod.dart';

// Mock data for Fee Collection Report
final feeCollectionMockProvider = Provider<List<Map<String, dynamic>>>((ref) {
  return [
    {'receiptNo': 'RCP-001', 'date': '01-11-2026', 'studentName': 'Karthik Balaji', 'rollNo': 'CS22023', 'dept': 'CSE', 'course': 'B.Sc CS', 'feeType': 'Tuition', 'mode': 'UPI', 'amount': 15000.0},
    {'receiptNo': 'RCP-002', 'date': '03-11-2026', 'studentName': 'Priya Sharma', 'rollNo': 'AG22010', 'dept': 'Agri', 'course': 'B.Sc Agri', 'feeType': 'Hostel', 'mode': 'Cash', 'amount': 8500.0},
    {'receiptNo': 'RCP-003', 'date': '05-11-2026', 'studentName': 'Rahul Kumar', 'rollNo': 'ME22015', 'dept': 'Mech', 'course': 'B.E Mech', 'feeType': 'Exam', 'mode': 'Card', 'amount': 3200.0},
    {'receiptNo': 'RCP-004', 'date': '10-11-2026', 'studentName': 'Anitha R', 'rollNo': 'CS22045', 'dept': 'CSE', 'course': 'B.Sc CS', 'feeType': 'Library', 'mode': 'UPI', 'amount': 1200.0},
    {'receiptNo': 'RCP-005', 'date': '15-11-2026', 'studentName': 'Vijay M', 'rollNo': 'AG22020', 'dept': 'Agri', 'course': 'B.Sc Agri', 'feeType': 'Tuition', 'mode': 'Online', 'amount': 15000.0},
  ];
});