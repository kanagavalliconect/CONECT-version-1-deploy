import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_exam_model.dart';
import '../providers/admission_schedule_provider.dart';

class AdmissionExamMarksScreen extends ConsumerStatefulWidget {
  final AdmissionExamModel exam;

  const AdmissionExamMarksScreen({
    super.key,
    required this.exam,
  });

  @override
  ConsumerState<AdmissionExamMarksScreen> createState() =>
      _AdmissionExamMarksScreenState();
}

class _AdmissionExamMarksScreenState
    extends ConsumerState<AdmissionExamMarksScreen> {
  late final TextEditingController _marksController;
  late final TextEditingController _remarksController;

  bool _saving = false;

  @override
  void initState() {
    super.initState();

    _marksController = TextEditingController(
      text: widget.exam.marks?.toString() ?? '',
    );

    _remarksController = TextEditingController(
      text: widget.exam.remarks ?? '',
    );
  }

  @override
  void dispose() {
    _marksController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _saveMarks() async {
    final marks = double.tryParse(_marksController.text.trim());

    if (marks == null ||
        marks < 0 ||
        marks > widget.exam.maxMarks) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Marks must be between 0 and ${widget.exam.maxMarks}',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(admissionScheduleApiProvider).submitExamMarks(
            examId: widget.exam.id,
            marks: marks,
            remarks: _remarksController.text.trim(),
          );

      ref.invalidate(teacherAdmissionExamsProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Examination marks submitted'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to submit marks: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final exam = widget.exam;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit Exam Marks'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            exam.examName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text('Application: ${exam.applicationId}'),
          Text('Maximum marks: ${exam.maxMarks}'),
          if (exam.passMarks != null)
            Text('Pass marks: ${exam.passMarks}'),
          const SizedBox(height: 24),
          TextField(
            controller: _marksController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: const InputDecoration(
              labelText: 'Obtained Marks',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _remarksController,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Remarks',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _saveMarks,
            child: Text(
              _saving ? 'Submitting...' : 'Submit Marks',
            ),
          ),
        ],
      ),
    );
  }
}