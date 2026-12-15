import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../data/models/subject_model.dart';
import '../../providers/exams_provider.dart';
import '../../providers/students_provider.dart' show classesProvider;
import '../../providers/subjects_provider.dart';

class ExamFormPage extends ConsumerStatefulWidget {
  const ExamFormPage({super.key});

  @override
  ConsumerState<ExamFormPage> createState() => _ExamFormPageState();
}

class _ExamFormPageState extends ConsumerState<ExamFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();

  final Map<String, TextEditingController> _subjectMaxControllers = {};
  final Map<String, TextEditingController> _subjectPassControllers = {};
  final Map<String, DateTime> _subjectDates = {};
  final Map<String, TimeOfDay> _subjectStartTimes = {};
  final Map<String, TimeOfDay> _subjectEndTimes = {};

  // Selected teacher profile IDs, keyed by subject ID.
  final Map<String, String?> _selectedTeachers = {};

  static Color get maroon => AppColors.primary;
  static Color get text => AppColors.textPrimary;
  static Color get muted => AppColors.textMuted;
  static const Color border = Color(0xFFE5E7EB);
  static const Color background = Color(0xFFF7F8FA);
  static Color get lightMaroon => AppColors.primary.withValues(alpha: 0.08);

  String _category = 'MID_TERM';
  String? _classRoomId;

  DateTime _startDate = DateUtils.dateOnly(
    DateTime.now().add(const Duration(days: 7)),
  );

  DateTime _endDate = DateUtils.dateOnly(
    DateTime.now().add(const Duration(days: 12)),
  );

  bool _saving = false;

  final Map<String, String> _categories = {
    'UNIT_TEST': 'Unit Test',
    'MID_TERM': 'Mid-Term',
    'FINAL': 'Final Examination',
    'PRACTICAL': 'Practical',
  };

  @override
  void dispose() {
    _name.dispose();

    for (final controller in _subjectMaxControllers.values) {
      controller.dispose();
    }

    for (final controller in _subjectPassControllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  TextEditingController _maxController(String subjectId) {
    return _subjectMaxControllers.putIfAbsent(
      subjectId,
      () => TextEditingController(text: '100'),
    );
  }

  TextEditingController _passController(String subjectId) {
    return _subjectPassControllers.putIfAbsent(
      subjectId,
      () => TextEditingController(text: '33'),
    );
  }

  void _resetSubjectConfiguration() {
    for (final controller in _subjectMaxControllers.values) {
      controller.dispose();
    }

    for (final controller in _subjectPassControllers.values) {
      controller.dispose();
    }

    _subjectMaxControllers.clear();
    _subjectPassControllers.clear();
    _subjectDates.clear();
    _subjectStartTimes.clear();
    _subjectEndTimes.clear();
    _selectedTeachers.clear();
  }

  void _selectClass(String? value) {
    if (value == _classRoomId) return;

    setState(() {
      _resetSubjectConfiguration();
      _classRoomId = value;
    });
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: isStart ? DateTime(2023) : _startDate,
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: maroon,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: text,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = DateUtils.dateOnly(picked);

        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = DateUtils.dateOnly(picked);
      }

      _subjectDates.updateAll((_, date) => date.isBefore(_startDate)
          ? _startDate
          : date.isAfter(_endDate)
              ? _endDate
              : date);
    });
  }

  Future<void> _pickSubjectDate(String subjectId) async {
    final saved = _subjectDates[subjectId] ?? _startDate;
    final current = saved.isBefore(_startDate)
        ? _startDate
        : saved.isAfter(_endDate)
            ? _endDate
            : saved;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: _startDate,
      lastDate: _endDate,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: maroon,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: text,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _subjectDates[subjectId] = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _pickSubjectTime(String subjectId, {required bool isStart}) async {
    final current = isStart
        ? (_subjectStartTimes[subjectId] ?? const TimeOfDay(hour: 9, minute: 0))
        : (_subjectEndTimes[subjectId] ?? const TimeOfDay(hour: 12, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: maroon,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: text,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        (isStart ? _subjectStartTimes : _subjectEndTimes)[subjectId] = picked;
      });
    }
  }

  String _timeText(TimeOfDay time) => time.format(context);

  String _timeValue(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String? _teacherId(ClassSubjectModel subject) {
    if (_selectedTeachers.containsKey(subject.subjectId)) {
      return _selectedTeachers[subject.subjectId];
    }

    return subject.teacherProfileId;
  }

  Future<void> _save() async {
    if (_saving) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_classRoomId == null) {
      _message('Please select a class.');
      return;
    }

    if (_endDate.isBefore(_startDate)) {
      _message('End date cannot be before start date.');
      return;
    }

    setState(() => _saving = true);

    try {
      final classSubjects = await ref.read(
        classSubjectsProvider(_classRoomId!).future,
      );

      final activeSubjects =
          classSubjects.where((subject) => subject.isActive).toList();

      if (activeSubjects.isEmpty) {
        throw Exception(
          'No active subjects assigned to this class. '
          'Please configure subjects first.',
        );
      }

      final configuredSubjects = <Map<String, dynamic>>[];

      int totalMaxMarks = 0;
      int totalPassMarks = 0;

      for (final subject in activeSubjects) {
        final teacherProfileId = _teacherId(subject);

        if (teacherProfileId == null || teacherProfileId.isEmpty) {
          throw Exception(
            'Please select a teacher for ${subject.subjectName}.',
          );
        }

        final max = int.tryParse(
          _maxController(subject.subjectId).text.trim(),
        );

        final pass = int.tryParse(
          _passController(subject.subjectId).text.trim(),
        );
        final subjectStart = _subjectStartTimes[subject.subjectId] ??
            const TimeOfDay(hour: 9, minute: 0);
        final subjectEnd = _subjectEndTimes[subject.subjectId] ??
            const TimeOfDay(hour: 12, minute: 0);

        if (max == null || max <= 0) {
          throw Exception(
            'Enter valid maximum marks for ${subject.subjectName}.',
          );
        }

        if (pass == null || pass <= 0 || pass > max) {
          throw Exception(
            'Passing marks for ${subject.subjectName} '
            'must be between 1 and $max.',
          );
        }

        if (subjectEnd.hour * 60 + subjectEnd.minute <=
            subjectStart.hour * 60 + subjectStart.minute) {
          throw Exception(
            'End time must be after start time for ${subject.subjectName}.',
          );
        }

        totalMaxMarks += max;
        totalPassMarks += pass;

        configuredSubjects.add({
          'subjectId': subject.subjectId,
          'maxMarks': max,
          'passMarks': pass,
          'teacherProfileId': teacherProfileId,
          'examDate': DateUtils.dateOnly(
            _subjectDates[subject.subjectId] ?? _startDate,
          ).toIso8601String(),
          'startTime': _timeValue(subjectStart),
          'endTime': _timeValue(subjectEnd),
        });
      }

      await ref.read(examsRepositoryProvider).create(
            name: _name.text.trim(),
            category: _category,
            classRoomId: _classRoomId!,
            startDate: _startDate,
            endDate: _endDate,
            maxMarks: totalMaxMarks,
            passMarks: totalPassMarks,
            subjects: configuredSubjects,
          );

      ref.invalidate(examsListProvider);
      ref.invalidate(classSubjectsProvider(_classRoomId!));

      if (!mounted) return;

      _message('Examination created successfully.');
      context.pop(true);
    } catch (e) {
      if (mounted) {
        _message(
          e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  InputDecoration _decoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      labelStyle: TextStyle(color: muted),
      hintStyle: TextStyle(color: muted, fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: maroon, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  Widget _section(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13, top: 24),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: lightMaroon,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: maroon, size: 18),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              color: text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateField(
    String label,
    DateTime date,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: _saving ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    color: maroon,
                    size: 17,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      DateFormat('dd MMM yyyy').format(date),
                      style: TextStyle(
                        color: text,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Change date',
                style: TextStyle(
                  color: maroon,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formCard({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _summaryItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: muted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: maroon,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _subjectSummary(List<ClassSubjectModel> subjects) {
    final activeSubjects =
        subjects.where((subject) => subject.isActive).toList();

    final totalMax = activeSubjects.fold<int>(
      0,
      (total, subject) {
        final value = int.tryParse(
          _subjectMaxControllers[subject.subjectId]?.text ?? '100',
        );

        return total + (value ?? 0);
      },
    );

    final assignedCount = activeSubjects.where((subject) {
      final teacherId = _teacherId(subject);
      return teacherId != null && teacherId.isNotEmpty;
    }).length;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: lightMaroon,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _summaryItem(
                  'Total Subjects',
                  '${activeSubjects.length}',
                ),
              ),
              Expanded(
                child: _summaryItem(
                  'Maximum Marks',
                  '$totalMax',
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Icon(
                Icons.person_outline,
                color: maroon,
                size: 17,
              ),
              const SizedBox(width: 7),
              Text(
                '$assignedCount of ${activeSubjects.length} teachers assigned',
                style: TextStyle(
                  color: maroon,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _teacherDropdown(ClassSubjectModel subject) {
    if (_classRoomId == null) {
      return const SizedBox.shrink();
    }

    final params = EligibleTeachersParams(
      classRoomId: _classRoomId!,
      subjectId: subject.subjectId,
    );

    final teachersAsync = ref.watch(
      eligibleTeachersProvider(params),
    );

    return teachersAsync.when(
      loading: () => Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: LinearProgressIndicator(color: maroon),
      ),
      error: (error, stack) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Unable to load teachers.',
            style: TextStyle(
              color: Colors.red,
              fontSize: 12,
            ),
          ),
          TextButton.icon(
            onPressed: () {
              ref.invalidate(eligibleTeachersProvider(params));
            },
            icon: Icon(Icons.refresh, color: maroon),
            label: Text(
              'Retry',
              style: TextStyle(color: maroon),
            ),
          ),
        ],
      ),
      data: (teachers) {
        final currentTeacherId = _teacherId(subject);

        final validSelectedId = teachers.any(
          (teacher) => teacher.id == currentTeacherId,
        )
            ? currentTeacherId
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              value: validSelectedId,
              isExpanded: true,
              decoration: _decoration('Assigned Teacher *'),
              hint: const Text('Select teacher'),
              items: teachers.map((teacher) {
                final label =
                    teacher.employeeNo == null || teacher.employeeNo!.isEmpty
                        ? teacher.name
                        : '${teacher.name} (${teacher.employeeNo})';

                return DropdownMenuItem<String>(
                  value: teacher.id,
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      setState(() {
                        _selectedTeachers[subject.subjectId] = value;
                      });
                    },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please select a teacher';
                }
                return null;
              },
            ),
            if (teachers.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 7),
                child: Text(
                  'No eligible active teachers found for this subject.',
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _subjectConfiguration() {
    if (_classRoomId == null) {
      return Text(
        'Select a class to automatically load its assigned subjects.',
        style: TextStyle(color: muted, fontSize: 13),
      );
    }

    final subjectsAsync = ref.watch(
      classSubjectsProvider(_classRoomId!),
    );

    return subjectsAsync.when(
      loading: () => Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(color: maroon),
        ),
      ),
      error: (error, stack) => Column(
        children: [
          Text(
            'Unable to load assigned subjects.',
            style: TextStyle(color: muted),
          ),
          TextButton.icon(
            onPressed: () {
              ref.invalidate(
                classSubjectsProvider(_classRoomId!),
              );
            },
            icon: Icon(Icons.refresh, color: maroon),
            label: Text(
              'Retry',
              style: TextStyle(color: maroon),
            ),
          ),
        ],
      ),
      data: (subjects) {
        final activeSubjects =
            subjects.where((subject) => subject.isActive).toList();

        if (activeSubjects.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'No active subjects are assigned to this class. '
              'Please configure subjects first.',
              style: TextStyle(
                color: Colors.red,
                fontSize: 13,
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Class Subjects',
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: lightMaroon,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${activeSubjects.length} Subjects',
                    style: TextStyle(
                      color: maroon,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            ...activeSubjects.asMap().entries.map((entry) {
              final index = entry.key;
              final subject = entry.value;

              final maxController = _maxController(subject.subjectId);
              final passController = _passController(subject.subjectId);

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 38,
                          width: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: lightMaroon,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: maroon,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subject.subjectName.isEmpty
                                    ? 'Unnamed Subject'
                                    : subject.subjectName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: text,
                                ),
                              ),
                              if (subject.subjectCode != null &&
                                  subject.subjectCode!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    'Code: ${subject.subjectCode}',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.menu_book_rounded,
                          color: maroon,
                          size: 21,
                        ),
                      ],
                    ),
                    const SizedBox(height: 17),
                    _teacherDropdown(subject),
                    const SizedBox(height: 15),
                    Row(
                      children: [
                        Expanded(
                          child: _schedulePicker(
                            label: 'Exam Date',
                            value: DateFormat('dd MMM yyyy').format(
                              _subjectDates[subject.subjectId] ?? _startDate,
                            ),
                            icon: Icons.calendar_month_outlined,
                            onTap: () => _pickSubjectDate(subject.subjectId),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _schedulePicker(
                            label: 'Start Time',
                            value: _timeText(_subjectStartTimes[subject.subjectId] ??
                                const TimeOfDay(hour: 9, minute: 0)),
                            icon: Icons.schedule_rounded,
                            onTap: () => _pickSubjectTime(
                              subject.subjectId,
                              isStart: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _schedulePicker(
                      label: 'End Time',
                      value: _timeText(_subjectEndTimes[subject.subjectId] ??
                          const TimeOfDay(hour: 12, minute: 0)),
                      icon: Icons.schedule_outlined,
                      onTap: () => _pickSubjectTime(
                        subject.subjectId,
                        isStart: false,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: maxController,
                            enabled: !_saving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: _decoration(
                              'Maximum Marks *',
                              hint: 'Example: 100',
                            ),
                            validator: (value) {
                              final max = int.tryParse(
                                value?.trim() ?? '',
                              );

                              if (max == null || max <= 0) {
                                return 'Enter valid marks';
                              }

                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: passController,
                            enabled: !_saving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: _decoration(
                              'Passing Marks *',
                              hint: 'Example: 35',
                            ),
                            validator: (value) {
                              final pass = int.tryParse(
                                value?.trim() ?? '',
                              );

                              final max = int.tryParse(
                                maxController.text.trim(),
                              );

                              if (pass == null || pass <= 0) {
                                return 'Enter valid marks';
                              }

                              if (max == null || pass > max) {
                                return 'Must be <= maximum';
                              }

                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 5),
            _subjectSummary(activeSubjects),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: lightMaroon,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: maroon,
                    size: 17,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Each subject has its own teacher, exam date, '
                      'time and marks configuration.',
                      style: TextStyle(
                        color: maroon,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _schedulePicker({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _saving ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon, color: maroon, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(color: muted, fontSize: 11)),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(classesProvider);

    return ColoredBox(
      color: background,
      child: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Examination Details',
                  style: TextStyle(
                    color: text,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Create one examination for a class and configure '
                  'all its subjects together.',
                  style: TextStyle(
                    color: muted,
                    fontSize: 13,
                  ),
                ),
                _section(
                  'Basic Information',
                  Icons.assignment_outlined,
                ),
                _formCard(
                  children: [
                    TextFormField(
                      controller: _name,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration(
                        'Examination Name *',
                        hint: 'Example: First Term Examination',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 3) {
                          return 'Enter an examination name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _category,
                      isExpanded: true,
                      decoration: _decoration(
                        'Examination Category',
                      ),
                      items: _categories.entries.map((entry) {
                        return DropdownMenuItem<String>(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList(),
                      onChanged: _saving
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _category = value);
                              }
                            },
                    ),
                  ],
                ),
                _section(
                  'Class Assignment',
                  Icons.school_outlined,
                ),
                _formCard(
                  children: [
                    classesAsync.when(
                      loading: () => Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(
                            color: maroon,
                          ),
                        ),
                      ),
                      error: (error, stack) => Column(
                        children: [
                          Text(
                            'Unable to load classes',
                            style: TextStyle(color: muted),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              ref.invalidate(classesProvider);
                            },
                            icon: Icon(
                              Icons.refresh,
                              color: maroon,
                            ),
                            label: Text(
                              'Retry',
                              style: TextStyle(color: maroon),
                            ),
                          ),
                        ],
                      ),
                      data: (classes) {
                        return DropdownButtonFormField<String>(
                          value: classes.any(
                            (c) => c.id == _classRoomId,
                          )
                              ? _classRoomId
                              : null,
                          isExpanded: true,
                          decoration: _decoration('Select Class *'),
                          items: classes.map((c) {
                            return DropdownMenuItem<String>(
                              value: c.id,
                              child: Text(c.label),
                            );
                          }).toList(),
                          onChanged: _saving ? null : _selectClass,
                          validator: (value) {
                            if (value == null) {
                              return 'Please select a class';
                            }
                            return null;
                          },
                        );
                      },
                    ),
                  ],
                ),
                _section(
                  'Subject-wise Configuration',
                  Icons.fact_check_outlined,
                ),
                _formCard(
                  children: [
                    _subjectConfiguration(),
                  ],
                ),
                _section(
                  'Examination Dates',
                  Icons.calendar_month_outlined,
                ),
                _formCard(
                  children: [
                    Row(
                      children: [
                        _dateField(
                          'Start Date',
                          _startDate,
                          () => _pickDate(true),
                        ),
                        const SizedBox(width: 12),
                        _dateField(
                          'End Date',
                          _endDate,
                          () => _pickDate(false),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: maroon,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: maroon.withValues(alpha: 0.5),
                      disabledForegroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_circle_outline,
                                size: 19,
                              ),
                              SizedBox(width: 9),
                              Text(
                                'Create Examination',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: muted,
                      size: 14,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'The examination will be created as a draft.',
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
