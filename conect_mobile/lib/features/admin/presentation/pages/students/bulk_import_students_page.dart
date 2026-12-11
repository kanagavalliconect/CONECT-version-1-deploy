import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';

class BulkImportStudentsPage extends ConsumerStatefulWidget {
  const BulkImportStudentsPage({super.key});

  @override
  ConsumerState<BulkImportStudentsPage> createState() =>
      _BulkImportStudentsPageState();
}

class _BulkImportStudentsPageState
    extends ConsumerState<BulkImportStudentsPage> {
  int _currentStep = 0;

  Uint8List? _fileBytes;
  String? _fileName;

  List<Map<String, dynamic>> _rows = [];

  bool _importing = false;

  Map<String, dynamic>? _result;

  // ---------------------------------------------------------------------------
  // FILE PICKER
  // ---------------------------------------------------------------------------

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
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not read the selected file.'),
          ),
        );

        return;
      }

      setState(() {
        _fileBytes = file.bytes;
        _fileName = file.name;
        _rows = [];
        _result = null;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('File picker error: $e'),
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // PREVIEW / PARSE
  // ---------------------------------------------------------------------------

  Future<void> _parseFile() async {
    if (_fileBytes == null || _fileBytes!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an Excel file.'),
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
          filename: _fileName ?? 'students.xlsx',
        ),
      });

      final response = await DioClient.instance.client.post(
        '/admin/bulk-import/students/preview',
        data: formData,
      );

      debugPrint(
        'STUDENT PREVIEW STATUS: ${response.statusCode}',
      );

      debugPrint(
        'STUDENT PREVIEW DATA: ${response.data}',
      );

      debugPrint(
        'STUDENT PREVIEW TYPE: ${response.data.runtimeType}',
      );

      if (!mounted) return;

      dynamic data = response.data;

      // Handle raw JSON string response.
      if (data is String) {
        try {
          data = jsonDecode(data);
        } catch (_) {
          throw Exception(
            'Server returned invalid JSON.',
          );
        }
      }

      if (data is! Map) {
        throw Exception(
          'Expected JSON object but received ${data.runtimeType}.',
        );
      }

      final responseData = Map<String, dynamic>.from(data);

      final rawRows = responseData['rows'];

      if (rawRows is! List) {
        throw Exception(
          'Invalid rows format. Received: ${rawRows.runtimeType}.',
        );
      }

      final parsedRows = <Map<String, dynamic>>[];

      for (int i = 0; i < rawRows.length; i++) {
        final row = rawRows[i];

        if (row is Map) {
          parsedRows.add(
            Map<String, dynamic>.from(row),
          );
        } else {
          debugPrint(
            'INVALID STUDENT ROW $i: '
            '$row (${row.runtimeType})',
          );
        }
      }

      if (parsedRows.isEmpty) {
        throw Exception(
          'No valid student records found in Excel file.',
        );
      }

      setState(() {
        _rows = parsedRows;
        _result = null;
        _currentStep = 2;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      debugPrint(
        'PREVIEW API ERROR: ${e.response?.data}',
      );

      debugPrint(
        'PREVIEW API MESSAGE: ${e.message}',
      );

      final data = e.response?.data;

      final message = data is Map
          ? data['message']?.toString() ?? 'Student preview failed.'
          : data?.toString() ?? e.message ?? 'Student preview failed.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint(
        'STUDENT PREVIEW ERROR: $e',
      );

      debugPrint(
        'STACK TRACE: $stackTrace',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Student preview failed: $e',
          ),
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

  // ---------------------------------------------------------------------------
  // IMPORT
  // ---------------------------------------------------------------------------

  Future<void> _submitImport() async {
    if (_importing || _rows.isEmpty) return;

    setState(() {
      _importing = true;
    });

    try {
      final response = await DioClient.instance.client.post(
        '/admin/bulk-import/students',
        data: {
          'rows': _rows,
        },
      );

      debugPrint(
        'IMPORT STATUS: ${response.statusCode}',
      );

      debugPrint(
        'IMPORT RESPONSE: ${response.data}',
      );

      debugPrint(
        'IMPORT RESPONSE TYPE: ${response.data.runtimeType}',
      );

      dynamic data = response.data;

      // Handle raw JSON string response.
      if (data is String) {
        data = jsonDecode(data);
      }

      if (data is! Map) {
        throw Exception(
          'Invalid import response: ${data.runtimeType}',
        );
      }

      final result = Map<String, dynamic>.from(data);

      if (!mounted) return;

      setState(() {
        _result = result;
        _currentStep = 3;
      });
    } on DioException catch (e) {
      debugPrint(
        'IMPORT API ERROR: ${e.response?.data}',
      );

      if (!mounted) return;

      final responseData = e.response?.data;

      final message = responseData is Map
          ? responseData['message']?.toString() ?? 'Import failed.'
          : responseData?.toString() ?? e.message ?? 'Import failed.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint(
        'STUDENT IMPORT ERROR: $e',
      );

      debugPrint(
        '$stackTrace',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Import failed: $e',
          ),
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

  // ---------------------------------------------------------------------------
  // MAIN BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    // No inner Scaffold/AppBar.
    // AdminScaffold provides the main application header.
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

  // ---------------------------------------------------------------------------
  // STEPPER
  // ---------------------------------------------------------------------------

  Widget _buildStepper(ThemeTokens t) {
    final steps = [
      'Template',
      'Upload',
      'Preview',
      'Done',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AdminSpacing.lg,
        vertical: AdminSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(
          bottom: BorderSide(
            color: t.border,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;

          return Row(
            children: List.generate(
              steps.length * 2 - 1,
              (index) {
                // Connector.
                if (index.isOdd) {
                  return Expanded(
                    child: Container(
                      height: 2,
                      color: index ~/ 2 < _currentStep ? t.primary : t.border,
                    ),
                  );
                }

                final stepIndex = index ~/ 2;

                final active = stepIndex <= _currentStep;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: compact ? 13 : 15,
                      backgroundColor: active ? t.primary : t.surfaceAlt,
                      child: Text(
                        '${stepIndex + 1}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active ? t.textOnPrimary : t.textMuted,
                        ),
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(height: 5),
                      Text(
                        steps[stepIndex],
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? t.primary : t.textMuted,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 1 - TEMPLATE
  // ---------------------------------------------------------------------------

  Widget _stepTemplate(ThemeTokens t) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(
          AdminSpacing.xxl,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 600,
          ),
          child: AdminCard(
            child: Padding(
              padding: const EdgeInsets.all(
                AdminSpacing.xxl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: t.primary.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.description_outlined,
                      size: 34,
                      color: t.primary,
                    ),
                  ),
                  const SizedBox(
                    height: AdminSpacing.lg,
                  ),
                  Text(
                    'Student Bulk Import',
                    textAlign: TextAlign.center,
                    style: AdminText.sectionTitle(t),
                  ),
                  const SizedBox(
                    height: AdminSpacing.sm,
                  ),
                  Text(
                    'Upload multiple student records using an Excel file.',
                    textAlign: TextAlign.center,
                    style: AdminText.caption(t),
                  ),
                  const SizedBox(
                    height: AdminSpacing.xxl,
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(
                      AdminSpacing.lg,
                    ),
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: t.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.table_chart_outlined,
                              size: 20,
                              color: t.primary,
                            ),
                            const SizedBox(
                              width: AdminSpacing.sm,
                            ),
                            Expanded(
                              child: Text(
                                'Excel Template',
                                style: AdminText.bodyStrong(t),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(
                          height: AdminSpacing.sm,
                        ),
                        Text(
                          'Prepare the student information in the required Excel format before uploading.',
                          style: AdminText.caption(t),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(
                    height: AdminSpacing.xxl,
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: AdminButton(
                      label: 'Continue to Upload',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () {
                        setState(() {
                          _currentStep = 1;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 2 - UPLOAD
  // ---------------------------------------------------------------------------

  Widget _stepUpload(ThemeTokens t) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(
          AdminSpacing.xxl,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 600,
          ),
          child: AdminCard(
            child: Padding(
              padding: const EdgeInsets.all(
                AdminSpacing.xxl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: t.primary.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.cloud_upload_outlined,
                      size: 34,
                      color: t.primary,
                    ),
                  ),

                  const SizedBox(
                    height: AdminSpacing.lg,
                  ),

                  Text(
                    'Upload Excel File',
                    textAlign: TextAlign.center,
                    style: AdminText.sectionTitle(t),
                  ),

                  const SizedBox(
                    height: AdminSpacing.sm,
                  ),

                  Text(
                    'Accepted format: .xlsx • Maximum 10 MB',
                    textAlign: TextAlign.center,
                    style: AdminText.caption(t),
                  ),

                  const SizedBox(
                    height: AdminSpacing.xxl,
                  ),

                  // Upload area.
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickFile,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AdminSpacing.lg,
                        vertical: AdminSpacing.xxl,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: t.border,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.upload_file_outlined,
                            size: 40,
                            color: t.primary,
                          ),
                          const SizedBox(
                            height: AdminSpacing.md,
                          ),
                          Text(
                            _fileName == null
                                ? 'Choose an Excel file'
                                : 'Selected file',
                            style: AdminText.bodyStrong(t),
                          ),
                          const SizedBox(
                            height: AdminSpacing.xs,
                          ),
                          Text(
                            _fileName == null
                                ? 'Click here to browse your device'
                                : 'Tap to replace the selected file',
                            textAlign: TextAlign.center,
                            style: AdminText.caption(t),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_fileName != null) ...[
                    const SizedBox(
                      height: AdminSpacing.lg,
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(
                        AdminSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: t.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: t.primary.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.insert_drive_file_outlined,
                              color: t.primary,
                            ),
                          ),
                          const SizedBox(
                            width: AdminSpacing.md,
                          ),
                          Expanded(
                            child: Text(
                              _fileName!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AdminText.body(t),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove file',
                            icon: const Icon(
                              Icons.close_rounded,
                            ),
                            onPressed: () {
                              setState(() {
                                _fileBytes = null;
                                _fileName = null;
                                _rows = [];
                                _result = null;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(
                    height: AdminSpacing.xxl,
                  ),

                  SizedBox(
                    width: double.infinity,
                    child: AdminButton(
                      label: _fileName == null ? 'Choose File' : 'Replace File',
                      icon: Icons.folder_open_rounded,
                      onPressed: _pickFile,
                    ),
                  ),

                  if (_fileName != null) ...[
                    const SizedBox(
                      height: AdminSpacing.md,
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: AdminButton(
                        label: 'Parse & Preview',
                        icon: Icons.visibility_outlined,
                        loading: _importing,
                        onPressed: _parseFile,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 3 - PREVIEW
  // ---------------------------------------------------------------------------

  Widget _stepPreview(ThemeTokens t) {
    if (_rows.isEmpty) {
      return Center(
        child: Text(
          'No data parsed.',
          style: AdminText.body(t),
        ),
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(
            AdminSpacing.lg,
          ),
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(
              bottom: BorderSide(
                color: t.border,
              ),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 600;

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_rows.length} students ready',
                      style: AdminText.bodyStrong(t),
                    ),
                    const SizedBox(
                      height: AdminSpacing.md,
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: AdminButton(
                        label: 'Import ${_rows.length} Students',
                        icon: Icons.cloud_upload_outlined,
                        loading: _importing,
                        onPressed: _submitImport,
                      ),
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: t.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_rows.length} rows parsed',
                      style: TextStyle(
                        color: t.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  AdminButton(
                    label: 'Import ${_rows.length} Students',
                    icon: Icons.cloud_upload_outlined,
                    loading: _importing,
                    onPressed: _submitImport,
                  ),
                ],
              );
            },
          ),
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            color: t.background,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  headingRowColor: WidgetStatePropertyAll(
                    t.surfaceAlt,
                  ),
                  dataRowMinHeight: 52,
                  dataRowMaxHeight: 60,
                  headingRowHeight: 52,
                  columnSpacing: 28,
                  columns: const [
                    DataColumn(
                      label: Text('#'),
                    ),
                    DataColumn(
                      label: Text('Admission No'),
                    ),
                    DataColumn(
                      label: Text('First Name'),
                    ),
                    DataColumn(
                      label: Text('Last Name'),
                    ),
                    DataColumn(
                      label: Text('DOB'),
                    ),
                    DataColumn(
                      label: Text('Gender'),
                    ),
                    DataColumn(
                      label: Text('Class'),
                    ),
                    DataColumn(
                      label: Text('Guardian'),
                    ),
                    DataColumn(
                      label: Text('Email'),
                    ),
                  ],
                  rows: _rows.map((row) {
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            '${row['_row'] ?? ''}',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['admissionNo']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['firstName']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['lastName']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['dob']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['gender']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['classSection']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['guardianName']?.toString() ?? '',
                          ),
                        ),
                        DataCell(
                          Text(
                            row['email']?.toString() ?? '',
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // STEP 4 - RESULT
  // ---------------------------------------------------------------------------

  Widget _stepResult(ThemeTokens t) {
    if (_result == null) {
      return Center(
        child: Text(
          'No result.',
          style: AdminText.body(t),
        ),
      );
    }

    final success = _result!['success'] ?? 0;
    final failed = _result!['failed'] ?? 0;
    final skipped = _result!['skipped'] ?? 0;

    final rawErrors = _result!['errors'];

    final errors = rawErrors is List ? rawErrors : <dynamic>[];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(
          AdminSpacing.xxl,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 700,
          ),
          child: AdminCard(
            child: Padding(
              padding: const EdgeInsets.all(
                AdminSpacing.xxl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: t.success.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_circle_outline_rounded,
                      size: 44,
                      color: t.success,
                    ),
                  ),
                  const SizedBox(
                    height: AdminSpacing.lg,
                  ),
                  Text(
                    'Import Complete',
                    style: AdminText.sectionTitle(t),
                  ),
                  const SizedBox(
                    height: AdminSpacing.sm,
                  ),
                  Text(
                    'Student records have been processed.',
                    textAlign: TextAlign.center,
                    style: AdminText.caption(t),
                  ),
                  const SizedBox(
                    height: AdminSpacing.xxl,
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 480;

                      final stats = [
                        _resultStat(
                          t,
                          'Success',
                          '$success',
                          t.success,
                        ),
                        _resultStat(
                          t,
                          'Skipped',
                          '$skipped',
                          t.warning,
                        ),
                        _resultStat(
                          t,
                          'Failed',
                          '$failed',
                          t.danger,
                        ),
                      ];

                      if (compact) {
                        return Column(
                          children: [
                            ...stats.map(
                              (widget) => Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AdminSpacing.md,
                                ),
                                child: widget,
                              ),
                            ),
                          ],
                        );
                      }

                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: stats,
                      );
                    },
                  ),
                  if (errors.isNotEmpty) ...[
                    const SizedBox(
                      height: AdminSpacing.xxl,
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Import Errors',
                        style: AdminText.bodyStrong(t),
                      ),
                    ),
                    const SizedBox(
                      height: AdminSpacing.md,
                    ),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: t.border,
                        ),
                      ),
                      child: Column(
                        children: [
                          ...errors.map<Widget>((e) {
                            final errorText = e is Map
                                ? 'Row ${e['row']}: ${e['error']}'
                                : e.toString();

                            return ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.error_outline_rounded,
                                color: t.danger,
                              ),
                              title: Text(
                                errorText,
                                style: AdminText.caption(t),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(
                    height: AdminSpacing.xxl,
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: AdminButton(
                      label: 'Back to Students',
                      icon: Icons.arrow_back_rounded,
                      onPressed: () {
                        context.go(
                          '/admin/students',
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // RESULT STAT
  // ---------------------------------------------------------------------------

  Widget _resultStat(
    ThemeTokens t,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      constraints: const BoxConstraints(
        minWidth: 110,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AdminSpacing.lg,
        vertical: AdminSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: t.border,
        ),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AdminText.caption(t),
          ),
        ],
      ),
    );
  }
}
