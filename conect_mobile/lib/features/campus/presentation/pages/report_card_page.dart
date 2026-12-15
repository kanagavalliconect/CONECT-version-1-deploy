
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../shell/presentation/shell_page.dart';
import '../providers/campus_providers.dart';
import 'package:conect_mobile/features/auth/presentation/providers/auth_provider.dart';

class ReportCardPage extends ConsumerStatefulWidget {
  const ReportCardPage({super.key});

  @override
  ConsumerState<ReportCardPage> createState() => _ReportCardPageState();
}

class _ReportCardPageState extends ConsumerState<ReportCardPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int selectedExamIndex = 0;

  Color _performanceColor(double percentage) {
    if (percentage >= 75) return AppColors.success;
    if (percentage >= 60) return AppColors.warning;
    return AppColors.danger;
  }

  String _formatValue(dynamic value, {String fallback = '-'}) {
    if (value == null || value.toString().isEmpty) return fallback;
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    
    final role = ref.watch(authProvider).user?.role.toUpperCase();
    final isParentReport = role == 'PARENT';
    final isStudentReport = role == 'STUDENT';
    final showDrawer = isParentReport || isStudentReport;
    final reportAsync = ref.watch(reportCardProvider);

    return Scaffold(
      key: _scaffoldKey,
      drawer: isParentReport ? const AppDrawer() : null,
      appBar: AppBar(
        backgroundColor: showDrawer ? AppColors.primary : null,
        foregroundColor: showDrawer ? Colors.white : null,
        leading: showDrawer
            ? Builder(
                builder: (context) => IconButton(
                  tooltip: 'Open navigation menu',
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: () {
                    if (isParentReport) {
                      _scaffoldKey.currentState?.openDrawer();
                    } else {
                      ShellPage.shellScaffoldKey.currentState?.openDrawer();
                    }
                  },
                ),
              )
            : null,
        title: Text(
          'Report Card',
          style: TextStyle(
            color: showDrawer ? Colors.white : null,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(reportCardProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: reportAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.assignment_late_outlined,
                  size: 55,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Failed to load report card',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(reportCardProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (data) {
          if (data.exams.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(reportCardProvider);
                await ref.read(reportCardProvider.future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  SizedBox(height: 100),
                  Icon(
                    Icons.menu_book_outlined,
                    size: 60,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 16),
                  Center(
                    child: Text(
                      'No published exam results available yet.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            );
          }

          final examIndex = selectedExamIndex.clamp(
            0,
            data.exams.length - 1,
          );

          final exam = data.exams[examIndex];

          final student = data.student;
          final institution = data.institution;
          final attendance = data.attendance;

          final studentName = _formatValue(student['name']);
          final classRoom = student['classRoom'] is Map
              ? Map<String, dynamic>.from(student['classRoom'] as Map)
              : <String, dynamic>{};

          final className = _formatValue(
            classRoom['name'],
            fallback: 'Class not assigned',
          );

          final section = _formatValue(
            classRoom['section'],
            fallback: '',
          );

          final attendancePercentage =
              (attendance['percentage'] as num?)?.toDouble() ?? 0;

          final totalDays =
              (attendance['totalDays'] as num?)?.toInt() ?? 0;

          final presentDays =
              (attendance['presentDays'] as num?)?.toInt() ?? 0;

          final absentDays =
              (attendance['absentDays'] as num?)?.toInt() ?? 0;

          final performanceColor =
              _performanceColor(exam.percentage);

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(reportCardProvider);
              await ref.read(reportCardProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                // INSTITUTION DETAILS
                ConectCard(
                  child: Column(
                    children: [
                      if (institution['logoUrl'] != null &&
                          institution['logoUrl'].toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Image.network(
                            institution['logoUrl'].toString(),
                            height: 55,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.school, size: 40),
                          ),
                        )
                      else
                        Icon(
                          Icons.school,
                          size: 40,
                          color: AppColors.primary,
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _formatValue(
                          institution['name'],
                          fallback: 'Institution',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (institution['address'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            institution['address'].toString(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      const SizedBox(height: 5),
                      Text(
                        'Academic Year: ${_formatValue(institution['academicYear'])}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // STUDENT DETAILS
                ConectCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'STUDENT DETAILS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 27,
                            backgroundColor: AppColors.background,
                            backgroundImage:
                                student['avatarUrl'] != null &&
                                        student['avatarUrl']
                                            .toString()
                                            .isNotEmpty
                                    ? NetworkImage(
                                        student['avatarUrl'].toString(),
                                      )
                                    : null,
                            child: student['avatarUrl'] == null
                                ? const Icon(Icons.person, size: 30)
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  studentName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$className${section.isNotEmpty ? ' - $section' : ''}',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      _detailRow(
                        'Admission Number',
                        _formatValue(student['admissionNo']),
                      ),
                      _detailRow(
                        'Roll Number',
                        _formatValue(student['rollNo']),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ATTENDANCE
                const Text(
                  'Attendance Summary',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),

                ConectCard(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Attendance Percentage',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '${attendancePercentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: _performanceColor(
                                attendancePercentage,
                              ),
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value:
                              (attendancePercentage / 100).clamp(0.0, 1.0),
                          minHeight: 9,
                          backgroundColor: AppColors.background,
                          valueColor: AlwaysStoppedAnimation(
                            _performanceColor(attendancePercentage),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceAround,
                        children: [
                          _attendanceItem('Total Days', totalDays),
                          _attendanceItem('Present', presentDays),
                          _attendanceItem('Absent', absentDays),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // EXAM SELECTOR
                const Text(
                  'Examination Results',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),

                DropdownButtonFormField<int>(
                  value: examIndex,
                  decoration: InputDecoration(
                    labelText: 'Select Examination',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  items: List.generate(
                    data.exams.length,
                    (index) => DropdownMenuItem(
                      value: index,
                      child: Text(data.exams[index].name),
                    ),
                  ),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => selectedExamIndex = value);
                    }
                  },
                ),

                const SizedBox(height: 16),

                // EXAM SUMMARY
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        exam.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      if (exam.category.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          exam.category,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Text(
                        '${exam.percentage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 43,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'Overall Percentage',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${exam.totalObtained.toStringAsFixed(1)} / ${exam.totalMax.toStringAsFixed(1)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _whiteBadge('Grade: ${exam.grade}'),
                          _whiteBadge(
                            'Result: ${exam.result}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // SUBJECT COUNT SUMMARY
                Row(
                  children: [
                    Expanded(
                      child: _summaryCard(
                        'Subjects',
                        exam.subjects.length.toString(),
                        Icons.menu_book,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _summaryCard(
                        'Passed',
                        exam.subjectsPassed.toString(),
                        Icons.check_circle_outline,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _summaryCard(
                        'Failed',
                        exam.subjectsFailed.toString(),
                        Icons.cancel_outlined,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // SUBJECT DETAILS
                const Text(
                  'Subject-wise Performance',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),

                if (exam.subjects.isEmpty)
                  const ConectCard(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text('No subject marks available.'),
                      ),
                    ),
                  )
                else
                  ...exam.subjects.map((subject) {
                    final color =
                        _performanceColor(subject.percentage);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ConectCard(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    subject.subject,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  subject.grade,
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${subject.marksObtained.toStringAsFixed(1)} / ${subject.maxMarks}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${subject.percentage.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: LinearProgressIndicator(
                                value: (subject.percentage / 100)
                                    .clamp(0.0, 1.0),
                                minHeight: 7,
                                backgroundColor:
                                    AppColors.background,
                                valueColor:
                                    AlwaysStoppedAnimation(color),
                              ),
                            ),
                            if (subject.remarks != null &&
                                subject.remarks!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(
                                'Remarks: ${subject.remarks}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                            if (subject.passed != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    subject.passed!
                                        ? Icons.check_circle
                                        : Icons.cancel,
                                    size: 15,
                                    color: subject.passed!
                                        ? AppColors.success
                                        : AppColors.danger,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    subject.passed!
                                        ? 'Passed'
                                        : 'Failed',
                                    style: TextStyle(
                                      color: subject.passed!
                                          ? AppColors.success
                                          : AppColors.danger,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 20),

                if (data.generatedAt != null)
                  Center(
                    child: Text(
                      'Generated: ${data.generatedAt!.toLocal().toString().split('.').first}',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendanceItem(String label, int value) {
    return Column(
      children: [
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(String title, String value, IconData icon) {
    return ConectCard(
      child: Column(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _whiteBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
