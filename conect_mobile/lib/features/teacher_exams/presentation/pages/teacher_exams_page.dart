import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/teacher_exam_providers.dart';
import '../../../shell/presentation/shell_page.dart';

class TeacherExamsPage extends ConsumerWidget {
  const TeacherExamsPage({super.key});

  static Color get _maroon => AppColors.primary;
  static Color get _background => AppColors.background;
  static Color get _text => AppColors.textPrimary;
  static Color get _muted => AppColors.textMuted;
  static const Color _border = Color(0xFFE5E7EB);
  static Color get _lightMaroon => AppColors.primary.withValues(alpha: 0.08);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examsAsync = ref.watch(teacherExamsProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _maroon,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: _maroon,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Examinations',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        leading: IconButton(
          tooltip: 'Open navigation menu',
          color: Colors.white,
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            shell?.openDrawer();
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(teacherExamsProvider),
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: examsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: _maroon),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 64,
                  width: 64,
                  decoration: BoxDecoration(
                    color: _lightMaroon,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.error_outline,
                    size: 34,
                    color: _maroon,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Unable to load examinations',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(teacherExamsProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _maroon,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
        data: (exams) {
          if (exams.isEmpty) {
            return _emptyState();
          }

          return RefreshIndicator(
            color: _maroon,
            onRefresh: () async {
              ref.invalidate(teacherExamsProvider);
              await ref.read(teacherExamsProvider.future);
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(18),
              itemCount: 4 + exams.length,
              itemBuilder: (context, index) {
                if (index == 0) return _buildOverview(exams.length);
                if (index == 1) return const SizedBox(height: 20);
                if (index == 2) {
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Assigned Examinations',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: _text),
                        ),
                      ),
                      Text('${exams.length} exams',
                          style: TextStyle(color: _muted, fontSize: 12)),
                    ],
                  );
                }
                if (index == 3) return const SizedBox(height: 14);
                return _examCard(context, exams[index - 4]);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildOverview(int total) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _maroon,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Examination Management',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'You have $total assigned examination${total == 1 ? '' : 's'}.',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Review  /  Enter Marks  /  Submit',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.assignment_outlined,
              color: Colors.white,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _examCard(BuildContext context, dynamic exam) {
    final name = exam['name']?.toString() ?? 'Examination';
    final category = exam['category']?.toString() ?? 'Exam';
    final examId = exam['id']?.toString() ?? '';

    final classroom = exam['classRoom'] is Map
        ? Map<String, dynamic>.from(exam['classRoom'])
        : <String, dynamic>{};

    final className = classroom['name']?.toString() ?? 'Class';
    final section = classroom['section']?.toString() ?? '';

    final classLabel = section.isNotEmpty ? '$className - $section' : className;

    final marksCount =
        exam['_count'] is Map ? (exam['_count']['marks'] ?? 0) : 0;

    final startDate = _formatDate(exam['startDate']);
    final endDate = _formatDate(exam['endDate']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: examId.isEmpty
            ? null
            : () => context.push('/teacher/exams/$examId'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    height: 42,
                    width: 42,
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.assignment_rounded,
                      color: _maroon,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _text,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '$category • $classLabel',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: _muted,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 15),
                child: Divider(height: 1, color: _border),
              ),
              Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  _info(
                    Icons.calendar_month_outlined,
                    '$startDate - $endDate',
                  ),
                  _info(
                    Icons.edit_note,
                    '$marksCount marks entered',
                  ),
                  _info(
                    Icons.grade_outlined,
                    'Maximum: ${exam['maxMarks'] ?? 100}',
                  ),
                ],
              ),
              const SizedBox(height: 17),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: examId.isEmpty
                          ? null
                          : () {
                              context.push(
                                '/teacher/exams/$examId/review',
                              );
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _maroon,
                        side: BorderSide(color: _maroon),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(
                        Icons.fact_check_outlined,
                        size: 17,
                      ),
                      label: const Text(
                        'Review Marks',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: examId.isEmpty
                          ? null
                          : () {
                              context.push('/teacher/exams/$examId');
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _maroon,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(
                        Icons.edit_note,
                        size: 18,
                      ),
                      label: const Text(
                        'Enter Marks',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: _maroon),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            color: _muted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 72,
              width: 72,
              decoration: BoxDecoration(
                color: _lightMaroon,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.assignment_outlined,
                size: 38,
                color: _maroon,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No examinations assigned',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _text,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Your assigned class exams will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _muted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '-';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}
