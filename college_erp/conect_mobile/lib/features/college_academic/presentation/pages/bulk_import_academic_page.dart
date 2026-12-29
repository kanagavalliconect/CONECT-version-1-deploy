import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/csv_download.dart';
import '../../data/repositories/college_academic_repository.dart';

enum BulkEntity { departments, courses }

/// Reusable, industry-standard bulk import for Departments & Courses.
/// Paste CSV or pick a .csv file, preview the parsed row count, import, and
/// see a per-row report (created / updated / failed + reasons).
class BulkImportAcademicPage extends StatefulWidget {
  final String collegeId;
  final BulkEntity entity;

  const BulkImportAcademicPage({
    super.key,
    required this.collegeId,
    required this.entity,
  });

  @override
  State<BulkImportAcademicPage> createState() =>
      _BulkImportAcademicPageState();
}

class _BulkImportAcademicPageState extends State<BulkImportAcademicPage> {
  final _repo = CollegeAcademicRepository.instance;
  final _csvCtrl = TextEditingController();
  bool _busy = false;
  Map<String, dynamic>? _report;
  String? _error;

  static const _bg = Color(0xFFF7F4F5);
  static const _ink = Color(0xFF1F1A1D);
  static const _green = Color(0xFF0E9F6E);

  bool get _isDept => widget.entity == BulkEntity.departments;

  String get _template => _isDept
      ? 'name,code,description\n'
          'Computer Science,CS,Science department\n'
          'Commerce,COM,Commerce department\n'
      : 'departmentId,name,code,category,durationYears,totalSemesters\n'
          '<deptId>,B.Tech CSE,BTCSE,UG,4,8\n'
          '<deptId>,B.Com,BCOM,UG,3,6\n';

  List<Map<String, dynamic>> _parseCsv(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length < 2) return [];
    final headers = lines.first.split(',').map((h) => h.trim()).toList();
    final rows = <Map<String, dynamic>>[];
    for (var i = 1; i < lines.length; i++) {
      final cols = lines[i].split(',');
      final row = <String, dynamic>{};
      for (var h = 0; h < headers.length; h++) {
        final val = (h < cols.length) ? cols[h].trim() : '';
        row[headers[h]] = val;
      }
      rows.add(row);
    }
    return rows;
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    String content;
    if (f.bytes != null) {
      content = String.fromCharCodes(f.bytes!);
    } else if (f.path != null) {
      content = await File(f.path!).readAsString();
    } else {
      return;
    }
    setState(() => _csvCtrl.text = content);
  }

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
      _report = null;
    });
    try {
      final rows = _parseCsv(_csvCtrl.text);
      if (rows.isEmpty) {
        throw Exception('No rows found. Paste CSV or pick a file first.');
      }
      final res = _isDept
          ? await _repo.bulkImportDepartments(widget.collegeId, rows)
          : await _repo.bulkImportCourses(widget.collegeId, rows);
      if (mounted) setState(() => _report = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rowCount = _parseCsv(_csvCtrl.text).length;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: Text(_isDept ? 'Bulk Import Departments' : 'Bulk Import Courses'),
      ),
      body: SafeArea(
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Template',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: _ink)),
                  const SizedBox(height: 8),
                  SelectableText(_template,
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 12, color: _ink)),
                  const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                                ClipboardData(text: _template));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Template copied')),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Copy template'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                          try {
                            await downloadCsv(
                              _isDept
                                  ? 'departments_bulk_template.csv'
                                  : 'courses_bulk_template.csv',
                              _template,
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Template ready — save it with Share'),
                              ),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Could not download template: $e'),
                              ),
                            );
                          }
                        },
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Download'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('CSV data',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: _ink)),
                      TextButton.icon(
                        onPressed: _pickFile,
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: const Text('Pick .csv'),
                      ),
                    ],
                  ),
                  TextField(
                    controller: _csvCtrl,
                    minLines: 6,
                    maxLines: 12,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12, color: _ink),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Paste CSV here...',
                    ),
                    onChanged: (_) => setState(() => _report = null),
                  ),
                  const SizedBox(height: 8),
                  Text('$rowCount row(s) detected',
                      style: const TextStyle(color: Colors.black54)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFDE8E8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFFD64545))),
            ),
          if (_report != null) _buildReport(_report!),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: _green,
                padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: _busy ? null : _import,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.cloud_upload),
            label: Text(_busy ? 'Importing...' : 'Import'),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildReport(Map<String, dynamic> r) {
    final created = r['created'] ?? 0;
    final updated = r['updated'] ?? 0;
    final failed = r['failed'] ?? 0;
    final errors = (r['errors'] as List?) ?? [];
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Import report',
                style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _chip('Created: $created', _green),
                _chip('Updated: $updated', AppColors.primary),
                _chip('Failed: $failed', const Color(0xFFD64545)),
              ],
            ),
            if (errors.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...errors.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                        'Row ${e['row']}: ${e['reason']}',
                        style: const TextStyle(
                            color: Color(0xFFD64545), fontSize: 13)),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w600, fontSize: 13)),
      );

  @override
  void dispose() {
    _csvCtrl.dispose();
    super.dispose();
  }
}