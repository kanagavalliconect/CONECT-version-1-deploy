import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_schedule_provider.dart';

class AdmissionExamScheduleScreen extends ConsumerStatefulWidget {
  final String applicationId;

  const AdmissionExamScheduleScreen({
    super.key,
    required this.applicationId,
  });

  @override
  ConsumerState<AdmissionExamScheduleScreen> createState() =>
      _AdmissionExamScheduleScreenState();
}

class _AdmissionExamScheduleScreenState
    extends ConsumerState<AdmissionExamScheduleScreen> {
  final _nameController = TextEditingController();
  final _durationController = TextEditingController(text: '60');
  final _venueController = TextEditingController();
  final _meetingController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _maxMarksController = TextEditingController(text: '100');
  final _passMarksController = TextEditingController();

  DateTime _scheduledAt = DateTime.now().add(
    const Duration(days: 1),
  );

  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    _venueController.dispose();
    _meetingController.dispose();
    _instructionsController.dispose();
    _maxMarksController.dispose();
    _passMarksController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(
        const Duration(days: 730),
      ),
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );

    if (time == null) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    final examName = _nameController.text.trim();
    final duration = int.tryParse(_durationController.text.trim());
    final maxMarks = double.tryParse(_maxMarksController.text.trim());
    final passMarksText = _passMarksController.text.trim();
    final passMarks = passMarksText.isEmpty
        ? null
        : double.tryParse(passMarksText);

    if (examName.isEmpty) {
      _message('Enter an examination name');
      return;
    }

    if (duration == null || duration <= 0) {
      _message('Enter a valid examination duration');
      return;
    }

    if (maxMarks == null || maxMarks <= 0) {
      _message('Enter valid maximum marks');
      return;
    }

    if (passMarksText.isNotEmpty &&
        (passMarks == null || passMarks < 0 || passMarks > maxMarks)) {
      _message('Enter valid pass marks');
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(admissionScheduleApiProvider).scheduleExam(
            applicationId: widget.applicationId,
            examName: examName,
            scheduledAt: _scheduledAt,
            durationMinutes: duration,
            venue: _venueController.text.trim(),
            meetingLink: _meetingController.text.trim(),
            instructions: _instructionsController.text.trim(),
            maxMarks: maxMarks,
            passMarks: passMarks,
          );

      ref.invalidate(
        applicationExamsProvider(widget.applicationId),
      );

      if (!mounted) return;

      _message('Examination scheduled successfully');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _message('Unable to schedule examination: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Schedule Entrance Exam'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Examination Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickDateTime,
            icon: const Icon(Icons.calendar_month),
            label: Text(
              'Schedule: ${_scheduledAt.day}/'
              '${_scheduledAt.month}/${_scheduledAt.year} '
              '${TimeOfDay.fromDateTime(_scheduledAt).format(context)}',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Duration (minutes)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _venueController,
            decoration: const InputDecoration(
              labelText: 'Venue',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _meetingController,
            decoration: const InputDecoration(
              labelText: 'Online Meeting Link',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _maxMarksController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: const InputDecoration(
              labelText: 'Maximum Marks',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passMarksController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: const InputDecoration(
              labelText: 'Pass Marks (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _instructionsController,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Instructions',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving ? 'Scheduling...' : 'Schedule Examination',
              ),
            ),
          ),
        ],
      ),
    );
  }
}