import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../shell/presentation/shell_page.dart';
import '../../data/models/homework_models.dart';
import '../providers/homework_providers.dart';

class TeacherHomeworkReviewsPage extends ConsumerStatefulWidget {
  const TeacherHomeworkReviewsPage({super.key});

  @override
  ConsumerState<TeacherHomeworkReviewsPage> createState() =>
      _TeacherHomeworkReviewsPageState();
}

class _TeacherHomeworkReviewsPageState
    extends ConsumerState<TeacherHomeworkReviewsPage> {
  Color get _primary => ref.read(themeTokensProvider).primary;
  Color get _background => ref.read(themeTokensProvider).background;
  Color get _surface => ref.read(themeTokensProvider).surface;
  Color get _textPrimary => ref.read(themeTokensProvider).textPrimary;
  Color get _textSecondary => ref.read(themeTokensProvider).textSecondary;
  Color get _border => ref.read(themeTokensProvider).border;
  Color get _lightMaroon => Color.alphaBlend(
      ref.read(themeTokensProvider).primary.withOpacity(0.06),
      ref.read(themeTokensProvider).surface);
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assignmentsAsync = ref.watch(homeworkAssignmentsProvider);
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: t.header,
        foregroundColor: t.appBarText,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          color: Colors.white,
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            if (shell?.hasDrawer ?? false) shell!.openDrawer();
          },
        ),
        title: Text(
          'Review Submissions',
          style: TextStyle(
            color: t.appBarText,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(homeworkAssignmentsProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: assignmentsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: _primary),
          ),
          error: (error, _) => _buildErrorState(context, ref, error),
          data: (assignments) {
            if (assignments.isEmpty) {
              return RefreshIndicator(
                color: _primary,
                onRefresh: () => _refresh(ref),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 120),
                    _emptyState(
                      icon: Icons.assignment_outlined,
                      title: 'No homework assignments found',
                      subtitle:
                          'Homework created by teachers will appear here.',
                    ),
                  ],
                ),
              );
            }

            final totalStudents = assignments.fold<int>(
              0,
              (sum, item) => sum + item.totalStudents,
            );

            final totalSubmitted = assignments.fold<int>(
              0,
              (sum, item) => sum + item.submittedCount,
            );

            final totalPending =
                (totalStudents - totalSubmitted).clamp(0, totalStudents);
            final query = _searchQuery.trim().toLowerCase();
            final visibleAssignments = assignments.where((item) {
              final matchesSearch = query.isEmpty ||
                  [item.title, item.subject, item.className, item.section]
                      .join(' ')
                      .toLowerCase()
                      .contains(query);
              final pending = item.submittedCount < item.totalStudents;
              final overdue = item.dueDate.isBefore(DateTime.now()) && pending;
              final matchesStatus = switch (_statusFilter) {
                'Needs review' => item.reviewedCount < item.submittedCount,
                'Pending' => pending,
                'Overdue' => overdue,
                'Reviewed' => item.submittedCount > 0 &&
                    item.reviewedCount >= item.submittedCount,
                _ => true,
              };
              return matchesSearch && matchesStatus;
            }).toList();

            return RefreshIndicator(
              color: _primary,
              onRefresh: () => _refresh(ref),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                children: [
                  _buildOverview(assignments.length),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMiniStat(
                          'Students',
                          totalStudents.toString(),
                          Icons.groups_outlined,
                          _primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMiniStat(
                          'Submitted',
                          totalSubmitted.toString(),
                          Icons.task_alt_rounded,
                          Colors.green.shade700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMiniStat(
                          'Pending',
                          totalPending.toString(),
                          Icons.pending_actions_rounded,
                          Colors.orange.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'All Assignments',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${assignments.length} total',
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'Search homework, subject or class',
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
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        'All',
                        'Needs review',
                        'Pending',
                        'Overdue',
                        'Reviewed'
                      ]
                          .map((status) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                    label: Text(status),
                                    selected: _statusFilter == status,
                                    onSelected: (_) =>
                                        setState(() => _statusFilter = status)),
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (visibleAssignments.isEmpty)
                    _emptyState(
                        icon: Icons.filter_alt_off_outlined,
                        title: 'No matching assignments',
                        subtitle: 'Change or clear your search and filters.')
                  else
                    ...visibleAssignments.map(
                      (assignment) {
                        final pending = (assignment.totalStudents -
                                assignment.submittedCount)
                            .clamp(0, assignment.totalStudents);

                        return _buildAssignmentCard(
                          context,
                          ref,
                          assignment,
                          pending,
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(homeworkAssignmentsProvider);
    await ref.read(homeworkAssignmentsProvider.future);
  }

  Widget _buildOverview(int count) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _lightMaroon,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: _primary,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.assignment_turned_in_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Homework Assignments',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  count.toString(),
                  style: TextStyle(
                    color: _primary,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Manage and review student submissions',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignmentCard(
    BuildContext context,
    WidgetRef ref,
    HomeworkAssignment assignment,
    int pending,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 8,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 16),
          iconColor: _primary,
          collapsedIconColor: _textSecondary,
          leading: Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: _lightMaroon,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.assignment_outlined,
              color: _primary,
            ),
          ),
          title: Text(
            assignment.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${assignment.subject} • ${assignment.className} - ${assignment.section}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Teacher: ${assignment.teacherName}',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '${assignment.submittedCount}/${assignment.totalStudents} students submitted',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          children: [
            Divider(color: _border, height: 18),
            if (assignment.description.isNotEmpty) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  assignment.description,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Wrap(
              spacing: 7,
              runSpacing: 8,
              children: [
                _statChip(
                  'Total: ${assignment.totalStudents}',
                  _primary,
                ),
                _statChip(
                  'Submitted: ${assignment.submittedCount}',
                  Colors.green.shade700,
                ),
                _statChip(
                  'Pending: $pending',
                  Colors.orange.shade800,
                ),
                _statChip(
                  'Reviewed: ${assignment.reviewedCount}',
                  Colors.blue.shade700,
                ),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 16,
                  color: _textSecondary,
                ),
                const SizedBox(width: 7),
                Text(
                  'Due: ${assignment.dueDate}',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Student Submissions',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Consumer(
              builder: (context, ref, _) {
                final submissionsAsync = ref.watch(
                  homeworkSubmissionsProvider(assignment.id),
                );

                return submissionsAsync.when(
                  loading: () => Padding(
                    padding: const EdgeInsets.all(22),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: _primary,
                      ),
                    ),
                  ),
                  error: (error, _) => Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Failed to load submissions: $error',
                      style: TextStyle(
                        color: _primary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  data: (submissions) {
                    if (submissions.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: _background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.inbox_outlined,
                              color: _textSecondary,
                              size: 30,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No student submissions yet.',
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: submissions.map((submission) {
                        return _buildSubmissionTile(
                          context,
                          ref,
                          assignment.id,
                          submission,
                        );
                      }).toList(),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionTile(
    BuildContext context,
    WidgetRef ref,
    String assignmentId,
    HomeworkSubmission submission,
  ) {
    final isReviewed = submission.marks != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _lightMaroon,
            child: Icon(
              Icons.person_outline_rounded,
              color: _primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  submission.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Status: ${submission.status}',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
                if (submission.marks != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Marks: ${submission.marks}',
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
                if (submission.feedback?.isNotEmpty == true) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Feedback: ${submission.feedback}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 7),
                _statChip(
                  isReviewed ? 'Reviewed' : 'Needs review',
                  isReviewed ? Colors.green.shade700 : Colors.orange.shade800,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Review submission',
            onPressed: () => _showReviewDialog(
              context,
              ref,
              assignmentId,
              submission,
            ),
            icon: Icon(
              Icons.rate_review_outlined,
              color: _primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 55,
            color: _textSecondary,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(
    BuildContext context,
    WidgetRef ref,
    Object error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: _primary,
            ),
            const SizedBox(height: 14),
            Text(
              'Unable to load homework',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                ref.invalidate(homeworkAssignmentsProvider);
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReviewDialog(
    BuildContext context,
    WidgetRef ref,
    String assignmentId,
    HomeworkSubmission submission,
  ) async {
    final marksController = TextEditingController(
      text: submission.marks?.toString() ?? '',
    );

    final feedbackController = TextEditingController(
      text: submission.feedback ?? '',
    );

    bool saving = false;

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: _surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                title: Text(
                  'Review ${submission.studentName}',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (submission.answer?.isNotEmpty == true) ...[
                        Text(
                          'Student Answer',
                          style: TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          submission.answer!,
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (submission.attachmentUrl?.isNotEmpty == true) ...[
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: _lightMaroon,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.attach_file_rounded,
                                color: _primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  submission.attachmentName ??
                                      'Student attachment available',
                                  style: TextStyle(
                                    color: _primary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        controller: marksController,
                        enabled: !saving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _dialogInputDecoration(
                          'Marks',
                          Icons.grade_outlined,
                        ),
                      ),
                      const SizedBox(height: 13),
                      TextField(
                        controller: feedbackController,
                        enabled: !saving,
                        maxLines: 3,
                        decoration: _dialogInputDecoration(
                          'Feedback',
                          Icons.feedback_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        saving ? null : () => Navigator.pop(dialogContext),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: _textSecondary),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            final marks = double.tryParse(
                              marksController.text.trim(),
                            );

                            if (marks == null || marks < 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: const Text('Enter valid marks.'),
                                ),
                              );
                              return;
                            }

                            setDialogState(() {
                              saving = true;
                            });

                            try {
                              await ref
                                  .read(homeworkRepositoryProvider)
                                  .reviewSubmission(
                                    submission.id,
                                    marks: marks,
                                    feedback: feedbackController.text.trim(),
                                  );

                              ref.invalidate(
                                homeworkSubmissionsProvider(assignmentId),
                              );
                              ref.invalidate(homeworkAssignmentsProvider);

                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: const Text(
                                      'Submission reviewed successfully.',
                                    ),
                                  ),
                                );
                              }
                            } catch (error) {
                              setDialogState(() {
                                saving = false;
                              });

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Review failed: $error'),
                                  ),
                                );
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save Review'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      marksController.dispose();
      feedbackController.dispose();
    }
  }

  InputDecoration _dialogInputDecoration(
    String label,
    IconData icon,
  ) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _textSecondary),
      filled: true,
      fillColor: _background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: _primary,
          width: 1.4,
        ),
      ),
    );
  }
}
