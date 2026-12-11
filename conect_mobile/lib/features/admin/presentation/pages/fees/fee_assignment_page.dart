
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';

class FeeAssignmentPage extends ConsumerStatefulWidget {
  const FeeAssignmentPage({super.key});

  @override
  ConsumerState<FeeAssignmentPage> createState() =>
      _FeeAssignmentPageState();
}

class _FeeAssignmentPageState extends ConsumerState<FeeAssignmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();

  String _category = 'TUITION';
  String _assignTo = 'ALL_ACTIVE_STUDENTS';
  String? _selectedClassId;
  final Set<String> _selectedStudentIds = {};

  DateTime? _dueDate;
  bool _isSubmitting = false;

  final List<String> _categories = [
    'TUITION',
    'EXAM',
    'TRANSPORT',
    'BOOKS',
    'UNIFORM',
    'OTHER',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 7)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );

    if (selected != null) {
      setState(() => _dueDate = selected);
    }
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_dueDate == null) {
      _showMessage('Please select a due date.');
      return;
    }

    if (_assignTo == 'CLASS' && _selectedClassId == null) {
      _showMessage('Please select a class.');
      return;
    }

    if (_assignTo == 'SELECTED_STUDENTS' &&
        _selectedStudentIds.isEmpty) {
      _showMessage('Please select at least one student.');
      return;
    }

    final amount = int.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      _showMessage('Enter a valid fee amount.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final assignFees = ref.read(assignFeesProvider);

      await assignFees(
        title: _titleController.text.trim(),
        category: _category,
        amount: amount,
        dueDate: _dueDate!,
        assignTo: _assignTo,
        classRoomId: _assignTo == 'CLASS' ? _selectedClassId : null,
        studentUserIds: _assignTo == 'SELECTED_STUDENTS'
            ? _selectedStudentIds.toList()
            : null,
      );

      ref.invalidate(feesDashboardProvider);
      ref.invalidate(feesListProvider);
      ref.invalidate(feeAssignmentHistoryProvider);
      ref.invalidate(classFeeDetailProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fees assigned successfully.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      context.pop();
    } catch (e) {
      if (mounted) {
        _showMessage('Unable to assign fees: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final assignableAsync = ref.watch(assignableStudentsProvider);

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.surface,
        foregroundColor: t.textPrimary,
        elevation: 0,
        title: const Text(
          'Assign Fees',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: assignableAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42),
                const SizedBox(height: 12),
                const Text('Unable to load students and classes.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(assignableStudentsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (data) {
          final classes = _asMapList(data['classes']);
          final students = _asMapList(data['students']);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _sectionTitle('Fee Information', t.textPrimary),
                const SizedBox(height: 14),
                _fieldLabel('Fee title', t.textPrimary),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Term 1 Tuition Fee',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Enter a fee title'
                          : null,
                ),
                const SizedBox(height: 18),
                _fieldLabel('Category', t.textPrimary),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  items: _categories
                      .map(
                        (category) => DropdownMenuItem(
                          value: category,
                          child: Text(category.replaceAll('_', ' ')),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _category = value);
                    }
                  },
                ),
                const SizedBox(height: 18),
                _fieldLabel('Amount per student (₹)', t.textPrimary),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    hintText: 'Enter amount',
                    prefixText: '₹ ',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final amount = int.tryParse(value ?? '');
                    if (amount == null || amount <= 0) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                _fieldLabel('Payment due date', t.textPrimary),
                InkWell(
                  onTap: _pickDueDate,
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.calendar_month),
                    ),
                    child: Text(
                      _dueDate == null
                          ? 'Select due date'
                          : DateFormat('dd MMM yyyy').format(_dueDate!),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                _sectionTitle('Assign To', t.textPrimary),
                const SizedBox(height: 12),
                _assignmentOption(
                  title: 'All Active Students',
                  subtitle: 'Assign this fee to every active student',
                  value: 'ALL_ACTIVE_STUDENTS',
                ),
                _assignmentOption(
                  title: 'Entire Class',
                  subtitle: 'Choose a class to assign the fee',
                  value: 'CLASS',
                ),
                _assignmentOption(
                  title: 'Selected Students',
                  subtitle: 'Choose one or more individual students',
                  value: 'SELECTED_STUDENTS',
                ),
                if (_assignTo == 'CLASS') ...[
                  const SizedBox(height: 16),
                  _fieldLabel('Select class', t.textPrimary),
                  DropdownButtonFormField<String>(
                    value: _selectedClassId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    hint: const Text('Choose a class'),
                    items: classes.map((item) {
                      final id = item['id']?.toString() ?? '';
                      final label = item['label']?.toString() ??
                          item['name']?.toString() ??
                          'Class';
                      return DropdownMenuItem(
                        value: id,
                        child: Text(label),
                      );
                    }).toList(),
                    onChanged: (value) =>
                        setState(() => _selectedClassId = value),
                  ),
                ],
                if (_assignTo == 'SELECTED_STUDENTS') ...[
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _fieldLabel('Choose students', t.textPrimary),
                      Text(
                        '${_selectedStudentIds.length} selected',
                        style: TextStyle(
                          color: t.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (students.isEmpty)
                    const Text('No active students found.')
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: t.surface,
                        border: Border.all(color: t.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: students.map((student) {
                          final id =
                              student['userId']?.toString() ?? '';
                          final name =
                              student['name']?.toString() ?? 'Student';
                          final admissionNo =
                              student['admissionNo']?.toString() ?? '';
                          final classLabel =
                              student['classLabel']?.toString() ?? '';

                          return CheckboxListTile(
                            value: _selectedStudentIds.contains(id),
                            onChanged: id.isEmpty
                                ? null
                                : (checked) {
                                    setState(() {
                                      if (checked == true) {
                                        _selectedStudentIds.add(id);
                                      } else {
                                        _selectedStudentIds.remove(id);
                                      }
                                    });
                                  },
                            title: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if (admissionNo.isNotEmpty)
                                  'Admission: $admissionNo',
                                if (classLabel.isNotEmpty) classLabel,
                              ].join(' • '),
                            ),
                            controlAffinity:
                                ListTileControlAffinity.leading,
                            dense: true,
                          );
                        }).toList(),
                      ),
                    ),
                ],
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: t.primary),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'The fee will be added to the selected students’ fee records.',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    label: Text(
                      _isSubmitting ? 'Assigning...' : 'Assign Fees',
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                _historySection(t),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }


