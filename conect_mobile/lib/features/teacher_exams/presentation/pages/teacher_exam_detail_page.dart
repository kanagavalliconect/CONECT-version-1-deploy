
import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/teacher_exam_providers.dart';
import '../../data/repositories/teacher_exam_repository.dart';

class TeacherExamDetailPage extends ConsumerStatefulWidget {
  final String examId;

  const TeacherExamDetailPage({
    super.key,
    required this.examId,
  });

  @override
  ConsumerState<TeacherExamDetailPage> createState() =>
      _TeacherExamDetailPageState();
}

class _TeacherExamDetailPageState
    extends ConsumerState<TeacherExamDetailPage> {
  static Color get _primary => AppColors.primary;
  static Color get _background => AppColors.background;
  static const Color _border = Color(0xFFE5E7EB);

  String? selectedSubject;
  final Map<String, String> enteredMarks = {};
  final Map<String, bool> absentByStudent = {};
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final examAsync = ref.watch(
      teacherExamDetailProvider(widget.examId),
    );

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Exam Details',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: saving
                ? null
                : () {
                    enteredMarks.clear();
                    absentByStudent.clear();
                    ref.invalidate(
                      teacherExamDetailProvider(widget.examId),
                    );
                  },
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),
        ],
      ),
      body: examAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: _primary),
        ),
        error: (error, stack) => _errorState(error),
        data: (exam) => _buildExamContent(exam),
      ),
    );
  }

  // --------------------------------------------------
  // EXAM CONTENT
  // --------------------------------------------------

  Widget _buildExamContent(Map<String, dynamic> exam) {
    final subjects = (exam['subjects'] as List? ?? [])
        .map((item) => item.toString())
        .toList();

    final subjectDetails = (exam['subjectDetails'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    final students = (exam['students'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    final maxMarks = (exam['maxMarks'] as num?)?.toDouble() ?? 100;
    final passMarks = (exam['passMarks'] as num?)?.toDouble() ?? 0;

    if (selectedSubject == null || !subjects.contains(selectedSubject)) {
      selectedSubject = subjects.isNotEmpty ? subjects.first : null;
    }

    final subjectDetail = subjectDetails.firstWhere(
      (item) => item['subjectName'] == selectedSubject,
      orElse: () => <String, dynamic>{},
    );

    final subjectId = subjectDetail['id']?.toString() ?? '';

    final subjectMaxMarks =
        (subjectDetail['maxMarks'] as num?)?.toDouble() ?? maxMarks;

    final subjectPassMarks =
        (subjectDetail['passMarks'] as num?)?.toDouble() ?? passMarks;

    final subjectStatus =
        subjectDetail['status']?.toString() ?? 'DRAFT';

    for (final student in students) {
      final profileId = student['studentProfileId']?.toString() ?? '';
      final absentSubjects = (student['absentSubjects'] as List? ?? const [])
          .map((value) => value.toString())
          .toSet();
      absentByStudent.putIfAbsent(
        profileId,
        () => selectedSubject != null && absentSubjects.contains(selectedSubject),
      );
    }

    final allStudentsRecorded = students.isNotEmpty && students.every((student) {
      final profileId = student['studentProfileId']?.toString() ?? '';
      if (absentByStudent[profileId] == true) return true;
      final wasSavedAbsent =
          (student['absentSubjects'] as List? ?? const [])
              .any((value) => value.toString() == selectedSubject);
      if (wasSavedAbsent &&
          !enteredMarks.containsKey(profileId) &&
          absentByStudent[profileId] == false) {
        return false;
      }
      final existing = student['marks'] is Map
          ? Map<String, dynamic>.from(student['marks'] as Map)[selectedSubject]
          : null;
      final rawValue = enteredMarks.containsKey(profileId)
          ? enteredMarks[profileId]!.trim()
          : existing?.toString().trim() ?? '';
      final value = double.tryParse(rawValue);
      return value != null && value.isFinite && value >= 0 && value <= subjectMaxMarks;
    });

    final normalizedStatus = subjectStatus.toUpperCase();

    final canEdit = subjectDetail['canEdit'] != false &&
        normalizedStatus != 'SUBMITTED' &&
        normalizedStatus != 'VERIFIED';

    final canSubmit = subjectDetail['canSubmit'] != false &&
        normalizedStatus != 'SUBMITTED' &&
        normalizedStatus != 'VERIFIED' &&
        subjectId.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _examOverviewCard(exam, maxMarks, passMarks),

        const SizedBox(height: 20),

        Row(
          children: [
            Icon(
              Icons.edit_note_rounded,
              color: _primary,
              size: 23,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Subject-wise Marks Entry',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: _primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (subjects.isEmpty)
          _emptyCard(
            icon: Icons.menu_book_outlined,
            message:
                'No subjects are assigned to you for this class. '
                'Please contact the administrator.',
          )
        else ...[
          _subjectDropdown(subjects),

          const SizedBox(height: 12),

          _subjectInformationCard(
            students: students,
            subjectMaxMarks: subjectMaxMarks,
            subjectPassMarks: subjectPassMarks,
            subjectStatus: normalizedStatus,
          ),

          const SizedBox(height: 12),

          if (students.isEmpty)
            _emptyCard(
              icon: Icons.people_outline,
              message: 'No active students found in this class.',
            )
          else ...[
            Row(
              children: [
                Icon(
                  Icons.people_alt_outlined,
                  color: _primary,
                  size: 19,
                ),
                const SizedBox(width: 7),
                Text(
                  'Students (${students.length})',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _primary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Max: ${_number(subjectMaxMarks)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            ...students.map(
              (student) => _studentMarksCard(
                student: student,
                subject: selectedSubject!,
                subjectMaxMarks: subjectMaxMarks,
                canEdit: canEdit,
                isAbsent: absentByStudent[
                      student['studentProfileId']?.toString() ?? ''
                    ] ==
                    true,
                hasSavedAbsent:
                    (student['absentSubjects'] as List? ?? const [])
                        .any((value) => value.toString() == selectedSubject),
                onAbsentChanged: (isAbsent) {
                  final profileId =
                      student['studentProfileId']?.toString() ?? '';
                  setState(() {
                    absentByStudent[profileId] = isAbsent ?? false;
                    if (isAbsent == true) enteredMarks.remove(profileId);
                  });
                },
              ),
            ),

            const SizedBox(height: 12),

            // SAVE MARKS
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: saving || students.isEmpty || !canEdit
                    ? null
                    : () => _saveMarks(
                          examId: widget.examId,
                          students: students,
                          subject: selectedSubject!,
                          maxMarks: subjectMaxMarks,
                        ),
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  disabledForegroundColor: Colors.grey.shade600,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(
                  saving ? 'Please wait...' : 'Save Subject Marks',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            if (canSubmit && !allStudentsRecorded)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _statusMessage(
                  Icons.info_outline_rounded,
                  'Enter marks or select Absent for every student before submitting.',
                  Colors.orange.shade800,
                ),
              ),

            // SUBMIT FOR ADMIN VERIFICATION
            if (canSubmit)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: saving || !allStudentsRecorded
                      ? null
                      : () => _confirmSubmitSubject(
                            examId: widget.examId,
                            subjectId: subjectId,
                            subjectName: selectedSubject!,
                            students: students,
                            maxMarks: subjectMaxMarks,
                          ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    side: BorderSide(
                      color: _primary,
                      width: 1.3,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text(
                    'Submit for Admin Verification',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),

            if (!canEdit && normalizedStatus == 'VERIFIED')
              _lockedMessage(
                'These marks have been verified by the administrator. '
                'Editing is locked.',
              ),

            if (!canEdit && normalizedStatus == 'SUBMITTED')
              _lockedMessage(
                'Your marks have been submitted and are waiting '
                'for administrator verification.',
              ),
          ],
        ],
      ],
    );
  }

  // --------------------------------------------------
  // EXAM OVERVIEW
  // --------------------------------------------------

  Widget _examOverviewCard(
    Map<String, dynamic> exam,
    double maxMarks,
    double passMarks,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.assignment_outlined,
                color: Colors.white70,
                size: 19,
              ),
              SizedBox(width: 7),
              Text(
                'EXAMINATION OVERVIEW',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            exam['name']?.toString() ?? 'Examination',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            exam['classLabel']?.toString() ?? 'Class',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              _overviewPill(
                Icons.calendar_today_outlined,
                'Start: ${_formatDate(exam['startDate'])}',
              ),
              _overviewPill(
                Icons.event_outlined,
                'End: ${_formatDate(exam['endDate'])}',
              ),
              _overviewPill(
                Icons.grade_outlined,
                'Maximum: ${_number(maxMarks)}',
              ),
              _overviewPill(
                Icons.check_circle_outline,
                'Pass: ${_number(passMarks)}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _overviewPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.20),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: Colors.white,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // SUBJECT DROPDOWN
  // --------------------------------------------------

  Widget _subjectDropdown(List<String> subjects) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration(),
      child: DropdownButtonFormField<String>(
        value: selectedSubject,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Select Subject',
          labelStyle: TextStyle(color: _primary),
          prefixIcon: Icon(
            Icons.menu_book_rounded,
            color: _primary,
          ),
          filled: true,
          fillColor: _background,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: _primary,
              width: 1.5,
            ),
          ),
        ),
        items: subjects
            .map(
              (subject) => DropdownMenuItem(
                value: subject,
                child: Text(subject),
              ),
            )
            .toList(),
        onChanged: saving
            ? null
            : (value) {
                setState(() {
                  selectedSubject = value;
                  enteredMarks.clear();
                  absentByStudent.clear();
                });
              },
      ),
    );
  }

  // --------------------------------------------------
  // SUBJECT INFORMATION
  // --------------------------------------------------

  Widget _subjectInformationCard({
    required List<Map<String, dynamic>> students,
    required double subjectMaxMarks,
    required double subjectPassMarks,
    required String subjectStatus,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subject Information',
            style: TextStyle(
              color: _primary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 13),

          Wrap(
            spacing: 18,
            runSpacing: 12,
            children: [
              _examInfo(
                Icons.people_outline,
                'Students: ${students.length}',
              ),
              _examInfo(
                Icons.grade_outlined,
                'Maximum: ${_number(subjectMaxMarks)}',
              ),
              _examInfo(
                Icons.check_circle_outline,
                'Pass: ${_number(subjectPassMarks)}',
              ),
            ],
          ),

          const Divider(height: 24),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Submission status',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              _statusBadge(subjectStatus),
            ],
          ),

          if (subjectStatus == 'SUBMITTED') ...[
            const SizedBox(height: 10),
            _statusMessage(
              Icons.hourglass_top_rounded,
              'Your marks have been submitted and are waiting '
              'for administrator verification.',
              Colors.orange.shade800,
            ),
          ],

          if (subjectStatus == 'VERIFIED') ...[
            const SizedBox(height: 10),
            _statusMessage(
              Icons.verified_rounded,
              'Your subject marks have been verified. Editing is locked.',
              Colors.green.shade700,
            ),
          ],

          if (subjectStatus == 'RETURNED') ...[
            const SizedBox(height: 10),
            _statusMessage(
              Icons.replay_rounded,
              'The administrator returned these marks. '
              'You can edit them and submit again.',
              Colors.red.shade700,
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------
  // STUDENT MARKS CARD
  // --------------------------------------------------

  Widget _studentMarksCard({
    required Map<String, dynamic> student,
    required String subject,
    required double subjectMaxMarks,
    required bool canEdit,
    required bool isAbsent,
    required bool hasSavedAbsent,
    required ValueChanged<bool?> onAbsentChanged,
  }) {
    final profileId =
        student['studentProfileId']?.toString() ?? '';

    final marks = student['marks'] is Map
        ? Map<String, dynamic>.from(student['marks'])
        : <String, dynamic>{};

    final existingMark = marks[subject]?.toString() ?? '';

    final displayedMark = enteredMarks.containsKey(profileId)
        ? enteredMarks[profileId]!
        : existingMark;

    final name = student['name']?.toString() ?? 'Student';
    final admissionNo = student['admissionNo']?.toString().trim() ?? '';
    final rollNo = student['rollNo']?.toString().trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primary.withValues(alpha: 0.08),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: TextStyle(
                color: _primary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF202124),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),

                if (admissionNo.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Adm: $admissionNo',
                    style: const TextStyle(
                      color: Color(0xFF687386),
                      fontSize: 10,
                    ),
                  ),
                ],

                if (rollNo.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Roll: $rollNo',
                    style: const TextStyle(
                      color: Color(0xFF687386),
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 10),

          SizedBox(
            width: 112,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: ValueKey('${subject}_${profileId}_$isAbsent'),
                  initialValue: isAbsent
                      ? 'Absent'
                      : hasSavedAbsent && !enteredMarks.containsKey(profileId)
                          ? ''
                          : displayedMark,
                  readOnly: !canEdit || saving || isAbsent,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    color: isAbsent ? Colors.red.shade700 : _primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    labelText: isAbsent ? 'Status' : 'Marks',
                    labelStyle: TextStyle(
                      color: _primary,
                      fontSize: 11,
                    ),
                    hintText: '/ ${_number(subjectMaxMarks)}',
                    hintStyle: const TextStyle(
                      color: Colors.black38,
                      fontSize: 10,
                    ),
                    filled: true,
                    fillColor: canEdit ? Colors.white : _background,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 13,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: _border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(
                        color: _primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: canEdit
                      ? (value) {
                          setState(() {
                            enteredMarks[profileId] = value;
                            absentByStudent[profileId] = false;
                          });
                        }
                      : null,
                ),
                SizedBox(
                  height: 34,
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Absent', style: TextStyle(fontSize: 11)),
                    value: isAbsent,
                    onChanged: canEdit && !saving ? onAbsentChanged : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // SAVE MARKS
  // --------------------------------------------------

  Future<bool> _saveMarks({
    required String examId,
    required List<Map<String, dynamic>> students,
    required String subject,
    required double maxMarks,
  }) async {
    if (saving) return false;

    final marks = <Map<String, dynamic>>[];

    for (final student in students) {
      final profileId =
          student['studentProfileId']?.toString() ?? '';

      if (profileId.isEmpty) continue;

      final existingMarks = student['marks'] is Map
          ? Map<String, dynamic>.from(student['marks'])
          : <String, dynamic>{};

      if (absentByStudent[profileId] == true) {
        marks.add({
          'studentProfileId': profileId,
          'subject': subject,
          'marksObtained': 0,
          'isAbsent': true,
        });
        continue;
      }

      final wasSavedAbsent =
          (student['absentSubjects'] as List? ?? const [])
              .any((value) => value.toString() == subject);
      if (wasSavedAbsent &&
          absentByStudent[profileId] == false &&
          !enteredMarks.containsKey(profileId)) {
        continue;
      }

      final value = enteredMarks.containsKey(profileId)
          ? enteredMarks[profileId]!.trim()
          : existingMarks[subject]?.toString() ?? '';

      if (value.isEmpty) continue;

      final parsed = double.tryParse(value);

      if (parsed == null || parsed < 0 || parsed > maxMarks) {
        _showMessage(
          'Enter valid marks between 0 and ${_number(maxMarks)} '
          'for ${student['name'] ?? 'the student'}.',
          isError: true,
        );
        return false;
      }

      marks.add({
        'studentProfileId': profileId,
        'subject': subject,
        'marksObtained': parsed,
        'isAbsent': false,
      });
    }

    if (marks.isEmpty) {
      _showMessage(
        'Enter at least one mark before saving.',
        isError: true,
      );
      return false;
    }

    setState(() => saving = true);

    try {
      await ref.read(teacherExamRepositoryProvider).saveMarks(
            examId: examId,
            marks: marks,
          );

      enteredMarks.clear();

      ref.invalidate(teacherExamDetailProvider(examId));
      ref.invalidate(teacherExamsProvider);

      if (mounted) {
        _showMessage(
          '${marks.length} student marks saved successfully.',
        );
      }
      return true;
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Unable to save marks: $error',
          isError: true,
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  // --------------------------------------------------
  // CONFIRM SUBMISSION
  // --------------------------------------------------

  Future<void> _confirmSubmitSubject({
    required String examId,
    required String subjectId,
    required String subjectName,
    required List<Map<String, dynamic>> students,
    required double maxMarks,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          'Submit Subject Marks?',
          style: TextStyle(
            color: _primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Are you sure you want to submit $subjectName marks '
          'for administrator verification?\n\n'
          'You will not be able to edit these marks after submission '
          'unless the administrator returns them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.black54),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.send_rounded),
            label: const Text('Submit'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _submitSubject(
      examId: examId,
      subjectId: subjectId,
      subjectName: subjectName,
      students: students,
      maxMarks: maxMarks,
    );
  }

  // --------------------------------------------------
  // SUBMIT SUBJECT
  // --------------------------------------------------

  Future<void> _submitSubject({
    required String examId,
    required String subjectId,
    required String subjectName,
    required List<Map<String, dynamic>> students,
    required double maxMarks,
  }) async {
    if (subjectId.isEmpty) {
      _showMessage(
        'Subject configuration is missing. Please contact the administrator.',
        isError: true,
      );
      return;
    }

    if (saving) return;

    final saved = await _saveMarks(
      examId: examId,
      students: students,
      subject: subjectName,
      maxMarks: maxMarks,
    );
    if (!saved || !mounted) return;

    setState(() => saving = true);

    try {
      await ref.read(teacherExamRepositoryProvider).submitSubject(
            examId: examId,
            subjectId: subjectId,
          );

      enteredMarks.clear();

      ref.invalidate(teacherExamDetailProvider(examId));
      ref.invalidate(teacherExamsProvider);

      if (mounted) {
        _showMessage(
          '$subjectName submitted successfully for verification.',
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Unable to submit $subjectName: $error',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  // --------------------------------------------------
  // STATUS BADGE
  // --------------------------------------------------

  Widget _statusBadge(String status) {
    final Color color;
    final IconData icon;

    switch (status.toUpperCase()) {
      case 'SUBMITTED':
        color = Colors.orange;
        icon = Icons.hourglass_top_rounded;
        break;
      case 'VERIFIED':
        color = Colors.green;
        icon = Icons.verified_rounded;
        break;
      case 'RETURNED':
        color = Colors.red;
        icon = Icons.replay_rounded;
        break;
      default:
        color = Colors.blueGrey;
        icon = Icons.edit_note_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            status,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // INFO ROW
  // --------------------------------------------------

  Widget _examInfo(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: _primary,
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF687386),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // STATUS MESSAGE
  // --------------------------------------------------

  Widget _statusMessage(
    IconData icon,
    String message,
    Color color,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 11,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOCKED MESSAGE
  // --------------------------------------------------

  Widget _lockedMessage(String message) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _primary.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            color: _primary,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: _primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY CARD
  // --------------------------------------------------

  Widget _emptyCard({
    required IconData icon,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Icon(
            icon,
            size: 35,
            color: _primary,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF687386),
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // ERROR STATE
  // --------------------------------------------------

  Widget _errorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 45,
              color: _primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to load exam details',
              style: TextStyle(
                color: _primary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF687386),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                ref.invalidate(
                  teacherExamDetailProvider(widget.examId),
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

  // --------------------------------------------------
  // CARD DECORATION
  // --------------------------------------------------

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: _border),
    );
  }

  // --------------------------------------------------
  // DATE FORMAT
  // --------------------------------------------------

  String _formatDate(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return '-';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  // --------------------------------------------------
  // NUMBER FORMAT
  // --------------------------------------------------

  String _number(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  // --------------------------------------------------
  // SNACKBAR
  // --------------------------------------------------

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red.shade700 : _primary,
      ),
    );
  }
}
