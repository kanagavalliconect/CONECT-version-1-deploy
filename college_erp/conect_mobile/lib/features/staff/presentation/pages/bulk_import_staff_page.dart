import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/csv_download.dart';
import '../../../../core/utils/xlsx_to_csv.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/college_academic_api.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../data/repositories/staff_bulk_repository.dart';

class BulkImportStaffPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const BulkImportStaffPage({super.key, this.collegeId});

  @override
  ConsumerState<BulkImportStaffPage> createState() =>
      _BulkImportStaffPageState();
}

class _BulkImportStaffPageState extends ConsumerState<BulkImportStaffPage> {
  final _api = CollegeAcademicApi.instance;

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  List<Department> _departments = [];
  String? _deptId;
  String _duplicate = 'SKIP';

  Uint8List? _fileBytes;
  String _fileName = '';

  Map<String, dynamic>? _result;
  bool _loading = true;
  bool _busy = false;

  bool get _canImport => _fileBytes != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cid = _college;
    if (cid.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final list = await _api.listDepartments(cid);
      if (mounted) {
        setState(() {
          _departments = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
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

  Future<void> _run({required bool dryRun}) async {
    if (!_canImport) {
      _snack('Choose a CSV file');
      return;
    }
    setState(() => _busy = true);
    try {
      var bytes = _fileBytes!;
      var fname = _fileName;
      if (fname.toLowerCase().endsWith('.xlsx')) {
        bytes = toCsvBytes(bytes, fname);
        fname = fname.replaceFirst(RegExp(r'\.xlsx$', caseSensitive: false), '.csv');
      }
      final res = await staffBulkRepositoryProvider.importCsv(
        bytes: bytes,
        filename: fname,
        departmentId: _deptId,
        duplicateStrategy: _duplicate,
        dryRun: dryRun,
        overrideCollegeId: _college.isEmpty ? null : _college,
      );
      if (mounted) setState(() => _result = res);
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadTemplate() async {
    String? deptName;
    if (_deptId != null) {
      for (final d in _departments) {
        if (d.id == _deptId) {
          deptName = d.name;
          break;
        }
      }
    }
    try {
      await downloadCsv(
          'staff_bulk_template.csv', buildStaffTemplateCsv(deptName));
      if (!mounted) return;
      _snack('Template ready — save it with Share, then fill it in Excel');
    } catch (e) {
      if (!mounted) return;
      _snack('Could not download template: $e');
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
        title: const Text('Bulk Add Staff',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.of(context).padding.bottom),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Choose a department (optional), upload a CSV, then validate and import.',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted)),
                  const SizedBox(height: 16),
                  _dropdown(
                    label: 'Department (optional)',
                    value: _deptId,
                    items: _departments
                        .map((d) => MapEntry(d.id, d.name))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _deptId = v;
                      _result = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: _duplicateDropdown()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _downloadTemplate,
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Template'),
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
                          onPressed:
                              (_busy || !_canImport) ? null : () => _run(dryRun: true),
                          icon: const Icon(Icons.fact_check_rounded, size: 18),
                          label: const Text('Validate'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed:
                              (_busy || !_canImport) ? null : () => _run(dryRun: false),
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

  Widget _duplicateDropdown() {
    return DropdownButtonFormField<String>(
      value: _duplicate,
      isExpanded: true,
      decoration: _dec('Duplicates', null),
      items: const [
        DropdownMenuItem(value: 'SKIP', child: Text('Skip')),
        DropdownMenuItem(value: 'UPDATE', child: Text('Update')),
        DropdownMenuItem(value: 'ERROR', child: Text('Error')),
      ],
      onChanged: (v) => setState(() => _duplicate = v ?? 'SKIP'),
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
              _stat('Ready', summary['ready']),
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
                      'Row ${m['row']}: ${m['name'] ?? ''} (${m['employeeId'] ?? ''}) — $status'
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

  Widget _dropdown({
    required String label,
    required String? value,
    required List<MapEntry<String, String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: _dec(label, null),
      items: items
          .map((e) => DropdownMenuItem(
              value: e.key,
              child: Text(e.value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: items.isEmpty ? null : onChanged,
    );
  }

  InputDecoration _dec(String label, String? hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      );
}