Widget _historySection(ThemeTokens t) {
  final historyAsync = ref.watch(feeAssignmentHistoryProvider);

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Fee Assignment History',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: t.textPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh history',
            onPressed: () =>
                ref.invalidate(feeAssignmentHistoryProvider),
            icon: Icon(Icons.refresh, color: t.primary),
          ),
        ],
      ),
      const SizedBox(height: 10),
      historyAsync.when(
        loading: () => const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(),
          ),
        ),
        error: (error, stack) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: t.danger),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Unable to load assignment history.'),
              ),
              TextButton(
                onPressed: () =>
                    ref.invalidate(feeAssignmentHistoryProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (data) {
          final assignments = _asMapList(data['assignments']);

          if (assignments.isEmpty) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.history,
                    size: 36,
                    color: t.textMuted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No fee assignments yet',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your previous fee assignments will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: t.textMuted,
                    ),
                  ),
                ],
              ),
            );
          }

          return Column(
            children: assignments.map((item) {
              final title =
                  item['title']?.toString() ?? 'Fee Assignment';
              final category =
                  item['category']?.toString() ?? 'OTHER';
              final amount =
                  item['amountPerStudent'] ?? item['amount'] ?? 0;
              final studentCount =
                  item['studentCount'] ??
                  item['assignedStudentCount'] ??
                  0;
              final total =
                  item['totalAssignedAmount'] ?? 0;
              final dueDate = item['dueDate'];
              final assignedAt =
                  item['assignedAt'] ?? item['createdAt'];

              final students = _asMapList(item['students']);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.border),
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    14, 0, 14, 14,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: t.primary.withValues(alpha: 0.12),
                    child: Icon(
                      Icons.receipt_long,
                      color: t.primary,
                    ),
                  ),
                  title: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      '$category • $studentCount students',
                      style: TextStyle(
                        fontSize: 11,
                        color: t.textMuted,
                      ),
                    ),
                  ),
                  children: [
                    const Divider(),
                    _historyDetail(
                      'Amount per student',
                      '₹${_inrValue(amount)}',
                      t,
                    ),
                    _historyDetail(
                      'Total assigned',
                      '₹${_inrValue(total)}',
                      t,
                    ),
                    _historyDetail(
                      'Due date',
                      _formatHistoryDate(dueDate),
                      t,
                    ),
                    _historyDetail(
                      'Assigned on',
                      _formatHistoryDate(assignedAt),
                      t,
                    ),
                    if (students.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Assigned Students',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...students.map((student) {
                        final name =
                            student['name']?.toString() ??
                            student['studentName']?.toString() ??
                            'Student';
                        final admission =
                            student['admissionNo']?.toString() ?? '';

                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.person_outline,
                            color: t.primary,
                          ),
                          title: Text(
                            name,
                            style: TextStyle(
                              fontSize: 13,
                              color: t.textPrimary,
                            ),
                          ),
                          subtitle: admission.isEmpty
                              ? null
                              : Text('Admission: $admission'),
                        );
                      }),
                    ],
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    ],
  );
}

Widget _historyDetail(
  String label,
  String value,
  ThemeTokens t,
) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: t.textMuted,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

String _inrValue(dynamic value) {
  final amount = value is num
      ? value.toInt()
      : int.tryParse(value?.toString() ?? '') ?? 0;

  return NumberFormat.decimalPattern('en_IN').format(amount);
}

String _formatHistoryDate(dynamic value) {
  if (value == null) return '—';

  final date = DateTime.tryParse(value.toString());
  if (date == null) return '—';

  return DateFormat('dd MMM yyyy').format(date);
}


  Widget _sectionTitle(String title, Color color) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: color,
      ),
    );
  }

  Widget _fieldLabel(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _assignmentOption({
    required String title,
    required String subtitle,
    required String value,
  }) {
    return RadioListTile<String>(
      value: value,
      groupValue: _assignTo,
      onChanged: (next) {
        if (next != null) {
          setState(() {
            _assignTo = next;
            _selectedClassId = null;
            _selectedStudentIds.clear();
          });
        }
      },
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      dense: true,
    );
  }
}
