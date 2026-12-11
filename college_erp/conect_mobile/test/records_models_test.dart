import 'package:flutter_test/flutter_test.dart';
import 'package:conect_mobile/features/records/data/records_models.dart';

void main() {
  group('records models', () {
    test('FeeHead parses json with defaults', () {
      final h = FeeHead.fromJson({'id': '1', 'name': 'Tuition', 'code': 'TUITION'});
      expect(h.id, '1');
      expect(h.name, 'Tuition');
      expect(h.recurring, isTrue);
      expect(h.isActive, isTrue);
    });

    test('Scholarship parses amount', () {
      final s = Scholarship.fromJson(
          {'id': '1', 'name': 'Merit', 'type': 'MERIT', 'amount': 5000});
      expect(s.amount, 5000.0);
      expect(s.type, 'MERIT');
    });

    test('ResultSummary parses nullable sgpa/cgpa', () {
      final r = ResultSummary.fromJson(
          {'academicYear': '2026-2027', 'semester': 1, 'sgpa': 8.5, 'cgpa': 8.5});
      expect(r.semester, 1);
      expect(r.sgpa, 8.5);
      final empty = ResultSummary.fromJson({'academicYear': '2026-2027', 'semester': 2});
      expect(empty.sgpa, isNull);
      expect(empty.cgpa, isNull);
    });

    test('Transcript parses nested results and final cgpa', () {
      final t = Transcript.fromJson({
        'student': {'name': 'jhon', 'studentId': '3004', 'course': 'BSc'},
        'results': [
          {'academicYear': '2026-2027', 'semester': 1, 'sgpa': 8.1, 'cgpa': 8.0},
        ],
        'cgpa': 8.0,
      });
      expect(t.name, 'jhon');
      expect(t.studentCode, '3004');
      expect(t.results.length, 1);
      expect(t.cgpa, 8.0);
    });

    test('ClinicalAssessment parses score and grade', () {
      final a = ClinicalAssessment.fromJson(
          {'id': '1', 'rotationId': 'r1', 'score': 42, 'maxScore': 50, 'grade': '84%'});
      expect(a.rotationId, 'r1');
      expect(a.score, 42.0);
      expect(a.grade, '84%');
    });

    test('ClinicalRotation parses dates', () {
      final r = ClinicalRotation.fromJson({
        'id': '1',
        'studentId': 's1',
        'department': 'General Medicine',
        'startDate': '2026-12-01T00:00:00.000Z',
        'endDate': '2026-12-31T00:00:00.000Z',
        'status': 'ACTIVE',
      });
      expect(r.department, 'General Medicine');
      expect(r.startDate.year, 2026);
      expect(r.status, 'ACTIVE');
    });
  });
}