import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';

class BulkImportTeachersPage extends ConsumerStatefulWidget {
  const BulkImportTeachersPage({super.key});

  @override
  ConsumerState<BulkImportTeachersPage> createState() =>
      _BulkImportTeachersPageState();
}

class _BulkImportTeachersPageState
    extends ConsumerState<BulkImportTeachersPage> {
  int _currentStep = 0;
  Uint8List? _fileBytes;
  String? _fileName;
  List<Map<String, dynamic>> _rows = [];
  bool _importing = false;
  Map<String, dynamic>? _result;

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not read file.')),
          );
        }
        return;
      }
      setState(() {
        _fileBytes = file.bytes;
        _fileName = file.name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File picker error: $e')),
        );
      }
    }
  }

  Future<void> _parseFile() async {
    if (_fileBytes == null || _fileBytes!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an Excel file'),
        ),
      );
      return;
    }

    if (_importing) return;

    setState(() {
      _importing = true;
    });

    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          _fileBytes!,
          filename: _fileName ?? 'teachers.xlsx',
        ),
      });

      // Upload Excel only for preview.
      // This endpoint does NOT save teachers.
      final response = await DioClient.instance.client.post(
        '/admin/bulk-import/teachers/preview',
        data: formData,
      );

      if (!mounted) return;

      if (response.data is! Map) {
        throw Exception('Invalid response received from server');
      }

      final responseData = Map<String, dynamic>.from(
        response.data as Map,
      );

      final rawRows = responseData['rows'];

      if (rawRows is! List) {
        throw Exception('Invalid preview data received from server');
      }

      final parsedRows = rawRows.map((row) {
        return Map<String, dynamic>.from(row as Map);
      }).toList();

      if (parsedRows.isEmpty) {
        throw Exception('No teacher records found in Excel file');
      }

      setState(() {
        _rows = parsedRows;
        _result = null;
        _currentStep = 2;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      final responseData = e.response?.data;

      final message = responseData is Map
          ? responseData['message']?.toString() ?? 'Teacher preview failed'
          : e.message ?? 'Teacher preview failed';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Teacher preview failed: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _importing = false;
        });
      }
    }
  }

  Future<void> _submitImport() async {
    setState(() => _importing = true);
    try {
      final res = await DioClient.instance.client.post(
        '/admin/bulk-import/teachers',
        data: {'rows': _rows},
      );
      setState(() {
        _result = res.data as Map<String, dynamic>;
        _currentStep = 3;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    // ✅ NO inner Scaffold/AppBar — AdminScaffold provides the single top bar
    return ColoredBox(
      color: t.background,
      child: Column(
        children: [
          _buildStepper(t),
          Expanded(
            child: IndexedStack(
              index: _currentStep,
              children: [
                _stepTemplate(t),
                _stepUpload(t),
                _stepPreview(t),
                _stepResult(t),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepper(ThemeTokens t) {
    final steps = ['Template', 'Upload', 'Preview', 'Done'];
    return Container(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: List.generate(steps.length * 2 - 1, (i) {
          if (i.isOdd) {
            return Expanded(
              child: Container(
                height: 2,
                color: i ~/ 2 < _currentStep ? t.primary : t.border,
              ),
            );
          }
          final stepIndex = i ~/ 2;
          final active = stepIndex <= _currentStep;
          return CircleAvatar(
            radius: 14,
            backgroundColor: active ? t.primary : t.surfaceAlt,
            child: Text(
              '${stepIndex + 1}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active ? t.textOnPrimary : t.textMuted,
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _stepTemplate(ThemeTokens t) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AdminSpacing.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.download_rounded, size: 64, color: t.primary),
            const SizedBox(height: AdminSpacing.lg),
            Text('Download Teacher Template',
                textAlign: TextAlign.center, style: AdminText.sectionTitle(t)),
            const SizedBox(height: AdminSpacing.sm),
            Text(
              'Fill in the Excel template with teacher details.',
              textAlign: TextAlign.center,
              style: AdminText.caption(t),
            ),
            const SizedBox(height: AdminSpacing.xxl),
            AdminButton(
              label: 'Continue to Upload',
              icon: Icons.arrow_forward,
              onPressed: () => setState(() => _currentStep = 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepUpload(ThemeTokens t) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AdminSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(Icons.upload_file_rounded, size: 64, color: t.primary),
              const SizedBox(height: AdminSpacing.lg),
              Text('Upload Excel File',
                  textAlign: TextAlign.center,
                  style: AdminText.sectionTitle(t)),
              const SizedBox(height: AdminSpacing.sm),
              Text('Accepted format: .xlsx (Maximum 10 MB)',
                  textAlign: TextAlign.center, style: AdminText.caption(t)),
              const SizedBox(height: AdminSpacing.xxl),
              if (_fileName != null) ...[
                AdminCard(
                  child: Row(
                    children: [
                      Icon(Icons.insert_drive_file, color: t.primary),
                      const SizedBox(width: AdminSpacing.md),
                      Expanded(
                          child: Text(_fileName!, style: AdminText.body(t))),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _fileBytes = null;
                          _fileName = null;
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AdminSpacing.lg),
              ],
              AdminButton(
                label: _fileName == null ? 'Choose File' : 'Replace File',
                icon: Icons.folder_open,
                onPressed: _pickFile,
              ),
              const SizedBox(height: AdminSpacing.md),
              if (_fileName != null)
                AdminButton(
                  label: 'Parse & Preview',
                  icon: Icons.visibility,
                  loading: _importing,
                  onPressed: _parseFile,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepPreview(ThemeTokens t) {
    if (_rows.isEmpty) {
      return Center(child: Text('No data parsed', style: AdminText.body(t)));
    }
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(AdminSpacing.lg),
          color: t.surface,
          child: Row(
            children: [
              Text('${_rows.length} rows parsed',
                  style: AdminText.bodyStrong(t)),
              const Spacer(),
              AdminButton(
                label: 'Import ${_rows.length} Teachers',
                icon: Icons.cloud_upload,
                loading: _importing,
                onPressed: _submitImport,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(t.surfaceAlt),
                columns: const [
                  DataColumn(label: Text('#')),
                  DataColumn(label: Text('Employee No')),
                  DataColumn(label: Text('First Name')),
                  DataColumn(label: Text('Last Name')),
                  DataColumn(label: Text('Email')),
                  DataColumn(label: Text('Qualification')),
                  DataColumn(label: Text('Specialization')),
                  DataColumn(label: Text('Joining Date')),
                  DataColumn(label: Text('Subjects')),
                ],
                rows: _rows.map((row) {
                  return DataRow(cells: [
                    DataCell(Text('${row['_row']}')),
                    DataCell(Text(row['employeeNo']?.toString() ?? '')),
                    DataCell(Text(row['firstName']?.toString() ?? '')),
                    DataCell(Text(row['lastName']?.toString() ?? '')),
                    DataCell(Text(row['email']?.toString() ?? '')),
                    DataCell(Text(row['qualification']?.toString() ?? '')),
                    DataCell(Text(row['specialization']?.toString() ?? '')),
                    DataCell(Text(row['joiningDate']?.toString() ?? '')),
                    DataCell(Text(row['subjects']?.toString() ?? '')),
                  ]);
                }).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepResult(ThemeTokens t) {
    if (_result == null) {
      return Center(child: Text('No result', style: AdminText.body(t)));
    }
    final success = _result!['success'] ?? 0;
    final failed = _result!['failed'] ?? 0;
    final skipped = _result!['skipped'] ?? 0;
    final errors = (_result!['errors'] as List?) ?? [];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AdminSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle, size: 64, color: t.success),
              const SizedBox(height: AdminSpacing.lg),
              Text('Import Complete', style: AdminText.sectionTitle(t)),
              const SizedBox(height: AdminSpacing.xxl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _resultStat(t, 'Success', '$success', t.success),
                  _resultStat(t, 'Skipped', '$skipped', t.warning),
                  _resultStat(t, 'Failed', '$failed', t.danger),
                ],
              ),
              if (errors.isNotEmpty) ...[
                const SizedBox(height: AdminSpacing.xxl),
                ...errors.map<Widget>((e) {
                  return ListTile(
                    leading: Icon(Icons.error_outline, color: t.danger),
                    title: Text('Row ${e['row']}: ${e['error']}',
                        style: AdminText.caption(t)),
                  );
                }),
              ],
              const SizedBox(height: AdminSpacing.lg),
              AdminButton(
                label: 'Back to Teachers',
                icon: Icons.arrow_back,
                onPressed: () => context.go('/admin/teachers'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultStat(ThemeTokens t, String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontSize: 32, fontWeight: FontWeight.w900, color: color)),
        Text(label, style: AdminText.caption(t)),
      ],
    );
  }
}
