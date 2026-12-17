import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class CurriculumVersionPage extends ConsumerStatefulWidget {
  final String collegeId;
  final String curriculumId;
  final String curriculumName;
  final String curriculumVersion;
  final int numberOfYears;
  final int totalSemesters;

  const CurriculumVersionPage({
    super.key,
    required this.collegeId,
    required this.curriculumId,
    required this.curriculumName,
    required this.curriculumVersion,
    required this.numberOfYears,
    required this.totalSemesters,
  });

  @override
  ConsumerState<CurriculumVersionPage> createState() => _CurriculumVersionPageState();
}

class _CurriculumVersionPageState extends ConsumerState<CurriculumVersionPage> {
  bool _isLoading = true;
  String _error = '';
  List<Subject> _subjects = [];
  List<CurriculumVersionItem> _versions = [];
  CurriculumItem? _curriculumDetail;

  int get _effectiveNumberOfYears =>
      (_curriculumDetail?.numberOfYears ?? 0) > 0
          ? _curriculumDetail!.numberOfYears
          : (widget.numberOfYears > 0 ? widget.numberOfYears : 1);

  int get _effectiveTotalSemesters =>
      (_curriculumDetail?.totalSemesters ?? 0) > 0
          ? _curriculumDetail!.totalSemesters
          : (widget.totalSemesters > 0 ? widget.totalSemesters : 1);

  int get _semestersPerYear =>
      _effectiveNumberOfYears > 0
          ? _effectiveTotalSemesters ~/ _effectiveNumberOfYears
          : 1;

  Map<int, Map<int, List<CurriculumVersionItem>>> get _structure {
    final Map<int, Map<int, List<CurriculumVersionItem>>> result = {};
    for (int y = 1; y <= _effectiveNumberOfYears; y++) {
      final semMap = <int, List<CurriculumVersionItem>>{};
      for (int s = 1; s <= _semestersPerYear; s++) {
        semMap[s] = _versions
            .where((v) => v.yearOfStudy == y && v.semesterNumber == s)
            .toList()
          ..sort((a, b) => (a.displayOrder ?? 1).compareTo(b.displayOrder ?? 1));
      }
      result[y] = semMap;
    }
    return result;
  }

