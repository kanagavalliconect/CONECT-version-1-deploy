import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/services.dart';

import '../../data/fees_repository.dart';

/// Bulk assign a fee to many students from pasted/uploaded CSV.
/// Columns: studentId, amount, discount(optional)
class BulkAssignFeesPage extends StatefulWidget {
  final String? collegeId;
  final String? academicYear;
  const BulkAssignFeesPage({super.key, this.collegeId, this.academicYear});

  @override
  State<BulkAssignFeesPage> createState() => _BulkAssignFeesPageState();
}

class _BulkAssignFeesPageState extends State<BulkAssignFeesPage> {
  final _repo = FeesRepository();
  final _csv = TextEditingController();
  final _year = TextEditingController();
  final _semester = TextEditingController(text: '1');
  final _due = TextEditingController();

  String _feeType = 'TUITION';
  bool _busy = false;
  Map<String, dynamic>? _report;
  String? _error;

  static const _primary = AppColors.primary;
  static const _bg = Color(0xFFFAF9FC);
  static const _ink = Color(0xFF1F1420);
  static const _green = Color(0xFF16834A);
  static const _red = Color(0xFFD64545);

  static const _feeTypes = [
    'TUITION',
    'HOSTEL',
    'LIBRARY',
    'EXAM',
    'TRANSPORT',
    'CAUTION',
    'OTHER',
  ];

  @override
  void initState() {
    super.initState();
    _year.text = widget.academicYear ?? '';
  }

  List<Map<String, dynamic>> _parse() {
    final lines = _csv.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final rows = <Map<String, dynamic>>[];
    for (final line in lines) {
      final c = line.split(',');
      if (c.length < 2) continue;
      rows.add({
        'studentId': c[0].trim(),
        'amount': int.tryParse(c[1].trim()) ?? 0,
        if (c.length > 2 && c[2].trim().isNotEmpty)
          'discount': int.tryParse(c[2].trim()) ?? 0,
      });
    }
    return rows;
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _report = null;
    });
    try {
      final rows = _parse();
      if (rows.isEmpty) throw Exception('No rows. Use: studentId,amount,discount');
      final res = await _repo.bulkAssign(
        collegeId: widget.collegeId!,
        feeType: _feeType,
        academicYear: _year.text.trim(),
        semester: int.tryParse(_semester.text) ?? 1,
        dueDate: _due.text.trim(),
        rows: rows,
      );
      if (mounted) setState(() => _report = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Bulk Assign Fees'),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
          ),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _feeType,
                  decoration: const InputDecoration(
                      labelText: 'Fee type', border: OutlineInputBorder()),
                  items: _feeTypes
                      .map((t) =>
                          DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setState(() => _feeType = v!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _semester,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Semester', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _year,
                  decoration: const InputDecoration(
                      labelText: 'Academic year (e.g. 2026-2027)',
                      border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _due,
                  decoration: const InputDecoration(
                      labelText: 'Due date (YYYY-MM-DD)',
                      border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('CSV rows  (studentId, amount, discount?)',
              style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 6),
          TextField(
            controller: _csv,
            minLines: 6,
            maxLines: 12,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'STU001, 1000, 100\nSTU002, 1000',
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(
                    text: 'STU001,1000,100\nSTU002,1000\n'));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Sample copied')),
                  );
                }
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy sample'),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!,
                  style: const TextStyle(color: _red)),
            ),
          if (_report != null) _reportCard(_report!),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: _primary,
                padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: _busy ? null : _submit,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.cloud_upload),
            label: Text(_busy ? 'Assigning...' : 'Assign'),
          ),
        ],
      ),
      ),
    );
  }

  Widget _reportCard(Map<String, dynamic> r) {
    final errors = (r['errors'] as List?) ?? [];
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Result',
                style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 6),
            Text(
                'Created: ${r['created'] ?? 0}   Updated: ${r['updated'] ?? 0}   Failed: ${r['failed'] ?? 0}',
                style: const TextStyle(color: _ink)),
            if (errors.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...errors.map((e) => Text('Row ${e['row']}: ${e['reason']}',
                  style: const TextStyle(color: _red, fontSize: 13))),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _csv.dispose();
    _year.dispose();
    _semester.dispose();
    _due.dispose();
    super.dispose();
  }
}
