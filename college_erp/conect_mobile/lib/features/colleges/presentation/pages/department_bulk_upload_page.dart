import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/csv_download.dart';
import '../../../../core/utils/xlsx_to_csv.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/college_academic_api.dart';

/// Bulk import departments via CSV/XLSX template.
/// Downloads a template, admin fills name/code/description, then uploads.
/// Calls POST /colleges/:id/departments/bulk with parsed rows.
class DepartmentBulkUploadPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const DepartmentBulkUploadPage({super.key, this.collegeId});

  @override
  ConsumerState<DepartmentBulkUploadPage> createState() =>
      _DepartmentBulkUploadPageState();
}

class _DepartmentBulkUploadPageState
    extends ConsumerState<DepartmentBulkUploadPage> {
  final _api = CollegeAcademicApi.instance;

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  Uint8List? _fileBytes;
  String _fileName = '';
  Map<String, dynamic>? _result;
  bool _loading = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx'],
        withData: true);
    if (res == null || res.files.isEmpty) return;
    final f = res.files.single;
    setState(() {
      _fileBytes = f.bytes;
      _fileName = f.name;
      _result = null;
    });
  }

  Future<void> _downloadTemplate() async {
    try {
      await downloadCsv(
          'departments_bulk_template.csv', kDepartmentImportTemplateCsv);
      if (!mounted) return;
      _snack('Template ready — save it with Share, then fill it in Excel');
    } catch (e) {
      if (!mounted) return;
      _snack('Could not download template: $e');
    }
  }

  List<Map<String, dynamic>> _parseCsv(Uint8List bytes) {
    final text = utf8.decode(bytes);
    final lines = LineSplitter.split(text).where((l) => l.trim().isNotEmpty);
    final rows = lines.toList();
    if (rows.isEmpty) return [];
    final header = rows.first.split(',').map((c) => c.trim().toLowerCase()).toList();
    final nameIdx = header.indexOf('name');
    final codeIdx = header.indexOf('code');
    final descIdx = header.indexOf('description');
    final out = <Map<String, dynamic>>[];
    for (int i = 1; i < rows.length; i++) {
      final cols = rows[i].split(',');
      if (nameIdx < 0 || cols.length <= nameIdx) continue;
      final name = cols[nameIdx].trim();
      if (name.isEmpty) continue;
      out.add({
        'name': name,
        'code': codeIdx >= 0 && cols.length > codeIdx ? cols[codeIdx].trim() : '',
        'description':
            descIdx >= 0 && cols.length > descIdx ? cols[descIdx].trim() : '',
      });
    }
    return out;
  }

  Future<void> _run({required bool dryRun}) async {
    if (_fileBytes == null) {
      _snack('Please upload a CSV or Excel file first');
      return;
    }
    setState(() => _busy = true);
    try {
      var bytes = _fileBytes!;
      var fname = _fileName;
      if (fname.toLowerCase().endsWith('.xlsx')) {
        bytes = Uint8List.fromList(utf8.encode(xlsxBytesToCsv(bytes)));
        fname = fname.replaceFirst(RegExp(r'\.xlsx$', caseSensitive: false), '.csv');
      }
      final rows = _parseCsv(bytes);
      if (rows.isEmpty) {
        _snack('No valid department rows found in file');
        return;
      }
      final cid = _college;
      if (cid.isEmpty) {
        _snack('No college linked');
        return;
      }
      final res = await _api.bulkImportDepartments(
        collegeId: cid,
        rows: rows,
      );
      if (mounted) setState(() => _result = res);
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Bulk Add Departments',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Download the department template, fill name/code/description, then upload CSV or Excel.',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _downloadTemplate,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Download Template'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _fileBox(),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_busy || _fileBytes == null)
                          ? null
                          : () => _run(dryRun: true),
                      icon: const Icon(Icons.fact_check_rounded, size: 18),
                      label: const Text('Validate'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: (_busy || _fileBytes == null)
                          ? null
                          : () => _run(dryRun: false),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.textOnPrimary,
                      ),
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: const Text('Import'),
                    ),
                  ),
                ],
              ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primary)),
              ],
              if (_result != null) ...[
                const SizedBox(height: 20),
                _resultCard(_result!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _fileBox() {
    return InkWell(
      onTap: _pickFile,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.upload_file_rounded,
                color: AppColors.primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  _fileBytes == null ? 'Tap to choose a CSV or Excel file' : _fileName,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          _fileBytes == null ? FontWeight.w500 : FontWeight.w700,
                      color: _fileBytes == null
                          ? AppColors.textMuted
                          : AppColors.textPrimary)),
            ),
            if (_fileBytes != null)
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() {
                  _fileBytes = null;
                  _fileName = '';
                  _result = null;
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _resultCard(Map<String, dynamic> r) {
    final summary = (r['summary'] as Map?)?.cast<String, dynamic>() ?? {};
    final rows = (r['rows'] as List?) ?? [];
    final dryRun = r['dryRun'] == true;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(dryRun ? 'VALIDATION PREVIEW' : 'IMPORT RESULT',
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.6)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _stat('Total', summary['total']),
              _stat('Created', summary['created']),
              _stat('Updated', summary['updated']),
              _stat('Skipped', summary['skipped']),
              _stat('Failed', summary['failed'], AppColors.danger),
            ],
          ),
          const SizedBox(height: 12),
          ...rows.map((row) {
            final m = (row as Map).cast<String, dynamic>();
            final status = m['status']?.toString() ?? '';
            final color = status == 'ERROR'
                ? AppColors.danger
                : (status == 'SKIPPED' ? AppColors.warning : AppColors.success);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(top: 5),
                      decoration:
                          BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Row ${m['row']}: ${m['name'] ?? ''} (${m['code'] ?? ''}) — $status'
                      '${(m['message'] ?? '').toString().isNotEmpty ? ' · ${m['message']}' : ''}',
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _stat(String label, dynamic value, [Color? color]) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (color ?? AppColors.accent).withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text('$label: ${value ?? 0}',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color ?? AppColors.accent)),
    );
  }
}

const kDepartmentImportTemplateCsv =
    'name,code,description\n'
    'Computer Science,CSE,Department of Computer Science and Engineering\n'
    'Mechanical Engineering,ME,Department of Mechanical Engineering\n'
    'Electronics and Communication,ECE,Department of Electronics and Communication Engineering\n';
