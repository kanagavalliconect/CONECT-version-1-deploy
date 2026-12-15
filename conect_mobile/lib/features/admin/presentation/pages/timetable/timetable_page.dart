import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../data/models/class_room_model.dart';
import '../../../data/models/teacher_model.dart';
import '../../../data/models/timetable_model.dart';
import '../../../data/models/subject_model.dart';
import '../../providers/students_provider.dart';
import '../../providers/subjects_provider.dart';
import '../../providers/teachers_provider.dart';
import '../../providers/timetable_provider.dart';

class TimetablePage extends ConsumerStatefulWidget {
  const TimetablePage({super.key});

  @override
  ConsumerState<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends ConsumerState<TimetablePage> {
  ThemeTokens get _tokens => ref.read(themeTokensProvider);
  Color get _primary => _tokens.primary;
  Color get _surface => _tokens.surface;
  Color get _text => _tokens.textPrimary;
  Color get _muted => _tokens.textMuted;
  Color get _border => _tokens.border;
  Color get _lightMaroon =>
      Color.alphaBlend(_primary.withValues(alpha: 0.07), _surface);

  String? _selectedClassId;
  String? _selectedTeacherId;
  String? _selectedAcademicYear;
  ClassSubjectModel? _selectedSubject;
  String? _workingClassId;
  List<TimetableModel>? _workingEntries;
  Map<String, int> _weeklyRequirements = {};
  List<int> _workingDays = [1, 2, 3, 4, 5, 6];
  int _periodsPerDay = 8;
  int _periodDuration = 45;
  TimeOfDay _dayStartTime = const TimeOfDay(hour: 9, minute: 0);
  List<Map<String, dynamic>> _breaks = [
    {'afterPeriod': 2, 'duration': 15, 'label': 'Break'},
    {'afterPeriod': 4, 'duration': 40, 'label': 'Lunch'},
  ];
  bool _savingPlan = false;
  bool _hasUnsavedChanges = false;
  final int _selectedDay = DateTime.now().weekday.clamp(1, 7);
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _verticalGridController = ScrollController();
  final ScrollController _horizontalGridController = ScrollController();
  String _searchQuery = '';

  static const List<String> _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _verticalGridController.dispose();
    _horizontalGridController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final classesAsync = ref.watch(classesProvider);
    final teachersAsync = ref.watch(teachersListProvider);
    final timetableAsync = ref.watch(timetableListProvider(_selectedClassId));
    final configurationAsync = _selectedClassId == null
        ? null
        : ref.watch(timetableConfigurationProvider(_selectedClassId!));
    final classSubjectsAsync = _selectedClassId == null
        ? null
        : ref.watch(classSubjectsProvider(_selectedClassId!));

    final classes = classesAsync.valueOrNull ?? [];
    final teachers = teachersAsync.valueOrNull ?? [];
    final screenWidth = MediaQuery.sizeOf(context).width;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Timetable Management',
          style: TextStyle(
            fontSize: screenWidth < 600 ? 21 : 25,
            fontWeight: FontWeight.bold,
            color: _text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Manage class schedules and teacher assignments.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
      ],
    );

    final configureAction = IconButton(
      tooltip: 'Configure periods and times',
      onPressed: _showConfigSheet,
      style: IconButton.styleFrom(
        backgroundColor: _lightMaroon,
        foregroundColor: _primary,
      ),
      icon: const Icon(Icons.tune_rounded),
    );

