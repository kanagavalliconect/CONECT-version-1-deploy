import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../data/models/teacher_model.dart';
import '../../../data/models/exam_models.dart';
import '../../providers/teachers_provider.dart';
import '../../providers/exams_provider.dart';
import '../../../../../core/theme/theme_tokens.dart';

class ExamDetailPage extends ConsumerStatefulWidget {
  final String examId;

  const ExamDetailPage({
    super.key,
    required this.examId,
  });

  @override
  ConsumerState<ExamDetailPage> createState() =>
      _ExamDetailPageState();
}

class _ExamDetailPageState extends ConsumerState<ExamDetailPage> {
  static Color get _examPrimary => AppColors.primary;
  static Color get _pageBackground => AppColors.background;

  final Map<String, TextEditingController> _controllers = {};

  final TextEditingController _searchController =
      TextEditingController();

  final ScrollController _pageScrollController =
      ScrollController();

  final ScrollController _marksHorizontalController =
      ScrollController();

  final ScrollController _subjectScrollController =
      ScrollController();
  final GlobalKey _marksRegisterKey = GlobalKey();

  String? _selectedClassRoomId;
  String _searchQuery = '';
  bool _saving = false;

  @override
  void dispose() {
    _searchController.dispose();
    _pageScrollController.dispose();
    _marksHorizontalController.dispose();
    _subjectScrollController.dispose();

    for (final controller in _controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  // =========================================================
  // CLASS HELPERS
  // =========================================================

  List<Map<String, dynamic>> _extractClasses(
    Map<String, dynamic> response,
  ) {
    final raw = response['classes'];

    if (raw is! List) return [];

    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _classId(Map<String, dynamic> item) {
    return (item['classRoomId'] ?? item['id'] ?? '').toString();
  }

  String _className(Map<String, dynamic> item) {
    final label = item['classLabel']?.toString();

    if (label != null && label.trim().isNotEmpty) {
      return label;
    }

    final name = item['className']?.toString() ?? 'Class';
    final section = item['section']?.toString();

    if (section != null && section.trim().isNotEmpty) {
      return '$name - $section';
    }

    return name;
  }

  String? _resolveSelectedClass(
    List<Map<String, dynamic>> classes,
  ) {
    if (classes.isEmpty) return null;

    final selected = _selectedClassRoomId;

    if (selected != null &&
        classes.any((item) => _classId(item) == selected)) {
      return selected;
    }

    return _classId(classes.first);
  }

  List<String> _subjectsFor(ExamDetailModel exam) {
    if (exam.subjects.isNotEmpty) {
      return exam.subjects;
    }

    return exam.subjectDetails
        .map((subject) => subject.subjectName)
        .toSet()
        .toList();
  }

  double _maxMarksForSubject(
    ExamDetailModel exam,
    String subject,
  ) {
    final config = exam.subjectDetails.where(
      (item) => item.subjectName == subject,
    );

    if (config.isNotEmpty) {
      return config.first.maxMarks.toDouble();
    }

    return exam.maxMarks.toDouble();
  }

  TextEditingController _ctrlFor(
    String classRoomId,
    String studentId,
    String subject,
    double? initial,
  ) {
    final key = '$classRoomId|$studentId|$subject';

    return _controllers.putIfAbsent(
      key,
      () => TextEditingController(
        text: initial == null
            ? ''
            : initial.toStringAsFixed(
                initial % 1 == 0 ? 0 : 1,
              ),
      ),
    );
  }

  List<ExamStudentMarks> _filteredStudents(
    ExamDetailModel exam,
  ) {
    final query = _searchQuery.trim().toLowerCase();

    if (query.isEmpty) return exam.students;

    return exam.students.where((student) {
      return student.name.toLowerCase().contains(query) ||
          (student.admissionNo ?? '')
              .toLowerCase()
              .contains(query) ||
          (student.rollNo ?? '')
              .toLowerCase()
              .contains(query);
    }).toList();
  }

  void _showMessage(
    String message, {
    bool error = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            error ? Colors.red.shade700 : _examPrimary,
      ),
    );
  }

  // =========================================================
  // SUBJECT VERIFICATION HELPERS
  // =========================================================

  bool _areAllSubjectsVerified(ExamDetailModel exam) {
    if (exam.subjectDetails.isEmpty) return false;

    return exam.subjectDetails.every(
      (subject) =>
          subject.status.trim().toUpperCase() == 'VERIFIED',
    );
  }

  List<String> _pendingSubjects(ExamDetailModel exam) {
    return exam.subjectDetails
        .where(
          (subject) =>
              subject.status.trim().toUpperCase() != 'VERIFIED',
        )
        .map((subject) => subject.subjectName)
        .toList();
  }

  // =========================================================
  // REFRESH
  // =========================================================

  void _refreshClass(ExamDetailModel exam) {
    ref.invalidate(
      examClassDetailProvider(
        ExamClassParams(
          examId: exam.id,
          classRoomId: exam.classRoomId,
        ),
      ),
    );

    ref.invalidate(
      examClassAnalyticsProvider(
        ExamAnalyticsParams(
          examId: exam.id,
          classRoomId: exam.classRoomId,
        ),
      ),
    );

    ref.invalidate(examClassesProvider(exam.id));
    ref.invalidate(examsListProvider);
  }

  // =========================================================
  // SUBMIT FOR VERIFICATION
  // =========================================================

  Future<void> _submitSubjectForVerification(
    ExamDetailModel exam,
    String subjectId,
    String subjectName,
  ) async {
    if (_saving || exam.published) return;

    setState(() => _saving = true);

    try {
      await ref
          .read(examsRepositoryProvider)
          .submitSubjectForVerification(
            examId: exam.id,
            subjectId: subjectId,
          );

      _refreshClass(exam);

      _showMessage(
        '$subjectName submitted for verification',
      );
    } catch (e) {
      _showMessage(
        'Submission failed: $e',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // =========================================================
  // VERIFY SUBJECT
  // =========================================================

  Future<void> _verifySubject(
    ExamDetailModel exam,
    String subjectId,
  ) async {
    if (_saving || exam.published) return;

    setState(() => _saving = true);

    try {
      await ref.read(examsRepositoryProvider).verifySubject(
            examId: exam.id,
            subjectId: subjectId,
          );

      _refreshClass(exam);

      _showMessage('Subject verified successfully');
    } catch (e) {
      _showMessage(
        'Subject verification failed: $e',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // =========================================================
  // RETURN SUBJECT
  // =========================================================

  Future<void> _returnSubject(
    ExamDetailModel exam,
    String subjectId,
  ) async {
    if (_saving || exam.published) return;

    final reasonController = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text('Return Subject Marks'),
        content: TextField(
          controller: reasonController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason for returning',
            hintText: 'Enter corrections required',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _examPrimary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(
                ctx,
                reasonController.text.trim(),
              );
            },
            child: const Text('Return to teacher'),
          ),
        ],
      ),
    );

    reasonController.dispose();

    if (reason == null || reason.isEmpty || !mounted) {
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(examsRepositoryProvider).returnSubject(
            examId: exam.id,
            subjectId: subjectId,
            reason: reason,
          );

      _refreshClass(exam);

      _showMessage('Subject returned to teacher');
    } catch (e) {
      _showMessage('$e', error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // =========================================================
  // SAVE MARKS
  // =========================================================

  Future<void> _saveMarks(
    ExamDetailModel exam,
    List<String> subjects,
  ) async {
    if (_saving) return;

    if (exam.published) {
      _showMessage(
        'This class is published. Marks cannot be edited.',
        error: true,
      );
      return;
    }

    if (exam.students.isEmpty || subjects.isEmpty) {
      _showMessage(
        'Students or subjects are not available.',
        error: true,
      );
      return;
    }

    final marks = <Map<String, dynamic>>[];

    for (final student in exam.students) {
      for (final subject in subjects) {
        if (student.absentSubjects.contains(subject)) {
          marks.add({
            'studentProfileId': student.studentProfileId,
            'subject': subject,
            'marksObtained': 0,
            'isAbsent': true,
            'maxMarks': _maxMarksForSubject(exam, subject),
          });
          continue;
        }

        final key =
            '${exam.classRoomId}|${student.studentProfileId}|$subject';

        final controller = _controllers[key];

        final text = controller != null
            ? controller.text.trim()
            : (student.marks[subject]?.toString() ?? '').trim();

        if (text.isEmpty) {
          _showMessage(
            'Missing marks: ${student.name} - $subject. '
            'Enter marks for every student before saving.',
            error: true,
          );
          return;
        }

        final value = double.tryParse(text);

        if (value == null || !value.isFinite) {
          _showMessage(
            'Invalid marks for ${student.name} - $subject',
            error: true,
          );
          return;
        }

        final maxMarks = _maxMarksForSubject(
          exam,
          subject,
        );

        if (value < 0 || value > maxMarks) {
          _showMessage(
            '${student.name}: $subject marks must be '
            'between 0 and $maxMarks',
            error: true,
          );
          return;
        }

        marks.add({
          'studentProfileId': student.studentProfileId,
          'subject': subject,
          'marksObtained': value,
          'maxMarks': maxMarks,
          'isAbsent': false,
        });
      }
    }

    if (marks.isEmpty) {
      _showMessage(
        'No marks available to save.',
        error: true,
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(examsRepositoryProvider).enterMarks(
            examId: exam.id,
            classRoomId: exam.classRoomId,
            marks: marks,
          );

      _refreshClass(exam);

      _showMessage(
        'Successfully saved all ${marks.length} marks.',
      );
    } catch (e) {
      _showMessage('$e', error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // =========================================================
  // PUBLISH / UNPUBLISH
  // =========================================================

  Future<void> _togglePublish(
    ExamDetailModel exam,
  ) async {
    if (_saving) return;

    final publish = !exam.published;

    // Do not allow publishing before every subject is verified.
    if (publish) {
      final missingMarks = <String>[];
      for (final student in exam.students) {
        for (final subject in _subjectsFor(exam)) {
          if (student.absentSubjects.contains(subject)) continue;
          final mark = student.marks[subject];
          if (mark == null ||
              mark < 0 ||
              mark > _maxMarksForSubject(exam, subject)) {
            missingMarks.add('${student.name} — $subject');
          }
        }
      }
      if (missingMarks.isNotEmpty) {
        await _showMissingMarksDialog(missingMarks);
        return;
      }

      if (exam.subjectDetails.isEmpty) {
        _showMessage(
          'Cannot publish: no subject verification records found.',
          error: true,
        );
        return;
      }

      if (!_areAllSubjectsVerified(exam)) {
        final pending = _pendingSubjects(exam);

        _showMessage(
          'Cannot publish. Pending verification: ${pending.join(', ')}',
          error: true,
        );
        return;
      }
    }

    final theme = ref.read(themeTokensProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Text(
          publish ? 'Publish this class?' : 'Unpublish this class?',
          style: TextStyle(color: theme.textPrimary),
        ),
        content: Text(
          publish
              ? 'All subjects are verified. Students and parents of this class will be able to see their results.'
              : 'Results for this class will be hidden from students and parents.',
          style: TextStyle(color: theme.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: theme.textMuted),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _examPrimary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              publish ? 'Publish' : 'Unpublish',
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);

    try {
      final repository = ref.read(examsRepositoryProvider);

      if (publish) {
        await repository.publishClass(
          examId: exam.id,
          classRoomId: exam.classRoomId,
        );
      } else {
        await repository.unpublishClass(
          examId: exam.id,
          classRoomId: exam.classRoomId,
        );
      }

      _refreshClass(exam);

      _showMessage(
        publish
            ? 'Class examination published successfully'
            : 'Class examination unpublished successfully',
      );
    } catch (e) {
      _showMessage('$e', error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _showMissingMarksDialog(List<String> missingMarks) async {
    final theme = ref.read(themeTokensProvider);
    final editMarks = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.surface,
        title: Text(
          'Marks need attention',
          style: TextStyle(color: theme.textPrimary),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'These students have no mark or Absent status. Complete them in the Marks Register before publishing.',
                style: TextStyle(color: theme.textMuted),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: missingMarks.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '• ${missingMarks[index]}',
                      style: TextStyle(color: theme.textPrimary),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Edit marks'),
          ),
        ],
      ),
    );
    final registerContext = _marksRegisterKey.currentContext;
    if (editMarks == true && mounted && registerContext != null) {
      await Scrollable.ensureVisible(
        registerContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  // =========================================================
  // ASSIGN TEACHER
  // =========================================================

  Future<void> _assignSubjectTeacher(
    ExamDetailModel exam,
    ExamSubjectWorkflowModel subject,
  ) async {
    if (exam.published || _saving) {
      _showMessage(
        'Cannot change teacher after publishing this class',
        error: true,
      );
      return;
    }

    try {
      final teachers =
          await ref.read(teachersListProvider.future);

      if (!mounted) return;

      final activeTeachers = teachers
          .where(
            (teacher) =>
                teacher.status.toUpperCase() == 'ACTIVE' &&
                teacher.userId.isNotEmpty,
          )
          .toList();

      if (activeTeachers.isEmpty) {
        _showMessage(
          'No active teachers available',
          error: true,
        );
        return;
      }

      String selectedTeacherId =
          activeTeachers.any(
            (teacher) => teacher.userId == subject.teacherId,
          )
              ? subject.teacherId!
              : '';

      final selectedId = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(
                  'Assign ${subject.subjectName} Teacher',
                ),
                content: SizedBox(
                  width: 380,
                  height: 350,
                  child: ListView(
                    children: [
                      RadioListTile<String>(
                        activeColor: _examPrimary,
                        value: '',
                        groupValue: selectedTeacherId,
                        title: const Text('Unassigned'),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedTeacherId = value!;
                          });
                        },
                      ),
                      const Divider(),
                      ...activeTeachers.map((teacher) {
                        return RadioListTile<String>(
                          activeColor: _examPrimary,
                          value: teacher.userId,
                          groupValue: selectedTeacherId,
                          title: Text(teacher.name),
                          subtitle: Text(teacher.email),
                          onChanged: (value) {
                            setDialogState(() {
                              selectedTeacherId = value!;
                            });
                          },
                        );
                      }),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _examPrimary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.pop(
                        dialogContext,
                        selectedTeacherId,
                      );
                    },
                    child: const Text('Save Assignment'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (selectedId == null || !mounted) return;

      setState(() => _saving = true);

      try {
        await ref.read(examsRepositoryProvider)
            .assignSubjectTeacher(
          examId: exam.id,
          subjectId: subject.id,
          teacherId: selectedId.isEmpty ? null : selectedId,
        );

        _refreshClass(exam);

        _showMessage(
          selectedId.isEmpty
              ? 'Teacher assignment removed'
              : 'Teacher assigned successfully',
        );
      } finally {
        if (mounted) {
          setState(() => _saving = false);
        }
      }
    } catch (e) {
      _showMessage('$e', error: true);
    }
  }

  // =========================================================
  // MAIN BUILD
  // FIXED HEADER + FIXED CLASS SELECTOR
  // SCROLLABLE CONTENT
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeTokensProvider);

    final classesAsync =
        ref.watch(examClassesProvider(widget.examId));

    return Scaffold(
      backgroundColor: _pageBackground,
      body: SafeArea(
        child: classesAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(
              color: _examPrimary,
            ),
          ),
          error: (error, stack) =>
              _errorState(theme, error),
          data: (response) {
            final classes = _extractClasses(response);

            if (classes.isEmpty) {
              return _emptyClassesState(theme);
            }

            final selectedClassId =
                _resolveSelectedClass(classes);

            if (selectedClassId == null ||
                selectedClassId.isEmpty) {
              return _emptyClassesState(theme);
            }

            final params = ExamClassParams(
              examId: widget.examId,
              classRoomId: selectedClassId,
            );

            final detailAsync = ref.watch(
              examClassDetailProvider(params),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                detailAsync.when(
                  loading: () => Container(
                    height: 65,
                    color: _examPrimary,
                    child: const Center(
                      child: SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      ),
                    ),
                  ),
                  error: (error, stack) =>
                      const SizedBox.shrink(),
                  data: (exam) => _header(theme, exam),
                ),

                _classSelector(
                  theme,
                  classes,
                  selectedClassId,
                ),

                Expanded(
                  child: detailAsync.when(
                    loading: () => Center(
                      child: CircularProgressIndicator(
                        color: _examPrimary,
                      ),
                    ),
                    error: (error, stack) =>
                        _errorState(theme, error),
                    data: (exam) {
                      final subjects = _subjectsFor(exam);
                      final students =
                          _filteredStudents(exam);

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          return Scrollbar(
                            controller: _pageScrollController,
                            thumbVisibility: true,
                            trackVisibility: true,
                            thickness: 6,
                            radius: const Radius.circular(10),
                            child: SingleChildScrollView(
                              controller: _pageScrollController,
                              physics:
                                  const AlwaysScrollableScrollPhysics(
                                parent: ClampingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _subjectWorkflowSection(
                                      theme,
                                      exam,
                                    ),

                                    _marksToolbar(
                                      theme,
                                      exam,
                                      students.length,
                                    ),

                                    if (students.isEmpty)
                                      SizedBox(
                                        height: 250,
                                        child: _emptyStudentsState(
                                          theme,
                                        ),
                                      )
                                    else
                                      KeyedSubtree(
                                        key: _marksRegisterKey,
                                        child: _marksTable(
                                          theme,
                                          exam,
                                          students,
                                          subjects,
                                        ),
                                      ),

                                    const SizedBox(height: 30),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // =========================================================
  // CLASS SELECTOR
  // =========================================================

  Widget _classSelector(
    ThemeTokens theme,
    List<Map<String, dynamic>> classes,
    String selectedClassId,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      color: Colors.white,
      child: Row(
        children: [
          Icon(
            Icons.school_outlined,
            color: _examPrimary,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonFormField<String>(
              value: selectedClassId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Select Class',
                labelStyle: TextStyle(
                  color: theme.textMuted,
                  fontSize: 12,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: Color(0xFFE5E7EB),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: _examPrimary,
                    width: 1.5,
                  ),
                ),
              ),
              items: classes.map((item) {
                final id = _classId(item);

                return DropdownMenuItem<String>(
                  value: id,
                  child: Text(
                    _className(item),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                );
              }).toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() {
                        _selectedClassRoomId = value;
                        _searchQuery = '';
                        _searchController.clear();
                      });

                      if (_pageScrollController.hasClients) {
                        _pageScrollController.jumpTo(0);
                      }
                    },
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: _examPrimary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '${classes.length} Classes',
              style: TextStyle(
                color: _examPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // EXAM HEADER
  // =========================================================

  Widget _header(
    ThemeTokens theme,
    ExamDetailModel exam,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exam.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Class ${exam.classLabel} • '
                      '${DateFormat.yMMMd().format(exam.startDate)} - '
                      '${DateFormat.yMMMd().format(exam.endDate)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _statusBadge(
                exam.published ? 'PUBLISHED' : 'DRAFT',
                exam.published
                    ? Colors.green
                    : Colors.orange,
              ),
            ],
          ),

          const SizedBox(height: 16),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pill(
                theme,
                Icons.grade_outlined,
                'Max ${exam.maxMarks}',
              ),
              _pill(
                theme,
                Icons.check_circle_outline,
                'Pass ${exam.passMarks}',
              ),
              _pill(
                theme,
                Icons.groups_outlined,
                '${exam.students.length} Students',
              ),
              _pill(
                theme,
                Icons.menu_book_outlined,
                '${_subjectsFor(exam).length} Subjects',
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _saving || exam.published
                      ? null
                      : () => _saveMarks(
                            exam,
                            _subjectsFor(exam),
                          ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _examPrimary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        _examPrimary.withValues(alpha: 0.4),
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  icon: const Icon(
                    Icons.save_rounded,
                    size: 17,
                  ),
                  label: const Text(
                    'Save Marks',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _togglePublish(exam),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _examPrimary,
                    side: BorderSide(
                      color: _examPrimary,
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  icon: Icon(
                    exam.published
                        ? Icons.visibility_off_rounded
                        : Icons.publish_rounded,
                    size: 17,
                  ),
                  label: Text(
                    exam.published
                        ? 'Unpublish Class'
                        : 'Publish Class',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(ThemeTokens theme, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: theme.surfaceAlt,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _examPrimary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: theme.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // SUBJECT VERIFICATION
  // =========================================================

  Widget _subjectWorkflowSection(
    ThemeTokens theme,
    ExamDetailModel exam,
  ) {
    if (exam.subjectDetails.isEmpty) {
      return const SizedBox.shrink();
    }

    final verifiedCount = exam.subjectDetails
        .where(
          (s) => s.status.toUpperCase() == 'VERIFIED',
        )
        .length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      color: _pageBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.fact_check_rounded,
                color: _examPrimary,
                size: 21,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Subject Verification',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$verifiedCount/${exam.subjectDetails.length} verified',
                style: TextStyle(
                  color: _examPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: verifiedCount /
                  exam.subjectDetails.length,
              minHeight: 6,
              backgroundColor: Colors.grey.shade200,
              color: Colors.green,
            ),
          ),

          const SizedBox(height: 15),

          SizedBox(
            height: 245,
            child: Scrollbar(
              controller: _subjectScrollController,
              thumbVisibility: true,
              thickness: 4,
              child: ListView.separated(
                controller: _subjectScrollController,
                primary: false,
                scrollDirection: Axis.horizontal,
                physics:
                    const AlwaysScrollableScrollPhysics(),
                itemCount: exam.subjectDetails.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final subject =
                      exam.subjectDetails[index];

                  final status =
                      subject.status.toUpperCase();

                  final Color statusColor =
                      status == 'VERIFIED'
                          ? Colors.green
                          : status == 'SUBMITTED'
                              ? Colors.blue
                              : status == 'RETURNED'
                                  ? Colors.red
                                  : Colors.orange;

                  return Container(
                    width: 275,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: statusColor.withValues(
                          alpha: 0.25,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: 0.035,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                subject.subjectName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            _statusBadge(
                              status,
                              statusColor,
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        _smallInfo(
                          theme,
                          Icons.person_outline,
                          subject.teacherName ?? 'Not assigned',
                        ),

                        if (subject.examDate != null) ...[
                          const SizedBox(height: 8),
                          _smallInfo(
                            theme,
                            Icons.event_outlined,
                            '${DateFormat('dd MMM yyyy').format(subject.examDate!)}${subject.startTime != null && subject.endTime != null ? ' · ${subject.startTime}–${subject.endTime}' : ''}',
                          ),
                        ],

                        const SizedBox(height: 8),

                        _smallInfo(
                          theme,
                          Icons.grade_outlined,
                          'Maximum marks: ${subject.maxMarks}',
                        ),

                        const SizedBox(height: 10),

                        SizedBox(
                          width: double.infinity,
                          height: 32,
                          child: OutlinedButton.icon(
                            onPressed:
                                exam.published || _saving
                                    ? null
                                    : () =>
                                        _assignSubjectTeacher(
                                          exam,
                                          subject,
                                        ),
                            icon: Icon(
                              subject.teacherId == null
                                  ? Icons.person_add_alt_1
                                  : Icons.edit_outlined,
                              size: 14,
                            ),
                            label: Text(
                              subject.teacherId == null
                                  ? 'Assign Teacher'
                                  : 'Change Teacher',
                              style: const TextStyle(
                                fontSize: 11,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _examPrimary,
                              side: BorderSide(
                                color: _examPrimary,
                              ),
                              visualDensity:
                                  VisualDensity.compact,
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        _buildSubjectAction(
                          theme,
                          exam,
                          subject,
                          status,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // SUBJECT STATUS ACTIONS
  // =========================================================

  Widget _buildSubjectAction(
    ThemeTokens theme,
    ExamDetailModel exam,
    ExamSubjectWorkflowModel subject,
    String status,
  ) {
    if (status == 'SUBMITTED') {
      return Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 32,
              child: FilledButton.icon(
                onPressed: _saving || exam.published
                    ? null
                    : () => _verifySubject(
                          exam,
                          subject.id,
                        ),
                icon: const Icon(
                  Icons.verified_outlined,
                  size: 15,
                ),
                label: const Text(
                  'Verify',
                  style: TextStyle(fontSize: 11),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 32,
              child: OutlinedButton.icon(
                onPressed: _saving || exam.published
                    ? null
                    : () => _returnSubject(
                          exam,
                          subject.id,
                        ),
                icon: const Icon(
                  Icons.undo_rounded,
                  size: 14,
                ),
                label: const Text(
                  'Return',
                  style: TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(
                    color: Colors.red,
                  ),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (status == 'VERIFIED') {
      return const Row(
        children: [
          Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 16,
          ),
          SizedBox(width: 7),
          Expanded(
            child: Text(
              'Verified successfully',
              style: TextStyle(
                color: Colors.green,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    if (status == 'RETURNED') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Returned — correct marks, then resubmit',
            style: TextStyle(
              color: Colors.red,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 32,
            child: FilledButton.icon(
              onPressed: _saving || exam.published
                  ? null
                  : () => _submitSubjectForVerification(
                        exam,
                        subject.id,
                        subject.subjectName,
                      ),
              icon: const Icon(
                Icons.send_rounded,
                size: 14,
              ),
              label: const Text(
                'Submit Again',
                style: TextStyle(fontSize: 11),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 32,
      child: FilledButton.icon(
        onPressed: _saving || exam.published
            ? null
            : () => _submitSubjectForVerification(
                  exam,
                  subject.id,
                  subject.subjectName,
                ),
        icon: const Icon(
          Icons.send_rounded,
          size: 14,
        ),
        label: const Text(
          'Submit for Verification',
          style: TextStyle(fontSize: 11),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: _examPrimary,
          foregroundColor: Colors.white,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  // =========================================================
  // SMALL INFO
  // =========================================================

  Widget _smallInfo(
    ThemeTokens theme,
    IconData icon,
    String value,
  ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 14,
          color: theme.textMuted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.textMuted,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // STATUS BADGE
  // =========================================================

  Widget _statusBadge(
    String label,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // =========================================================
  // MARKS TOOLBAR
  // =========================================================

  Widget _marksToolbar(
    ThemeTokens theme,
    ExamDetailModel exam,
    int visibleCount,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      color: _pageBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Student Marks Entry',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$visibleCount / ${exam.students.length} students',
                style: TextStyle(
                  color: theme.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _searchQuery = value);
            },
            decoration: InputDecoration(
              hintText:
                  'Search student, admission number or roll number',
              hintStyle: TextStyle(
                color: theme.textMuted,
                fontSize: 12,
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: _examPrimary,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: _examPrimary,
                      ),
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFFE5E7EB),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFFE5E7EB),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: _examPrimary,
                  width: 1.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: theme.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  exam.published
                      ? 'This class is published. Marks editing is locked.'
                      : 'Enter marks for every student within each subject maximum.',
                  style: TextStyle(
                    color: theme.textMuted,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MARKS TABLE
  // =========================================================

  Widget _marksTable(
    ThemeTokens theme,
    ExamDetailModel exam,
    List<ExamStudentMarks> students,
    List<String> subjects,
  ) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.table_chart_rounded,
                  color: _examPrimary,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Text(
                  'Marks Register',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                Text(
                  '${students.length} students',
                  style: TextStyle(
                    color: theme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          Scrollbar(
            controller: _marksHorizontalController,
            thumbVisibility: true,
            thickness: 6,
            radius: const Radius.circular(10),
            scrollbarOrientation:
                ScrollbarOrientation.bottom,
            child: SingleChildScrollView(
              controller: _marksHorizontalController,
              primary: false,
              scrollDirection: Axis.horizontal,
              physics:
                  const AlwaysScrollableScrollPhysics(),
              child: DataTable(
                headingRowColor:
                    WidgetStatePropertyAll(
                  _examPrimary,
                ),
                dataRowMinHeight: 65,
                dataRowMaxHeight: 75,
                columnSpacing: 22,
                horizontalMargin: 16,
                headingTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
                dataTextStyle: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 12,
                ),
                columns: [
                  const DataColumn(
                    label: Text('Student'),
                  ),
                  ...subjects.map(
                    (subject) => DataColumn(
                      label: Text(subject),
                    ),
                  ),
                  const DataColumn(
                    label: Text('Report Card'),
                  ),
                ],
                rows: students.map((student) {
                  return DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 155,
                          child: Column(
                            mainAxisAlignment:
                                MainAxisAlignment.center,
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                student.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if ((student.admissionNo ?? '')
                                  .trim()
                                  .isNotEmpty)
                                Text(
                                  'Adm: ${student.admissionNo}',
                                  style: TextStyle(
                                    color: theme.textMuted,
                                    fontSize: 10,
                                  ),
                                ),
                              if ((student.rollNo ?? '')
                                  .trim()
                                  .isNotEmpty)
                                Text(
                                  'Roll: ${student.rollNo}',
                                  style: TextStyle(
                                    color: theme.textMuted,
                                    fontSize: 10,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      ...subjects.map((subject) {
                        final controller = _ctrlFor(
                          exam.classRoomId,
                          student.studentProfileId,
                          subject,
                          student.marks[subject],
                        );

                        final maxMarks =
                            _maxMarksForSubject(exam, subject);

                        if (student.absentSubjects.contains(subject)) {
                          return DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Absent',
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          );
                        }

                        return DataCell(
                          SizedBox(
                            width: 82,
                            child: TextField(
                              controller: controller,
                              enabled:
                                  !_saving && !exam.published,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              style: TextStyle(
                                color: theme.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: '/$maxMarks',
                                hintStyle: TextStyle(
                                  color: theme.textMuted,
                                  fontSize: 10,
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                contentPadding:
                                    const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE5E7EB),
                                  ),
                                ),
                                enabledBorder:
                                    OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE5E7EB),
                                  ),
                                ),
                                focusedBorder:
                                    OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: _examPrimary,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),

                      DataCell(
                        IconButton(
                          tooltip: 'View report card',
                          onPressed: () {
                            context.push(
                              '/admin/exams/${exam.id}/report-card/${student.studentProfileId}',
                            );
                          },
                          icon: Icon(
                            Icons.receipt_long_rounded,
                            color: _examPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // EMPTY STUDENTS
  // =========================================================

  Widget _emptyStudentsState(ThemeTokens theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_search_rounded,
              size: 48,
              color: _examPrimary,
            ),
            const SizedBox(height: 12),
            Text(
              _searchQuery.isEmpty
                  ? 'No students available'
                  : 'No matching students',
              style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _searchQuery.isEmpty
                  ? 'Students assigned to this class will appear here.'
                  : 'Try searching with another name or number.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // EMPTY CLASSES
  // =========================================================

  Widget _emptyClassesState(ThemeTokens theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.school_outlined,
              size: 48,
              color: _examPrimary,
            ),
            const SizedBox(height: 12),
            Text(
              'No classes assigned',
              style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'No classes are currently associated with this examination.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: () {
                ref.invalidate(
                  examClassesProvider(widget.examId),
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: _examPrimary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // ERROR STATE
  // =========================================================

  Widget _errorState(
    ThemeTokens theme,
    Object error,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: _examPrimary,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to load examination',
              style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _examPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                ref.invalidate(
                  examClassesProvider(widget.examId),
                );
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