  List<CurriculumVersionItem> _subjectsFor(int year, int semester) {
    return _versions
        .where((v) => v.yearOfStudy == year && v.semesterNumber == semester)
        .toList()
      ..sort((a, b) => (a.displayOrder ?? 1).compareTo(b.displayOrder ?? 1));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _isLoading = true; _error = ''; });
    try {
      final notifier = ref.read(collegeAcademicProvider.notifier);
      await notifier.loadCurriculumVersions(
        collegeId: widget.collegeId,
        curriculumId: widget.curriculumId,
      );
      await notifier.loadSubjects(widget.collegeId);
      _curriculumDetail = await notifier.loadCurriculumDetail(
        collegeId: widget.collegeId,
        curriculumId: widget.curriculumId,
      );
      if (!mounted) return;
      setState(() {
        _versions = notifier.curriculumVersions;
        _subjects = notifier.subjects;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _showSubjectMappingDialog({
    int? yearOfStudy,
    int? semesterNumber,
    CurriculumVersionItem? existing,
  }) async {
    final notifier = ref.read(collegeAcademicProvider.notifier);
    int y = (yearOfStudy ?? (_versions.isNotEmpty ? _versions.first.yearOfStudy : 1));
    int s = semesterNumber ?? 1;
    String? subjectType = existing?.subjectType;
    int? theoryHours = existing?.theoryHours;
    int? practicalHours = existing?.practicalHours;
    String? electiveGroup = existing?.electiveGroup;
    bool isCompulsory = existing?.isCompulsory ?? true;
    int displayOrder = existing?.displayOrder ?? 1;

    final selectedSubjectIds = <String>{};
    if (existing != null) {
      selectedSubjectIds.add(existing.subjectId);
    }

    final alreadyMapped = _versions
        .where((v) => v.yearOfStudy == y && v.semesterNumber == s)
        .map((v) => v.subjectId)
        .toSet();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
                '${existing == null ? 'Add' : 'Edit'} Subject Mapping',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            content: ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width - 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Year of Study',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  DropdownButton<int>(
                    value: y,
                    isExpanded: true,
                    items: List.generate(widget.numberOfYears, (i) => i + 1)
                        .map((yr) => DropdownMenuItem<int>(
                              value: yr,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text('Year $yr',
                                    style: const TextStyle(
                                      fontSize: 14, fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    )),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => y = v!),
                  ),
                  const SizedBox(height: 16),
                  const Text('Semester',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  DropdownButton<int>(
                    value: s,
                    isExpanded: true,
                    items: List.generate(_semestersPerYear, (i) => i + 1)
                        .map((sem) => DropdownMenuItem<int>(
                              value: sem,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text('Semester $sem',
                                    style: const TextStyle(
                                      fontSize: 14, fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    )),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        s = v!;
                        selectedSubjectIds.clear();
                        if (existing != null) {
                          selectedSubjectIds.add(existing.subjectId);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text('Select Subjects',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
                  const SizedBox(height: 8),
                  if (_subjects.isEmpty)
                    const Text('No subjects available',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted))
                  else
                    SizedBox(
                      height: 200,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _subjects.length,
                        itemBuilder: (_, idx) {
                          final sub = _subjects[idx];
                          final alreadySelected = selectedSubjectIds.contains(sub.id);
                          final isAlreadyMapped = alreadyMapped.contains(sub.id);
                          return CheckboxListTile(
                            title: Text(sub.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                )),
                            subtitle: Text('${sub.code} · ${sub.type}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                )),
                            value: alreadySelected,
                            onChanged: isAlreadyMapped && !alreadySelected
                                ? null
                                : (val) => setState(() {
                                      if (val == true) {
                                        selectedSubjectIds.add(sub.id);
                                      } else {
                                        selectedSubjectIds.remove(sub.id);
                                      }
                                    }),
                            controlAffinity: ListTileControlAffinity.leading,
                            dense: true,
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  const Text('Subject Type',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  DropdownButton<String>(
                    value: subjectType ?? 'CORE',
                    isExpanded: true,
                    items: ['CORE', 'LANGUAGE', 'ELECTIVE', 'PRACTICAL', 'PROJECT']
                        .map((t) => DropdownMenuItem<String>(
                              value: t,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(t,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => subjectType = v!),
                  ),
                  const SizedBox(height: 16),
                  AcademicFormField(
                    controller: TextEditingController(text: theoryHours?.toString()),
                    label: 'Theory Hours',
                    hint: 'e.g. 4',
                    icon: Icons.schedule_rounded,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                  const SizedBox(height: 16),
                  AcademicFormField(
                    controller: TextEditingController(text: practicalHours?.toString()),
                    label: 'Practical Hours',
                    hint: 'e.g. 2',
                    icon: Icons.build_rounded,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                  const SizedBox(height: 16),
                  AcademicFormField(
                    controller: TextEditingController(text: electiveGroup ?? ''),
                    label: 'Elective Group (optional)',
                    hint: 'e.g. Elective Group A',
                    icon: Icons.category_rounded,
                  ),
                  const SizedBox(height: 16),
                  AcademicFormField(
                    controller: TextEditingController(text: displayOrder.toString()),
                    label: 'Display Order',
                    hint: 'e.g. 1',
                    icon: Icons.list_rounded,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Checkbox(
                        value: isCompulsory,
                        onChanged: (v) => setState(() => isCompulsory = v ?? true),
                      ),
                      const SizedBox(width: 8),
                      const Text('Mandatory Subject',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: selectedSubjectIds.isEmpty || subjectType == null ? null : () async {
                  final okList = <bool>[];
                  for (final sid in selectedSubjectIds) {
                    final ok = await notifier.addCurriculumVersion(
                      collegeId: widget.collegeId,
                      curriculumId: widget.curriculumId,
                      version: widget.curriculumVersion,
                      yearOfStudy: y,
                      semesterNumber: s,
                      subjectId: sid,
                      theoryHours: theoryHours,
                      practicalHours: practicalHours,
                      electiveGroup: electiveGroup,
                      displayOrder: displayOrder,
                      isCompulsory: isCompulsory,
                    );
                    okList.add(ok != null);
                  }
                  if (mounted) {
                    final allOk = okList.every((o) => o);
                    if (allOk) {
                      Navigator.pop(context, true);
                      _load();
                      showAcademicSnackBar(context,
                          message: '${selectedSubjectIds.length} subject(s) mapped');
                    } else {
                      showAcademicSnackBar(context,
                          message: 'Some subjects failed to map', isError: true);
                    }
                  }
                },
                child: const Text('Save All'),
              ),
            ],
          );
        },
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  Future<void> _confirmDelete(String versionId) async {
    final ok = await showAcademicConfirmDialog(
      context,
      title: 'Remove Subject',
      subtitle: 'Remove this subject from the curriculum?',
    );
    if (ok == true && mounted) {
      final notifier = ref.read(collegeAcademicProvider.notifier);
      final success = await notifier.deleteCurriculumVersion(
        widget.collegeId, widget.curriculumId, versionId,
      );
      if (success == true && mounted) {
        _load();
        showAcademicSnackBar(context, message: 'Subject removed');
      } else if (mounted) {
        showAcademicSnackBar(context, message: 'Failed to remove', isError: true);
      }
    }
  }

  void _showCopyDialog() {
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Copy Semester Mapping',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Copy subject mappings from one semester to another.',
                style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            const SizedBox(height: 16),
            const Text('Source Year', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Year 1 → Semester 1', style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 12),
            const Text('Target Semester', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Year 2 → Semester 1', style: const TextStyle(fontSize: 14)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Copy'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Curriculum · ${widget.curriculumName}',
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded, size: 20),
            tooltip: 'Add Subject Mapping',
            onPressed: () => _showSubjectMappingDialog(),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 20),
            tooltip: 'Copy Semester Mapping',
            onPressed: _isLoading ? null : () => _showCopyDialog(),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
          ? const AcademicLoadingState(message: 'Loading curriculum structure…')
          : _error.isNotEmpty
              ? AcademicErrorState(message: _error, onRetry: _load)
              : _structure.isEmpty
                  ? AcademicEmptyState(
                      icon: Icons.school_rounded,
                      title: 'No curriculum structure yet',
                      subtitle: 'Add subject mappings for each year and semester.',
                      onAction: () => _showSubjectMappingDialog(),
                      actionLabel: 'Add Subject',
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _load,
                      child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        itemCount: _structure.keys.length,
                        itemBuilder: (_, yearIdx) {
                          final year = _structure.keys.elementAt(yearIdx);
                          final semesters = _structure[year]!;
                          return AcademicCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44, height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.school_rounded,
                                          color: AppColors.primary, size: 22),
                                    ),
                                    const SizedBox(width: 12),
                                    Text('Year $year',
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                        )),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: List.generate(_semestersPerYear, (semIdx) {
                                    final sem = semIdx + 1;
                                    final subjects = semesters[sem] ?? [];
                                    return SizedBox(
                                      width: (MediaQuery.of(context).size.width - 48) /
                                          _semestersPerYear,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 32, height: 32,
                                                decoration: BoxDecoration(
                                                  color: AppColors.primary.withOpacity(0.1),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: const Icon(Icons.today_rounded,
                                                    size: 16, color: AppColors.primary),
                                              ),
                                              const SizedBox(width: 8),
                                              Text('Semester $sem',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.textPrimary,
                                                  )),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          if (subjects.isEmpty)
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: AppColors.surface,
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: AppColors.border),
                                              ),
                                              child: Column(
                                                children: [
                                                  const Icon(Icons.add_rounded,
                                                      size: 18, color: AppColors.textMuted),
                                                  const SizedBox(height: 4),
                                                  const Text('No subjects',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w600,
                                                        color: AppColors.textMuted,
                                                      )),
                                                ],
                                              ),
                                            )
                                          else
                                            ...subjects.map((sub) => Container(
                                              margin: const EdgeInsets.only(bottom: 6),
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: AppColors.surfaceAlt,
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: AppColors.border),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 28, height: 28,
                                                    decoration: BoxDecoration(
                                                      color: sub.isCompulsory
                                                          ? AppColors.success.withOpacity(0.15)
                                                          : AppColors.accent.withOpacity(0.15),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Icon(
                                                      sub.isCompulsory
                                                          ? Icons.check_circle_rounded
                                                          : Icons.star_rounded,
                                                      color: sub.isCompulsory
                                                          ? AppColors.success
                                                          : AppColors.accent,
                                                      size: 14,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(sub.subjectName,
                                                            style: const TextStyle(
                                                              fontSize: 13,
                                                              fontWeight: FontWeight.w800,
                                                              color: AppColors.textPrimary,
                                                            )),
                                                        Row(
                                                          children: [
                                                            Text(
                                                              '${sub.subjectCode} · ${sub.subjectType}',
                                                              style: const TextStyle(
                                                                fontSize: 10,
                                                                fontWeight: FontWeight.w600,
                                                                color: AppColors.textMuted,
                                                              ),
                                                            ),
                                                            if (sub.theoryHours != null) ...[
                                                              const SizedBox(width: 6),
                                                            ],
                                                            if (sub.theoryHours != null)
                                                              Text(
                                                                '${sub.theoryHours}h',
                                                                style: const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: AppColors.textMuted,
                                                                ),
                                                              ),
                                                            if (sub.practicalHours != null)
                                                              Text(
                                                                ' +${sub.practicalHours}h lab',
                                                                style: const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: AppColors.textMuted,
                                                                ),
                                                              ),
                                                            if (sub.electiveGroup != null)
                                                              Text(
                                                                ' (${sub.electiveGroup})',
                                                                style: const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: AppColors.textMuted,
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.edit_rounded,
                                                        size: 16, color: AppColors.accent),
                                                    onPressed: () =>
                                                        _showSubjectMappingDialog(
                                                          yearOfStudy: year,
                                                          semesterNumber: sem,
                                                          existing: sub,
                                                        ),
                                                    constraints: const BoxConstraints(),
                                                    padding: EdgeInsets.zero,
                                                    visualDensity: VisualDensity.compact,
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.delete_rounded,
                                                        size: 16, color: AppColors.danger),
                                                    onPressed: () =>
                                                        _confirmDelete(sub.id),
                                                    constraints: const BoxConstraints(),
                                                    padding: EdgeInsets.zero,
                                                    visualDensity: VisualDensity.compact,
                                                  ),
                                                ],
                                              ),
                                            )),
                                          if (semesters.keys.contains(sem) &&
                                              subjects.isEmpty)
                                            Align(
                                              alignment: Alignment.centerRight,
                                              child: TextButton.icon(
                                                onPressed: () =>
                                                    _showSubjectMappingDialog(
                                                      yearOfStudy: year,
                                                      semesterNumber: sem,
                                                    ),
                                                icon: const Icon(Icons.add_rounded,
                                                    size: 16, color: AppColors.primary),
                                                label: const Text('Add Subject',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: AppColors.primary,
                                                    )),
                                                style: TextButton.styleFrom(
                                                  padding: EdgeInsets.zero,
                                                  minimumSize: Size.zero,
                                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSubjectMappingDialog(),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Add Subject',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
