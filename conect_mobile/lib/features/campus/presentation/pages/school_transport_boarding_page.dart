import 'package:flutter/material.dart';

import '../../data/models/school_transport_boarding.dart';

/// Manual confirmation of transport events for an assigned trip.
class SchoolTransportBoardingPage extends StatefulWidget {
  const SchoolTransportBoardingPage({
    super.key,
    required this.students,
    required this.event,
    required this.onRecord,
  });

  final List<SchoolTransportBoardingStudent> students;
  final String event;
  final Future<List<SchoolTransportBoardingStudent>> Function(
      String assignmentId, String event) onRecord;

  @override
  State<SchoolTransportBoardingPage> createState() =>
      _SchoolTransportBoardingPageState();
}

class _SchoolTransportBoardingPageState
    extends State<SchoolTransportBoardingPage> {
  late List<SchoolTransportBoardingStudent> students = widget.students;
  String query = '';
  String? saving;

  String get title => switch (widget.event) {
        'BOARDED' => 'Student boarding',
        'REACHED_SCHOOL' => 'School arrival',
        'DROPPED_OFF' => 'Student drop-off',
        _ => 'Transport attendance',
      };

  Future<void> _confirm(SchoolTransportBoardingStudent student) async {
    if (saving != null) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(title),
              content: Text('Confirm ${student.name} for ${student.stopName}?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Confirm'))
              ],
            ));
    if (confirmed != true || !mounted) return;
    setState(() => saving = student.assignmentId);
    try {
      final result = await widget.onRecord(student.assignmentId, widget.event);
      if (mounted) setState(() => students = result);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not record attendance. Please retry.')),
        );
    } finally {
      if (mounted) setState(() => saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = students
        .where((s) => '${s.name} ${s.stopName}'
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          title: Text(title)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search students or stops',
              border: OutlineInputBorder(),
            )),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No students to display.')),
        for (final student in filtered)
          Card(
              child: ListTile(
            leading: Icon(
                student.events.contains(widget.event)
                    ? Icons.check_circle
                    : Icons.person_outline,
                color: student.events.contains(widget.event)
                    ? Colors.green
                    : const Color(0xFF0F172A)),
            title: Text(student.name),
            subtitle: Text(student.stopName),
            trailing: student.events.contains(widget.event)
                ? const Text('Confirmed')
                : TextButton(
                    onPressed: saving == null &&
                            (widget.event == 'BOARDED' ||
                                student.events.contains('BOARDED'))
                        ? () => _confirm(student)
                        : null,
                    child: saving == student.assignmentId
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Confirm'),
                  ),
          )),
      ]),
    );
  }
}