    final addPeriodAction = FilledButton.icon(
      onPressed: classesAsync.hasValue
          ? () => _showEditor(classes: classes, teachers: teachers)
          : null,
      style: FilledButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: _primary.withValues(alpha: 0.4),
        disabledForegroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
      icon: const Icon(Icons.add, size: 19),
      label: const Text(
        'Add Period',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );

    if (_selectedClassId != null &&
        configurationAsync?.hasValue == true &&
        _workingClassId != _selectedClassId) {
      final loaded = configurationAsync!.valueOrNull!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _selectedClassId != loaded.classRoomId) return;
        setState(() {
          _hasUnsavedChanges = false;
          _workingClassId = loaded.classRoomId;
          _workingEntries = List.of(loaded.allocations);
          _workingDays = List.of(loaded.workingDays);
          final config = loaded.configuration;
          _periodsPerDay = (config['periodsPerDay'] as num?)?.toInt() ?? 8;
          _periodDuration = (config['periodDuration'] as num?)?.toInt() ?? 45;
          final start =
              (config['dayStartTime'] ?? '09:00').toString().split(':');
          if (start.length == 2) {
            _dayStartTime = TimeOfDay(
              hour: int.tryParse(start[0]) ?? 9,
              minute: int.tryParse(start[1]) ?? 0,
            );
          }
          _breaks = ((config['breaks'] as List?) ?? const [])
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
          final rawRequirements =
              config['weeklyRequirements'] as Map? ?? const {};
          _weeklyRequirements = {
            for (final entry in rawRequirements.entries)
              if (entry.value is num && (entry.value as num).toInt() > 0)
                entry.key.toString(): (entry.value as num).toInt(),
          };
        });
      });
    }

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _hasUnsavedChanges) _confirmDiscardChanges();
      },
      child: Container(
        color: tokens.background,
        padding: EdgeInsets.all(
          screenWidth < 600 ? 12 : screenWidth < 1000 ? 18 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 640) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleBlock,
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [configureAction, addPeriodAction],
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: titleBlock),
                            configureAction,
                            const SizedBox(width: 8),
                            addPeriodAction,
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // Class filter
                    _panel(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          Container(
                            height: 38,
                            width: 38,
                            decoration: BoxDecoration(
                              color: _lightMaroon,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              Icons.school_outlined,
                              color: _primary,
                              size: 20,
                            ),
                          ),
                          Text(
                            'Select Class',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _text,
                              fontSize: 13,
                            ),
                          ),
                          SizedBox(
                            width: _responsiveControlWidth(context, 190),
                            child: DropdownButtonFormField<String>(
                              value: _selectedAcademicYear,
                              isExpanded: true,
                              decoration: _inputDecoration('Academic year'),
                              items: classes
                                  .map((item) => item.academicYear)
                                  .where((year) => year.isNotEmpty)
                                  .toSet()
                                  .toList()
                                  .map((year) => DropdownMenuItem(
                                      value: year, child: Text(year)))
                                  .toList(),
                              onChanged: (year) async {
                                if (_hasUnsavedChanges &&
                                    !await _askDiscardChanges()) {
                                  return;
                                }
                                final matching = classes
                                    .where((item) => item.academicYear == year)
                                    .toList();
                                setState(() {
                                  _hasUnsavedChanges = false;
                                  _selectedAcademicYear = year;
                                  _selectedClassId = matching.length == 1
                                      ? matching.first.id
                                      : null;
                                  _workingClassId = null;
                                  _workingEntries = null;
                                });
                              },
                            ),
                          ),
                          SizedBox(
                            width: _responsiveControlWidth(context, 240),
                            child: classesAsync.when(
                              loading: () => LinearProgressIndicator(
                                color: _primary,
                              ),
                              error: (error, stack) => Text(
                                'Could not load classes: $error',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                              data: (items) => DropdownButtonFormField<String?>(
                                value: _selectedClassId,
                                isExpanded: true,
                                decoration: _inputDecoration('Class · section'),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('All Classes'),
                                  ),
                                  ...items
                                      .where((item) =>
                                          _selectedAcademicYear == null ||
                                          item.academicYear ==
                                              _selectedAcademicYear)
                                      .map(
                                        (classRoom) =>
                                            DropdownMenuItem<String?>(
                                          value: classRoom.id,
                                          child: Text(classRoom.label),
                                        ),
                                      ),
                                ],
                                onChanged: (value) async {
                                  if (_hasUnsavedChanges &&
                                      !await _askDiscardChanges()) {
                                    return;
                                  }
                                  setState(() {
                                    _hasUnsavedChanges = false;
                                    _selectedClassId = value;
                                    _selectedAcademicYear = items
                                            .where((item) => item.id == value)
                                            .map((item) => item.academicYear)
                                            .firstOrNull ??
                                        _selectedAcademicYear;
                                    _workingClassId = null;
                                    _workingEntries = null;
                                    _weeklyRequirements = {};
                                    _selectedSubject = null;
                                  });
                                },
                              ),
                            ),
                          ),
                          SizedBox(
                            width: _responsiveControlWidth(context, 220),
                            child: DropdownButtonFormField<String?>(
                              value: _selectedTeacherId,
                              isExpanded: true,
                              decoration: _inputDecoration('Teacher view'),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('All teachers'),
                                ),
                                ...teachers
                                    .map((teacher) => DropdownMenuItem<String?>(
                                          value: teacher.userId,
                                          child: Text(teacher.name),
                                        )),
                              ],
                              onChanged: (value) =>
                                  setState(() => _selectedTeacherId = value),
                            ),
                          ),
                          SizedBox(
                            width: _responsiveControlWidth(context, 280),
                            child: TextField(
                              controller: _searchController,
                              onChanged: (value) => setState(() =>
                                  _searchQuery = value.trim().toLowerCase()),
                              decoration: _inputDecoration(
                                      'Search subject, class, teacher, room')
                                  .copyWith(
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _searchQuery.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: 'Clear search',
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                        icon: const Icon(Icons.close_rounded),
                                      ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Refresh timetable',
                            onPressed: () {
                              setState(() {
                                _workingClassId = null;
                                _workingEntries = null;
                              });
                              ref.invalidate(
                                  timetableListProvider(_selectedClassId));
                              if (_selectedClassId != null) {
                                ref.invalidate(timetableConfigurationProvider(
                                    _selectedClassId!));
                              }
                              ref.invalidate(classesProvider);
                              ref.invalidate(teachersListProvider);
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: _lightMaroon,
                              foregroundColor: _primary,
                            ),
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                    ),

                    if (_selectedClassId != null &&
                        classSubjectsAsync != null) ...[
                      const SizedBox(height: 12),
                      classSubjectsAsync.when(
                        loading: () => LinearProgressIndicator(color: _primary),
                        error: (error, stack) => _panel(
                          child: Text(
                              'Could not load this class\'s subjects: $error',
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 12)),
                        ),
                        data: (subjects) => _subjectPalette(subjects, teachers),
                      ),
                    ],

                    if (_selectedClassId != null) ...[
                      const SizedBox(height: 12),
                      _configurationBar(),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final hint = _selectedSubject == null
                          ? 'Drag a subject into a slot, or move an existing period'
                          : 'Selected: ${_selectedSubject!.subjectName} · tap a slot';
                      final heading = Text(
                        'Weekly timetable',
                        style: TextStyle(
                          color: _text,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      );
                      if (constraints.maxWidth < 700) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading,
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(Icons.open_with_rounded,
                                      size: 17, color: _primary),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    hint,
                                    style: TextStyle(
                                        color: _muted, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: heading),
                          Icon(Icons.open_with_rounded,
                              size: 17, color: _primary),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              hint,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: TextStyle(color: _muted, fontSize: 12),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // Timetable entries
                  Expanded(
                    child: timetableAsync.when(
                      loading: () => Center(
                        child: CircularProgressIndicator(color: _primary),
                      ),
                      error: (error, stack) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: _primary,
                              size: 42,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              error.toString(),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _muted),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => ref.invalidate(
                                timetableListProvider(_selectedClassId),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: _primary,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                      data: (entries) {
                        if (_selectedClassId != null &&
                            configurationAsync != null) {
                          if (configurationAsync.isLoading ||
                              _workingClassId != _selectedClassId) {
                            return Center(
                                child:
                                    CircularProgressIndicator(color: _primary));
                          }
                          if (configurationAsync.hasError) {
                            return Center(
                                child: Text(
                                    'Could not load timetable setup: ${configurationAsync.error}',
                                    style: const TextStyle(color: Colors.red)));
                          }
                        }
                        final activeEntries = _selectedClassId == null
                            ? entries
                            : (_workingEntries ??
                                configurationAsync?.valueOrNull?.allocations ??
                                entries);
                        final filteredEntries = activeEntries
                            .where((entry) =>
                                _selectedTeacherId == null ||
                                entry.teacherId == _selectedTeacherId)
                            .where((entry) => _matchesSearch(entry, teachers))
                            .toList()
                          ..sort((a, b) {
                            final dayCompare =
                                a.dayOfWeek.compareTo(b.dayOfWeek);
                            return dayCompare != 0
                                ? dayCompare
                                : a.period.compareTo(b.period);
                          });

                        return _weekGrid(filteredEntries, classes, teachers);
                      },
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

  Future<void> _confirmDiscardChanges() async {
    final discard = await _askDiscardChanges();
    if (discard && mounted) {
      setState(() => _hasUnsavedChanges = false);
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    }
  }

  Future<bool> _askDiscardChanges() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard unsaved timetable changes?'),
            content:
                const Text('Save this timetable as a draft before leaving?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Stay here'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Leave without saving'),
              ),
            ],
          ),
        ) ??
        false;
  }

  bool _matchesSearch(TimetableModel entry, List<TeacherModel> teachers) {
    if (_searchQuery.isEmpty) return true;
    var teacherName = '';
    for (final teacher in teachers) {
      if (teacher.userId == entry.teacherId) {
        teacherName = teacher.name;
        break;
      }
    }
    return '${entry.subject} ${entry.classLabel} $teacherName ${entry.room ?? ''} ${entry.startTime} ${entry.endTime}'
        .toLowerCase()
        .contains(_searchQuery);
  }

  Widget _configurationBar() {
    final end = _defaultTimes(_periodsPerDay).$2;
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _configBadge(Icons.schedule_rounded, '$_periodsPerDay periods'),
              _configBadge(Icons.timelapse_rounded, '$_periodDuration min'),
              _configBadge(
                  Icons.login_rounded, _formatTimeOfDay(_dayStartTime)),
              _configBadge(Icons.logout_rounded, end),
              IconButton(
                tooltip: 'Configure timetable periods and times',
                onPressed: _showConfigSheet,
                style: IconButton.styleFrom(
                    backgroundColor: _lightMaroon, foregroundColor: _primary),
                icon: const Icon(Icons.tune_rounded),
              ),
              OutlinedButton.icon(
                onPressed: () => _exportTimetablePdf(
                  ref
                          .read(timetableListProvider(_selectedClassId))
                          .valueOrNull ??
                      const [],
                  ref.read(classesProvider).valueOrNull ?? const [],
                  ref.read(teachersListProvider).valueOrNull ?? const [],
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                label: const Text('Print / PDF'),
              ),
              OutlinedButton.icon(
                onPressed: _showVersionHistory,
                icon: const Icon(Icons.history_rounded, size: 17),
                label: const Text('History'),
              ),
              if (_savingPlan)
                SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _primary))
              else ...[
                OutlinedButton.icon(
                  onPressed: () => _savePlan(publish: false),
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Save draft'),
                ),
                FilledButton.icon(
                  onPressed: () => _savePlan(publish: true),
                  style: FilledButton.styleFrom(
                      backgroundColor: _primary, foregroundColor: Colors.white),
                  icon: const Icon(Icons.publish_rounded, size: 17),
                  label: const Text('Publish'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Working days',
                  style: TextStyle(
                      color: _text, fontSize: 11, fontWeight: FontWeight.w700)),
              ...List.generate(7, (index) {
                final day = index + 1;
                return FilterChip(
                  label: Text(_days[index].substring(0, 3)),
                  selected: _workingDays.contains(day),
                  onSelected: (selected) => setState(() {
                    _hasUnsavedChanges = true;
                    if (selected) {
                      _workingDays = [..._workingDays, day]..sort();
                    } else if (_workingDays.length > 1) {
                      _workingDays =
                          _workingDays.where((item) => item != day).toList();
                    }
                  }),
                  selectedColor: _lightMaroon,
                  checkmarkColor: _primary,
                  visualDensity: VisualDensity.compact,
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _configBadge(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
            color: _tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: _primary),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: _text, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );

  Future<void> _savePlan({required bool publish}) async {
    final classRoomId = _selectedClassId;
    final academicYear = _selectedAcademicYear;
    if (classRoomId == null || academicYear == null || academicYear.isEmpty) {
      _message('Select an academic year and class section first.');
      return;
    }
    if (publish) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Publish timetable?'),
          content: const Text(
              'This timetable will become visible to the selected class and assigned teachers.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Continue editing')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Publish')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    setState(() => _savingPlan = true);
    try {
      final config = <String, dynamic>{
        'periodsPerDay': _periodsPerDay,
        'periodDuration': _periodDuration,
        'dayStartTime': _formatTimeOfDay(_dayStartTime),
        'breaks': _breaks,
        'weeklyRequirements': _weeklyRequirements,
      };
      final entries = _workingEntries ??
          ref.read(timetableListProvider(classRoomId)).valueOrNull ??
          [];
      final repository = ref.read(timetableRepositoryProvider);
      if (publish) {
        await repository.publish(
          classRoomId: classRoomId,
          academicYear: academicYear,
          workingDays: _workingDays,
          configuration: config,
          allocations: entries,
        );
      } else {
        await repository.saveDraft(
          classRoomId: classRoomId,
          academicYear: academicYear,
          workingDays: _workingDays,
          configuration: config,
          allocations: entries,
        );
      }
      if (!mounted) return;
      ref.invalidate(timetableConfigurationProvider(classRoomId));
      ref.invalidate(timetableListProvider(classRoomId));
      _hasUnsavedChanges = false;
      _message(publish
          ? 'Timetable published successfully.'
          : 'Draft saved successfully.');
    } catch (error) {
      if (mounted) {
        _message('Could not ${publish ? 'publish' : 'save'} timetable: $error');
      }
    } finally {
      if (mounted) setState(() => _savingPlan = false);
    }
  }

  Future<void> _showVersionHistory() async {
    final classRoomId = _selectedClassId;
    if (classRoomId == null) return;
    final historyFuture = ref.read(timetableRepositoryProvider).history(
          classRoomId: classRoomId,
          academicYear: _selectedAcademicYear,
        );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Timetable versions'),
        content: SizedBox(
          width: math.min(420.0, MediaQuery.sizeOf(context).width * 0.9),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: historyFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 90,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Text(
                    'Could not load timetable history: ${snapshot.error}');
              }
              final versions = snapshot.data ?? const [];
              if (versions.isEmpty) return const Text('No saved versions yet.');
              return SizedBox(
                height: math.min(360, versions.length * 72).toDouble(),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: versions.length,
                  itemBuilder: (context, index) {
                    final version = versions[index];
                    final date = DateTime.tryParse(
                      (version['publishedAt'] ?? version['updatedAt'] ?? '')
                          .toString(),
                    );
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: _lightMaroon,
                        foregroundColor: _primary,
                        child: Text('v${version['version']}'),
                      ),
                      title: Text(
                          '${version['status']} · ${version['academicYear']}'),
                      subtitle: Text(date == null
                          ? 'Not published'
                          : MaterialLocalizations.of(context)
                              .formatMediumDate(date.toLocal())),
                    );
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportTimetablePdf(
    List<TimetableModel> entries,
    List<ClassRoomModel> classes,
    List<TeacherModel> teachers,
  ) async {
    final classId = _selectedClassId;
    var selectedEntries = classId == null
        ? entries
        : (_workingEntries ?? entries)
            .where((entry) => entry.classRoomId == classId)
            .toList();
    if (_selectedTeacherId != null) {
      selectedEntries = selectedEntries
          .where((entry) => entry.teacherId == _selectedTeacherId)
          .toList();
    }
    final classLabel = classes
            .where((item) => item.id == classId)
            .map((item) => item.label)
            .firstOrNull ??
        'All classes';
    final schoolName = ref.read(authProvider).user?.schoolName?.trim();
    final printableSchoolName =
        schoolName == null || schoolName.isEmpty ? 'School' : schoolName;
    final visibleDays =
        classId == null ? List.generate(7, (index) => index + 1) : _workingDays;
    final maxPeriod = math
        .max(
          _periodsPerDay,
          selectedEntries.fold<int>(
              0, (max, item) => math.max(max, item.period).toInt()),
        )
        .toInt();
    final document = pw.Document();
    final brand = PdfColor.fromInt(_primary.toARGB32());
    const margin = 28.0;
    final periodColumnWidth = visibleDays.length >= 7 ? 66.0 : 72.0;
    final tableColumnWidths = <int, pw.TableColumnWidth>{
      0: pw.FixedColumnWidth(periodColumnWidth),
      for (var column = 1; column <= visibleDays.length; column++)
        column: const pw.FlexColumnWidth(),
    };

    pw.Widget timetableCell(int day, int period) {
      final matches = selectedEntries
          .where((entry) => entry.dayOfWeek == day && entry.period == period)
          .toList()
        ..sort((a, b) => a.subject.compareTo(b.subject));
      if (matches.isEmpty) {
        return pw.Container(
          alignment: pw.Alignment.center,
          child:
              pw.Text('—', style: const pw.TextStyle(color: PdfColors.grey500)),
        );
      }
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          for (var index = 0; index < matches.length; index++) ...[
            if (index > 0) ...[
              pw.SizedBox(height: 4),
              pw.Container(height: 0.5, color: PdfColors.grey300),
              pw.SizedBox(height: 4),
            ],
            pw.Text(
              matches[index].subject,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: brand,
              ),
            ),
            if (classId == null && matches[index].classLabel.trim().isNotEmpty)
              pw.Text(
                matches[index].classLabel,
                style: const pw.TextStyle(
                  fontSize: 7,
                  color: PdfColors.grey700,
                ),
              ),
            if (teachers
                    .where(
                        (teacher) => teacher.userId == matches[index].teacherId)
                    .map((teacher) => teacher.name)
                    .firstOrNull !=
                null)
              pw.Text(
                teachers
                    .where(
                        (teacher) => teacher.userId == matches[index].teacherId)
                    .map((teacher) => teacher.name)
                    .firstOrNull!,
                style: const pw.TextStyle(fontSize: 7.5),
              ),
            if ((matches[index].room ?? '').trim().isNotEmpty)
              pw.Text(
                'Room ${matches[index].room}',
                style: const pw.TextStyle(
                  fontSize: 7,
                  color: PdfColors.grey700,
                ),
              ),
          ],
        ],
      );
    }

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(margin),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: brand, width: 2),
              ),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        printableSchoolName,
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: brand,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'WEEKLY CLASS TIMETABLE',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      classLabel,
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey900,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Academic year  ${_selectedAcademicYear ?? '—'}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Table(
            columnWidths: tableColumnWidths,
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: brand),
                children: [
                  'PERIOD',
                  ...visibleDays.map((day) => _days[day - 1].toUpperCase()),
                ]
                    .map((label) => pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 9,
                          ),
                          alignment: pw.Alignment.centerLeft,
                          child: pw.Text(
                            label,
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ))
                    .toList(),
              ),
              for (var period = 1; period <= maxPeriod; period++)
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: period.isEven ? PdfColors.grey100 : PdfColors.white,
                  ),
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisSize: pw.MainAxisSize.min,
                        children: [
                          pw.Text(
                            'Period $period',
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: brand,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            '${_defaultTimes(period).$1}–${_defaultTimes(period).$2}',
                            style: const pw.TextStyle(
                              fontSize: 7,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...visibleDays.map(
                      (day) => pw.Container(
                        padding: const pw.EdgeInsets.all(7),
                        constraints: const pw.BoxConstraints(minHeight: 38),
                        alignment: pw.Alignment.centerLeft,
                        child: timetableCell(day, period),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(
      name:
          'timetable-${classLabel.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-')}.pdf',
      onLayout: (_) async => document.save(),
    );
  }

  Widget _subjectPalette(
    List<ClassSubjectModel> subjects,
    List<TeacherModel> teachers,
  ) {
    final activeSubjects =
        subjects.where((subject) => subject.isActive).toList();
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subjects for this class',
            style: TextStyle(
              color: _text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Drag a subject into the weekly grid, or select it and tap a slot.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
          const SizedBox(height: 10),
          if (activeSubjects.isEmpty)
            Text(
              'No subjects are assigned to this class yet.',
              style: TextStyle(color: _muted, fontSize: 12),
            )
          else
            SizedBox(
              // Keep enough vertical room for the teacher, availability,
              // weekly-limit control, and optional subject metadata on phones.
              height: 136,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: activeSubjects.map((subject) {
                    final teacher = teachers.where(
                      (item) => item.id == subject.teacherProfileId,
                    );
                    final teacherName = subject.teacherName ??
                        (teacher.isEmpty ? null : teacher.first.name);
                    final teacherDesignation = subject.teacherDesignation ??
                        (teacher.isEmpty ? null : teacher.first.specialization);
                    final availability = teacher.isEmpty
                        ? 'Availability not configured'
                        : _availabilitySummary(teacher.first.workingHours);
                    final selected = _selectedSubject?.id == subject.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Draggable<ClassSubjectModel>(
                        data: subject,
                        feedback: Material(
                          color: Colors.transparent,
                          child: _subjectChip(
                            subject,
                            teacherName,
                            availability: availability,
                            teacherDesignation: teacherDesignation,
                            selected: true,
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: 0.4,
                          child: _subjectChip(subject, teacherName,
                              availability: availability,
                              teacherDesignation: teacherDesignation),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() {
                            _selectedSubject = selected ? null : subject;
                          }),
                          child: _subjectChip(
                            subject,
                            teacherName,
                            availability: availability,
                            teacherDesignation: teacherDesignation,
                            selected: selected,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _subjectChip(
    ClassSubjectModel subject,
    String? teacherName, {
    String? availability,
    String? teacherDesignation,
    bool selected = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 150, maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? _lightMaroon : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: selected ? _primary : _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Icon(Icons.drag_indicator_rounded, size: 16, color: _muted),
            const SizedBox(width: 4),
            Expanded(
                child: Text(subject.subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _text,
                        fontSize: 12,
                        fontWeight: FontWeight.w800))),
          ]),
          Text(
            teacherName ?? 'No teacher assigned',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _muted, fontSize: 10),
          ),
          Text(
            availability ?? 'Availability not configured',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _muted, fontSize: 9),
          ),
          if ((subject.subjectCode ?? '').isNotEmpty ||
              (teacherDesignation ?? '').isNotEmpty)
            Text(
              [
                if ((subject.subjectCode ?? '').isNotEmpty)
                  subject.subjectCode!,
                if ((teacherDesignation ?? '').isNotEmpty) teacherDesignation!,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _muted, fontSize: 9),
            ),
          Row(
            children: [
              Icon(Icons.repeat_rounded, size: 12, color: _muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _weeklyRequirements[subject.id] == null
                      ? 'No weekly limit'
                      : '${_weeklyRequirements[subject.id]} periods / week',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _muted, fontSize: 9),
                ),
              ),
              PopupMenuButton<int>(
                tooltip: 'Set weekly period limit',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 130),
                iconSize: 16,
                icon: Icon(Icons.tune_rounded, color: _primary, size: 16),
                itemBuilder: (context) => [
                  const PopupMenuItem<int>(value: 0, child: Text('No limit')),
                  ...List.generate(
                    math.min(_periodsPerDay * _workingDays.length, 56).toInt(),
                    (index) => PopupMenuItem<int>(
                      value: index + 1,
                      child: Text('${index + 1} periods per week'),
                    ),
                  ),
                ],
                onSelected: (value) => setState(() {
                  _hasUnsavedChanges = true;
                  if (value == 0) {
                    _weeklyRequirements.remove(subject.id);
                  } else {
                    _weeklyRequirements[subject.id] = value;
                  }
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _availabilitySummary(Map<String, dynamic>? raw) {
    if (raw == null || raw.isEmpty) return 'Availability not configured';
    final days = raw['days'] is Map
        ? Map<String, dynamic>.from(raw['days'] as Map)
        : raw;
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final available = days.entries
        .where((entry) {
          final day = int.tryParse(entry.key);
          final windows = entry.value;
          return day != null &&
              day >= 1 &&
              day <= 7 &&
              windows is List &&
              windows.isNotEmpty;
        })
        .map((entry) => names[int.parse(entry.key) - 1])
        .toList();
    return available.isEmpty
        ? 'Availability not configured'
        : 'Available: ${available.join(', ')}';
  }

  Future<void> _assignSubjectToSlot(
    ClassSubjectModel subject, {
    required int day,
    required int period,
    required List<ClassRoomModel> classes,
    required List<TeacherModel> teachers,
  }) async {
    final classRoomId = _selectedClassId;
    if (classRoomId == null) {
      _message('Select a class before placing a subject.');
      return;
    }
    if (!_workingDays.contains(day)) {
      _message('${_days[day - 1]} is not a working day for this timetable.');
      return;
    }

    final entries = _workingEntries ??
        ref
            .read(timetableConfigurationProvider(classRoomId))
            .valueOrNull
            ?.allocations ??
        ref.read(timetableListProvider(classRoomId)).valueOrNull ??
        [];
    final matchingEntries = entries
        .where((entry) =>
            entry.classRoomId == classRoomId &&
            entry.dayOfWeek == day &&
            entry.period == period)
        .toList();
    final TimetableModel? collision =
        matchingEntries.isEmpty ? null : matchingEntries.first;
    if (collision != null) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace this period?'),
          content: Text(
              '${collision.subject} is already scheduled here. Replace it with ${subject.subjectName}?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep current')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Replace')),
          ],
        ),
      );
      if (replace != true) return;
    }

    final weeklyTarget = _weeklyRequirements[subject.id];
    if (weeklyTarget != null) {
      final weeklyCount = entries
          .where((entry) =>
              entry.id != collision?.id &&
              (entry.classSubjectId == subject.id ||
                  entry.subject.trim().toLowerCase() ==
                      subject.subjectName.trim().toLowerCase()))
          .length;
      if (weeklyCount >= weeklyTarget) {
        _message(
            '${subject.subjectName} already has its $weeklyTarget weekly periods.');
        return;
      }
    }

    String? teacherId;
    if (subject.teacherProfileId != null) {
      for (final teacher in teachers) {
        if (teacher.id == subject.teacherProfileId) {
          teacherId = teacher.userId;
          break;
        }
      }
    }
    final times = _defaultTimes(period);
    if (_overlapsBreak(times.$1, times.$2)) {
      _message('This period overlaps a scheduled break or lunch.');
      return;
    }
    if (teacherId != null &&
        entries.any((entry) =>
            entry.classRoomId == classRoomId &&
            entry.id != collision?.id &&
            entry.teacherId == teacherId &&
            entry.dayOfWeek == day &&
            times.$1.compareTo(entry.endTime) < 0 &&
            times.$2.compareTo(entry.startTime) > 0)) {
      _message('This teacher already has a class during that time.');
      return;
    }
    final classLabel = classes
            .where((classRoom) => classRoom.id == classRoomId)
            .map((classRoom) => classRoom.label)
            .firstOrNull ??
        '';
    try {
      await ref.read(timetableRepositoryProvider).validateEntry(
            classRoomId: classRoomId,
            dayOfWeek: day,
            period: period,
            subject: subject.subjectName,
            teacherId: teacherId,
            startTime: times.$1,
            endTime: times.$2,
            excludeId: collision?.id,
          );
    } catch (error) {
      if (mounted) _message(error.toString());
      return;
    }
    final staged = TimetableModel(
      id: 'draft:$day:$period',
      classRoomId: classRoomId,
      dayOfWeek: day,
      period: period,
      subject: subject.subjectName,
      classSubjectId: subject.id,
      teacherId: teacherId,
      startTime: times.$1,
      endTime: times.$2,
      classLabel: classLabel,
    );
    setState(() {
      _hasUnsavedChanges = true;
      _workingClassId = classRoomId;
      _workingEntries = [
        ...entries.where((entry) => !(entry.classRoomId == classRoomId &&
            entry.dayOfWeek == day &&
            entry.period == period)),
        staged,
      ];
    });
    _message(
        '${subject.subjectName} added to the draft. Save or publish to apply it.');
  }

  (String, String) _defaultTimes(int period) {
    var startMinute = _dayStartTime.hour * 60 + _dayStartTime.minute;
    for (var previousPeriod = 1; previousPeriod < period; previousPeriod++) {
      startMinute += _periodDuration;
      final pause = _breaks.where(
          (item) => (item['afterPeriod'] as num?)?.toInt() == previousPeriod);
      if (pause.isNotEmpty) {
        startMinute += (pause.first['duration'] as num).toInt();
      }
    }
    final endMinute = startMinute + _periodDuration;
    return (_formatMinute(startMinute), _formatMinute(endMinute));
  }

  String _formatMinute(int minute) {
    final normalized = minute % (24 * 60);
    final hour = (normalized ~/ 60).toString().padLeft(2, '0');
    final minutes = (normalized % 60).toString().padLeft(2, '0');
    return '$hour:$minutes';
  }

  int _toMinutes(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  bool _overlapsBreak(String startTime, String endTime) {
    final windows = _breaks.map((item) {
      final afterPeriod = (item['afterPeriod'] as num).toInt();
      final breakStart = _defaultTimes(afterPeriod).$2;
      final breakEnd = _formatMinute(
        _toMinutes(breakStart) + (item['duration'] as num).toInt(),
      );
      return (breakStart, breakEnd);
    });
    return windows.any((window) =>
        startTime.compareTo(window.$2) < 0 && endTime.compareTo(window.$1) > 0);
  }

  Future<void> _showConfigSheet() async {
    var periods = _periodsPerDay;
    var duration = _periodDuration;
    var startTime = _dayStartTime;
    var breaks =
        _breaks.map((item) => Map<String, dynamic>.from(item)).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Timetable setup',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'These defaults are used when you add a subject to a slot. Existing period times stay unchanged.',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                _configStepper(
                  label: 'Periods per day',
                  value: periods,
                  min: 1,
                  max: 16,
                  onChanged: (value) => setSheetState(() => periods = value),
                ),
                const SizedBox(height: 10),
                _configStepper(
                  label: 'Period duration',
                  suffix: ' min',
                  value: duration,
                  min: 10,
                  max: 180,
                  step: 5,
                  onChanged: (value) => setSheetState(() => duration = value),
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('School start time'),
                  subtitle: Text(_formatTimeOfDay(startTime)),
                  trailing: Icon(Icons.access_time_rounded, color: _primary),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: sheetContext,
                      initialTime: startTime,
                    );
                    if (picked != null) {
                      setSheetState(() => startTime = picked);
                    }
                  },
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Break and lunch slots',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: breaks.length >= periods
                          ? null
                          : () => setSheetState(() => breaks.add({
                                'afterPeriod': math.min(2, periods),
                                'duration': 10,
                                'label': 'Short break',
                              })),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add break'),
                    ),
                  ],
                ),
                if (breaks.isEmpty)
                  Text('No breaks configured.',
                      style: TextStyle(color: _muted, fontSize: 12)),
                ...breaks.asMap().entries.map((entry) {
                  final index = entry.key;
                  final pause = entry.value;
                  final after = ((pause['afterPeriod'] as num?)?.toInt() ?? 1)
                      .clamp(1, periods)
                      .toInt();
                  final minutes = (pause['duration'] as num?)?.toInt() ?? 10;
                  final label = (pause['label'] ?? 'Break').toString();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        DropdownButton<int>(
                          value: after,
                          underline: const SizedBox.shrink(),
                          items: List.generate(periods, (i) => i + 1)
                              .where((value) =>
                                  value == after ||
                                  !breaks.asMap().entries.any((other) =>
                                      other.key != index &&
                                      (other.value['afterPeriod'] as num?)
                                              ?.toInt() ==
                                          value))
                              .map((value) => DropdownMenuItem(
                                    value: value,
                                    child: Text('After P$value'),
                                  ))
                              .toList(),
                          onChanged: (value) => setSheetState(() =>
                              breaks[index]['afterPeriod'] = value ?? after),
                        ),
                        DropdownButton<String>(
                          value: const ['Break', 'Lunch', 'Short break']
                                  .contains(label)
                              ? label
                              : 'Break',
                          underline: const SizedBox.shrink(),
                          items: const ['Break', 'Lunch', 'Short break']
                              .map((value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(value),
                                  ))
                              .toList(),
                          onChanged: (value) => setSheetState(
                              () => breaks[index]['label'] = value ?? label),
                        ),
                        DropdownButton<int>(
                          value: minutes.clamp(5, 90).toInt(),
                          underline: const SizedBox.shrink(),
                          items: List.generate(18, (i) => (i + 1) * 5)
                              .map((value) => DropdownMenuItem(
                                    value: value,
                                    child: Text('$value min'),
                                  ))
                              .toList(),
                          onChanged: (value) => setSheetState(() =>
                              breaks[index]['duration'] = value ?? minutes),
                        ),
                        IconButton(
                          tooltip: 'Remove break',
                          onPressed: () =>
                              setSheetState(() => breaks.removeAt(index)),
                          icon: Icon(Icons.delete_outline_rounded,
                              size: 18, color: _muted),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _primary),
                    onPressed: () {
                      setState(() {
                        _hasUnsavedChanges = true;
                        _periodsPerDay = periods;
                        _periodDuration = duration;
                        _dayStartTime = startTime;
                        _breaks = breaks
                            .where((pause) =>
                                (pause['afterPeriod'] as num).toInt() <=
                                periods)
                            .toList()
                          ..sort((a, b) => (a['afterPeriod'] as num)
                              .compareTo(b['afterPeriod'] as num));
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Apply setup'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _configStepper({
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
    int step = 1,
    String suffix = '',
  }) {
    return Row(
      children: [
        Expanded(
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.w700))),
        IconButton(
          onPressed: value > min ? () => onChanged(value - step) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Text('$value$suffix',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        IconButton(
          onPressed: value < max ? () => onChanged(value + step) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }

  String _formatTimeOfDay(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Widget _weekGrid(
    List<TimetableModel> entries,
    List<ClassRoomModel> classes,
    List<TeacherModel> teachers,
  ) {
    var maxPeriod = _periodsPerDay;
    for (final entry in entries) {
      if (entry.period > maxPeriod) maxPeriod = entry.period;
    }
    final visibleDays = _selectedClassId == null
        ? List.generate(7, (index) => index + 1)
        : _workingDays;
    final dayCounts = visibleDays
        .map((day) => entries.where((entry) => entry.dayOfWeek == day).length)
        .toList();
    final rows = <DataRow>[];
    for (var period = 1; period <= maxPeriod; period++) {
      rows.add(DataRow(
        color: WidgetStatePropertyAll(
          period.isEven ? const Color(0xFFFAFAFB) : _surface,
        ),
        cells: [
          DataCell(SizedBox(
            width: 72,
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: _lightMaroon,
                    borderRadius: BorderRadius.circular(10)),
                child: Text('$period',
                    style: TextStyle(
                        color: _primary, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 3),
              Text('${_defaultTimes(period).$1}–${_defaultTimes(period).$2}',
                  style: TextStyle(fontSize: 8, color: _muted)),
            ]),
          )),
          ...visibleDays.map((day) {
            final slotEntries = entries
                .where(
                    (entry) => entry.dayOfWeek == day && entry.period == period)
                .toList()
              ..sort((a, b) => a.classLabel.compareTo(b.classLabel));
            return DataCell(_dropSlot(
                day: day,
                period: period,
                entries: slotEntries,
                classes: classes,
                teachers: teachers));
          }),
        ],
      ));
      for (final pause in _breaks
          .where((item) => (item['afterPeriod'] as num?)?.toInt() == period)) {
        final label = (pause['label'] ?? 'Break').toString();
        final duration = (pause['duration'] as num).toInt();
        final breakStart = _defaultTimes(period).$2;
        final breakEnd = _formatMinute(_toMinutes(breakStart) + duration);
        rows.add(DataRow(
          color: const WidgetStatePropertyAll(Color(0xFFFFF7E9)),
          cells: [
            DataCell(
              SizedBox(
                width: 72,
                child: Text(
                  label.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF8A5A0A),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            ...visibleDays.map((_) => DataCell(
                  SizedBox(
                    width: 166,
                    child: Center(
                      child: Text(
                        '$label · $breakStart–$breakEnd',
                        style: const TextStyle(
                          color: Color(0xFF8A5A0A),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )),
          ],
        ));
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) => Container(
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Scrollbar(
            controller: _verticalGridController,
            thumbVisibility: true,
            interactive: true,
            notificationPredicate: (notification) =>
                notification.metrics.axis == Axis.vertical,
            child: SingleChildScrollView(
              controller: _verticalGridController,
              child: Scrollbar(
                controller: _horizontalGridController,
                thumbVisibility: true,
                interactive: true,
                notificationPredicate: (notification) =>
                    notification.metrics.axis == Axis.horizontal,
                child: SingleChildScrollView(
                  controller: _horizontalGridController,
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStatePropertyAll(_primary),
                    headingTextStyle: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    dataTextStyle: TextStyle(color: _text, fontSize: 12),
                    horizontalMargin: 10,
                    columnSpacing: 8,
                    headingRowHeight: 52,
                    dataRowMinHeight: 82,
                    dataRowMaxHeight: 220,
                    columns: [
                      const DataColumn(
                        label: SizedBox(
                          width: 62,
                          child: Text('PERIOD', textAlign: TextAlign.center),
                        ),
                      ),
                      ...visibleDays.asMap().entries.map(
                            (entry) => DataColumn(
                              label: SizedBox(
                                width: 166,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_days[entry.value - 1]),
                                    Text(
                                      '${dayCounts[entry.key]} ${dayCounts[entry.key] == 1 ? 'period' : 'periods'}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                    rows: rows,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dropSlot({
    required int day,
    required int period,
    required List<TimetableModel> entries,
    required List<ClassRoomModel> classes,
    required List<TeacherModel> teachers,
  }) {
    return DragTarget<Object>(
      onAcceptWithDetails: (details) {
        final data = details.data;
        if (data is TimetableModel) {
          _moveEntry(data, targetDay: day, targetPeriod: period);
        } else if (data is ClassSubjectModel) {
          _assignSubjectToSlot(
            data,
            day: day,
            period: period,
            classes: classes,
            teachers: teachers,
          );
        }
      },
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 166,
          constraints: const BoxConstraints(minHeight: 72, maxHeight: 204),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: highlighted ? const Color(0xFFEAF4EC) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: highlighted ? const Color(0xFF4B8B59) : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: entries.isEmpty
              ? InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () {
                    final selectedSubject = _selectedSubject;
                    if (selectedSubject != null) {
                      _assignSubjectToSlot(
                        selectedSubject,
                        day: day,
                        period: period,
                        classes: classes,
                        teachers: teachers,
                      );
                    } else {
                      _showEditor(
                        classes: classes,
                        teachers: teachers,
                        initialDay: day,
                        initialPeriod: period,
                        initialClassId: _selectedClassId,
                        initialStartTime: _defaultTimes(period).$1,
                        initialEndTime: _defaultTimes(period).$2,
                      );
                    }
                  },
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          highlighted ? Icons.move_down_rounded : Icons.add,
                          size: 15,
                          color: highlighted ? const Color(0xFF397847) : _muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          highlighted ? 'Drop here' : 'Add',
                          style: TextStyle(
                            fontSize: 10,
                            color:
                                highlighted ? const Color(0xFF397847) : _muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Scrollbar(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: entries
                          .map((entry) => _draggablePeriod(
                                entry,
                                classes: classes,
                                teachers: teachers,
                              ))
                          .toList(),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _draggablePeriod(
    TimetableModel entry, {
    required List<ClassRoomModel> classes,
    required List<TeacherModel> teachers,
  }) {
    return Draggable<TimetableModel>(
      data: entry,
      feedback: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          width: 160,
          child: _periodCard(entry, classes, teachers),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: _periodCard(entry, classes, teachers),
      ),
      child: _periodCard(entry, classes, teachers),
    );
  }

  Future<void> _moveEntry(
    TimetableModel entry, {
    required int targetDay,
    required int targetPeriod,
  }) async {
    if (entry.dayOfWeek == targetDay && entry.period == targetPeriod) return;
    if (_selectedClassId != null && !_workingDays.contains(targetDay)) {
      _message(
          '${_days[targetDay - 1]} is not a working day for this timetable.');
      return;
    }
    final existing = _workingEntries ??
        ref.read(timetableListProvider(_selectedClassId)).valueOrNull;
    final collision = existing
        ?.where((item) =>
            item.id != entry.id &&
            item.classRoomId == entry.classRoomId &&
            item.dayOfWeek == targetDay &&
            item.period == targetPeriod)
        .firstOrNull;
    var swapCollision = false;
    if (collision != null) {
      if (_selectedClassId != entry.classRoomId || _workingEntries == null) {
        _message('That class already has a period in this slot.');
        return;
      }
      final action = await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Period already scheduled'),
          content: Text('Move ${entry.subject} into the selected slot?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, 0),
                child: const Text('Keep current')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, 1),
                child: const Text('Replace')),
            FilledButton.tonal(
              onPressed: () => Navigator.pop(dialogContext, 2),
              child: const Text('Swap periods'),
            ),
          ],
        ),
      );
      if (action == null || action == 0) return;
      swapCollision = action == 2;
    }

    final times = _defaultTimes(targetPeriod);
    if (_overlapsBreak(times.$1, times.$2)) {
      _message('This period overlaps a scheduled break or lunch.');
      return;
    }
    if (entry.teacherId != null &&
        existing?.any((item) =>
                item.id != entry.id &&
                item.id != collision?.id &&
                item.teacherId == entry.teacherId &&
                item.dayOfWeek == targetDay &&
                times.$1.compareTo(item.endTime) < 0 &&
                times.$2.compareTo(item.startTime) > 0) ==
            true) {
      _message('This teacher already has a class during that time.');
      return;
    }
    if ((entry.room ?? '').isNotEmpty &&
        existing?.any((item) =>
                item.id != entry.id &&
                item.id != collision?.id &&
                item.room?.toLowerCase() == entry.room!.toLowerCase() &&
                item.dayOfWeek == targetDay &&
                times.$1.compareTo(item.endTime) < 0 &&
                times.$2.compareTo(item.startTime) > 0) ==
            true) {
      _message('Room ${entry.room} is already booked during that time.');
      return;
    }

    if (_selectedClassId == entry.classRoomId && _workingEntries != null) {
      try {
        if (!swapCollision) {
          await ref.read(timetableRepositoryProvider).validateEntry(
                classRoomId: entry.classRoomId,
                dayOfWeek: targetDay,
                period: targetPeriod,
                subject: entry.subject,
                teacherId: entry.teacherId,
                startTime: times.$1,
                endTime: times.$2,
                room: entry.room,
                excludeId: entry.id,
              );
        }
      } catch (error) {
        if (mounted) _message(error.toString());
        return;
      }
      final moved = TimetableModel(
        id: entry.id,
        classRoomId: entry.classRoomId,
        dayOfWeek: targetDay,
        period: targetPeriod,
        subject: entry.subject,
        teacherId: entry.teacherId,
        startTime: times.$1,
        endTime: times.$2,
        classLabel: entry.classLabel,
        room: entry.room,
        classSubjectId: entry.classSubjectId,
      );
      final swapped = swapCollision && collision != null
          ? TimetableModel(
              id: collision.id,
              classRoomId: collision.classRoomId,
              dayOfWeek: entry.dayOfWeek,
              period: entry.period,
              subject: collision.subject,
              teacherId: collision.teacherId,
              startTime: entry.startTime,
              endTime: entry.endTime,
              classLabel: collision.classLabel,
              room: collision.room,
              classSubjectId: collision.classSubjectId,
            )
          : null;
      setState(() {
        _hasUnsavedChanges = true;
        _workingEntries = [
          ..._workingEntries!
              .where((item) => item.id != entry.id && item.id != collision?.id),
          moved,
          if (swapped != null) swapped,
        ];
      });
      _message(swapCollision
          ? 'Periods swapped in the draft. Save or publish to apply the change.'
          : '${entry.subject} moved in the draft. Save or publish to apply it.');
      return;
    }

    try {
      await ref.read(timetableRepositoryProvider).update(
            entry.id,
            classRoomId: entry.classRoomId,
            dayOfWeek: targetDay,
            period: targetPeriod,
            subject: entry.subject,
            teacherId: entry.teacherId,
            startTime: times.$1,
            endTime: times.$2,
          );
      if (!mounted) return;
      ref.invalidate(timetableListProvider(_selectedClassId));
      _message(
          '${entry.subject} moved to ${_days[targetDay - 1]}, period $targetPeriod.');
    } catch (error) {
      if (mounted) _message('Could not move period: $error');
    }
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }

  double _responsiveControlWidth(BuildContext context, double preferred) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 600) return preferred;
    return math.min(preferred, math.max(120.0, width - 64));
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      hintText: label,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: _primary,
          width: 1.5,
        ),
      ),
    );
  }

  Widget _periodCard(
    TimetableModel entry,
    List<ClassRoomModel> classes,
    List<TeacherModel> teachers,
  ) {
    final teacher = teachers.where(
      (item) => item.userId == entry.teacherId,
    );

    final teacherName = teacher.isEmpty ? null : teacher.first.name;

    return Container(
      width: 156,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _text,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  '${entry.startTime}–${entry.endTime}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _muted, fontSize: 9),
                ),
                Text(
                  entry.classLabel.isEmpty ? 'Class not set' : entry.classLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _muted, fontSize: 9),
                ),
                if (teacherName != null)
                  Text(
                    teacherName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _primary, fontSize: 9),
                  ),
                if ((entry.room ?? '').isNotEmpty)
                  Text('Room ${entry.room}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _muted, fontSize: 9)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Period options',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            iconSize: 17,
            iconColor: _muted,
            onSelected: (action) {
              if (action == 'edit') {
                _showEditor(classes: classes, teachers: teachers, entry: entry);
              } else if (action == 'delete') {
                _confirmDelete(entry);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit period')),
              PopupMenuItem(value: 'delete', child: Text('Delete period')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showEditor({
    required List<ClassRoomModel> classes,
    required List<TeacherModel> teachers,
    TimetableModel? entry,
    int? initialDay,
    int? initialPeriod,
    String? initialClassId,
    String? initialSubject,
    String? initialTeacherId,
    String? initialStartTime,
    String? initialEndTime,
  }) async {
    if (classes.isEmpty) {
      _message('Please create a class before adding a timetable.');
      return;
    }

    final formKey = GlobalKey<FormState>();

    String? classRoomId = entry?.classRoomId ?? initialClassId;
    String? teacherId = entry?.teacherId ?? initialTeacherId;
    int day = entry?.dayOfWeek ??
        initialDay ??
        (_workingDays.contains(_selectedDay)
            ? _selectedDay
            : _workingDays.first);
    final defaultTimes = _defaultTimes(entry?.period ?? initialPeriod ?? 1);

    final subjectController = TextEditingController(
      text: entry?.subject ?? initialSubject ?? '',
    );
    final periodController = TextEditingController(
      text: (entry?.period ?? initialPeriod ?? 1).toString(),
    );
    final startController = TextEditingController(
      text: entry?.startTime ?? initialStartTime ?? defaultTimes.$1,
    );
    final endController = TextEditingController(
      text: entry?.endTime ?? initialEndTime ?? defaultTimes.$2,
    );
    final roomController = TextEditingController(text: entry?.room ?? '');

    String? errorMessage;

    String formatTime(TimeOfDay time) {
      return '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}';
    }

    Future<void> chooseTime(
      TextEditingController controller,
      StateSetter updateDialog,
    ) async {
      final parts = controller.text.split(':');
      final initial = TimeOfDay(
        hour: int.tryParse(parts.first) ?? 9,
        minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      );

      final selected = await showTimePicker(
        context: context,
        initialTime: initial,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: _primary,
                onPrimary: Colors.white,
                surface: Colors.white,
                onSurface: _text,
              ),
            ),
            child: child!,
          );
        },
      );

      if (selected != null) {
        updateDialog(() {
          controller.text = formatTime(selected);
        });
      }
    }

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, updateDialog) {
              return AlertDialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Text(
                  entry == null ? 'Add Timetable Period' : 'Edit Period',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                content: SizedBox(
                  width: math.min(450.0, MediaQuery.sizeOf(context).width * 0.9),
                  child: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DropdownButtonFormField<String>(
                            value: classRoomId,
                            isExpanded: true,
                            decoration: _inputDecoration('Class'),
                            items: classes.map((item) {
                              return DropdownMenuItem(
                                value: item.id,
                                child: Text(item.label),
                              );
                            }).toList(),
                            onChanged: (value) {
                              updateDialog(() {
                                classRoomId = value;
                              });
                            },
                            validator: (value) =>
                                value == null ? 'Select a class' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: subjectController,
                            decoration: _inputDecoration('Subject'),
                            textCapitalization: TextCapitalization.words,
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                    ? 'Enter subject'
                                    : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: roomController,
                            decoration:
                                _inputDecoration('Room or lab (optional)'),
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<int>(
                            value: day,
                            decoration: _inputDecoration('Day'),
                            items: (_selectedClassId == classRoomId
                                    ? _workingDays
                                    : List.generate(7, (index) => index + 1))
                                .map((value) => DropdownMenuItem(
                                      value: value,
                                      child: Text(_days[value - 1]),
                                    ))
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                updateDialog(() => day = value);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: periodController,
                            keyboardType: TextInputType.number,
                            decoration: _inputDecoration('Period Number'),
                            validator: (value) {
                              final number = int.tryParse(value ?? '');
                              if (number == null || number < 1) {
                                return 'Enter a valid period number';
                              }
                              if (_selectedClassId == classRoomId &&
                                  number > _periodsPerDay) {
                                return 'Choose one of the configured periods';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String?>(
                            value: teacherId,
                            isExpanded: true,
                            decoration: _inputDecoration(
                              'Teacher (Optional)',
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Not assigned'),
                              ),
                              ...teachers.map(
                                (teacher) => DropdownMenuItem<String?>(
                                  value: teacher.userId,
                                  child: Text(teacher.name),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              updateDialog(() {
                                teacherId = value;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final startField = TextFormField(
                                  controller: startController,
                                  readOnly: true,
                                  decoration: _inputDecoration(
                                    'Start Time',
                                  ).copyWith(
                                    suffixIcon: Icon(
                                      Icons.access_time,
                                      color: _primary,
                                    ),
                                  ),
                                  onTap: () => chooseTime(
                                    startController,
                                    updateDialog,
                                  ),
                                );
                              final endField = TextFormField(
                                  controller: endController,
                                  readOnly: true,
                                  decoration: _inputDecoration(
                                    'End Time',
                                  ).copyWith(
                                    suffixIcon: Icon(
                                      Icons.access_time,
                                      color: _primary,
                                    ),
                                  ),
                                  onTap: () => chooseTime(
                                    endController,
                                    updateDialog,
                                  ),
                                );
                              if (constraints.maxWidth < 420) {
                                return Column(
                                  children: [
                                    startField,
                                    const SizedBox(height: 12),
                                    endField,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: startField),
                                  const SizedBox(width: 12),
                                  Expanded(child: endField),
                                ],
                              );
                            },
                          ),
                          if (errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                errorMessage!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    style: TextButton.styleFrom(
                      foregroundColor: _muted,
                    ),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;

                      if (startController.text.compareTo(
                            endController.text,
                          ) >=
                          0) {
                        updateDialog(() {
                          errorMessage =
                              'End time must be later than start time.';
                        });
                        return;
                      }

                      try {
                        final repository =
                            ref.read(timetableRepositoryProvider);

                        final values = {
                          'classRoomId': classRoomId!,
                          'dayOfWeek': day,
                          'period': int.parse(periodController.text),
                          'subject': subjectController.text.trim(),
                          'teacherId': teacherId,
                          'startTime': startController.text,
                          'endTime': endController.text,
                          'room': roomController.text.trim(),
                        };

                        if (_selectedClassId == classRoomId) {
                          final entries = _workingEntries ??
                              (await ref.read(timetableConfigurationProvider(
                                          classRoomId!)
                                      .future))
                                  .allocations;
                          final periodNumber = values['period'] as int;
                          final occupied = entries
                              .where((item) =>
                                  item.classRoomId == classRoomId &&
                                  item.dayOfWeek == day &&
                                  item.period == periodNumber &&
                                  item.id != entry?.id)
                              .firstOrNull;
                          if (occupied != null) {
                            updateDialog(() => errorMessage =
                                'This class already has a period in that day and slot.');
                            return;
                          }
                          final startValue = values['startTime'] as String;
                          final endValue = values['endTime'] as String;
                          final conflictsWithTeacher = entries.any((item) =>
                              item.id != entry?.id &&
                              item.teacherId == teacherId &&
                              teacherId != null &&
                              item.dayOfWeek == day &&
                              startValue.compareTo(item.endTime) < 0 &&
                              endValue.compareTo(item.startTime) > 0);
                          if (conflictsWithTeacher) {
                            updateDialog(() => errorMessage =
                                'This teacher already has a class during that time.');
                            return;
                          }
                          final room = (values['room'] as String).toLowerCase();
                          final conflictsWithRoom = room.isNotEmpty &&
                              entries.any((item) =>
                                  item.id != entry?.id &&
                                  (item.room ?? '').toLowerCase() == room &&
                                  item.dayOfWeek == day &&
                                  startValue.compareTo(item.endTime) < 0 &&
                                  endValue.compareTo(item.startTime) > 0);
                          if (conflictsWithRoom) {
                            updateDialog(() => errorMessage =
                                'This room or lab is already booked during that time.');
                            return;
                          }
                          if (_overlapsBreak(
                            startValue,
                            endValue,
                          )) {
                            updateDialog(() => errorMessage =
                                'This period overlaps a scheduled break or lunch.');
                            return;
                          }
                          await repository.validateEntry(
                            classRoomId: classRoomId!,
                            dayOfWeek: day,
                            period: periodNumber,
                            subject: values['subject'] as String,
                            teacherId: values['teacherId'] as String?,
                            startTime: values['startTime'] as String,
                            endTime: values['endTime'] as String,
                            room: values['room'] as String,
                            excludeId: entry?.id,
                          );
                          final label = classes
                                  .where((item) => item.id == classRoomId)
                                  .map((item) => item.label)
                                  .firstOrNull ??
                              '';
                          final staged = TimetableModel(
                            id: entry?.id ?? 'draft:$day:$periodNumber',
                            classRoomId: classRoomId!,
                            dayOfWeek: day,
                            period: periodNumber,
                            subject: values['subject'] as String,
                            classSubjectId: entry?.classSubjectId,
                            teacherId: values['teacherId'] as String?,
                            startTime: values['startTime'] as String,
                            endTime: values['endTime'] as String,
                            classLabel: label,
                            room: values['room'] as String,
                          );
                          setState(() {
                            _hasUnsavedChanges = true;
                            _workingClassId = classRoomId;
                            _workingEntries = [
                              ...entries.where((item) =>
                                  item.id != entry?.id &&
                                  !(item.classRoomId == classRoomId &&
                                      item.dayOfWeek == day &&
                                      item.period == periodNumber)),
                              staged,
                            ];
                          });
                        } else {
                          if (entry == null) {
                            await repository.create(
                              classRoomId: values['classRoomId'] as String,
                              dayOfWeek: values['dayOfWeek'] as int,
                              period: values['period'] as int,
                              subject: values['subject'] as String,
                              teacherId: values['teacherId'] as String?,
                              startTime: values['startTime'] as String,
                              endTime: values['endTime'] as String,
                              room: values['room'] as String,
                            );
                          } else {
                            await repository.update(
                              entry.id,
                              classRoomId: values['classRoomId'] as String,
                              dayOfWeek: values['dayOfWeek'] as int,
                              period: values['period'] as int,
                              subject: values['subject'] as String,
                              teacherId: values['teacherId'] as String?,
                              startTime: values['startTime'] as String,
                              endTime: values['endTime'] as String,
                              room: values['room'] as String,
                            );
                          }
                        }

                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        updateDialog(() {
                          errorMessage = error.toString();
                        });
                      }
                    },
                    child: Text(
                      entry == null ? 'Save Period' : 'Update Period',
                    ),
                  ),
                ],
              );
            },
          );
        },
      );

      if (saved == true && mounted) {
        ref.invalidate(timetableListProvider(_selectedClassId));
        _message(
          entry == null
              ? 'Timetable period added successfully.'
              : 'Timetable period updated successfully.',
        );
      }
    } finally {
      subjectController.dispose();
      periodController.dispose();
      startController.dispose();
      endController.dispose();
      roomController.dispose();
    }
  }

  Future<void> _confirmDelete(TimetableModel entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          'Delete Timetable Period?',
          style: TextStyle(
            color: _primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to delete ${entry.subject} '
          'for ${entry.classLabel}?',
          style: TextStyle(color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: _muted,
            ),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (_selectedClassId == entry.classRoomId && _workingEntries != null) {
        setState(() {
          _hasUnsavedChanges = true;
          _workingEntries =
              _workingEntries!.where((item) => item.id != entry.id).toList();
        });
        _message('Period removed from the draft. Save or publish to apply it.');
        return;
      }
      await ref.read(timetableRepositoryProvider).delete(entry.id);

      ref.invalidate(timetableListProvider(_selectedClassId));

      if (mounted) {
        _message('Timetable period deleted successfully.');
      }
    } catch (error) {
      if (mounted) {
        _message(error.toString());
      }
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _primary,
      ),
    );
  }
}
