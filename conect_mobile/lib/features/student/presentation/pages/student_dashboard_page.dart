import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/app_drawer.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../providers/student_dashboard_provider.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';

class StudentDashboardPage extends ConsumerWidget {
  const StudentDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final dashboard = ref.watch(studentDashboardProvider);
    final timetable = ref.watch(studentTimetableProvider);

    return Scaffold(
      key: shellScaffoldKey,
      backgroundColor: t.surface,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(
              Icons.menu,
              color: Colors.white,
              size: 28,
            ),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
        title: const Text(
          'Student Dashboard',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          const NotificationBell(
            iconColor: Colors.white,
            buttonColor: Colors.transparent,
          ),
          IconButton(
            tooltip: 'Refresh dashboard',
            icon: const Icon(
              Icons.refresh,
              color: Colors.white,
            ),
            onPressed: () {
              ref.invalidate(studentDashboardProvider);
              ref.invalidate(studentTimetableProvider);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: dashboard.when(
          loading: () => Center(
            child: CircularProgressIndicator(
              color: t.primary,
            ),
          ),
          error: (error, stack) => _ErrorView(
            message: error.toString(),
            onRetry: () {
              ref.invalidate(studentDashboardProvider);
              ref.invalidate(studentTimetableProvider);
            },
            primary: t.primary,
            textColor: t.textPrimary,
            mutedColor: t.textMuted,
          ),
          data: (data) => RefreshIndicator(
            color: t.primary,
            onRefresh: () async {
              ref.invalidate(studentDashboardProvider);
              ref.invalidate(studentTimetableProvider);

              await Future.wait([
                ref.read(studentDashboardProvider.future),
                ref.read(studentTimetableProvider.future),
              ]);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                // WELCOME CARD
                _WelcomeCard(
                  data: data,
                  primary: t.primary,
                ),

                const SizedBox(height: 22),

                _SectionTitle(
                  title: 'Your Overview',
                  textColor: t.textPrimary,
                ),

                const SizedBox(height: 12),

                // DASHBOARD STATISTICS
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.35,
                  children: [
                    _StatCard(
                      title: 'Attendance',
                      value: '${data.attendancePercentage}%',
                      subtitle: 'Last 30 days',
                      icon: Icons.fact_check_rounded,
                      color: t.primary,
                      surface: t.surface,
                      border: t.border,
                      textColor: t.textPrimary,
                      mutedColor: t.textMuted,
                    ),
                    _StatCard(
                      title: 'Pending Fees',
                      value: '₹${data.pendingFees.toStringAsFixed(0)}',
                      subtitle: 'Amount due',
                      icon: Icons.account_balance_wallet_rounded,
                      color: t.warning,
                      surface: t.surface,
                      border: t.border,
                      textColor: t.textPrimary,
                      mutedColor: t.textMuted,
                    ),
                    _StatCard(
                      title: 'Homework',
                      value: '${data.pendingHomework}',
                      subtitle: 'Pending tasks',
                      icon: Icons.menu_book_rounded,
                      color: t.secondary,
                      surface: t.surface,
                      border: t.border,
                      textColor: t.textPrimary,
                      mutedColor: t.textMuted,
                    ),
                    _StatCard(
                      title: 'Examinations',
                      value: '${data.upcomingExams}',
                      subtitle: 'Upcoming exams',
                      icon: Icons.edit_calendar_rounded,
                      color: t.purple,
                      surface: t.surface,
                      border: t.border,
                      textColor: t.textPrimary,
                      mutedColor: t.textMuted,
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                _SectionTitle(
                  title: 'My Details',
                  textColor: t.textPrimary,
                ),

                const SizedBox(height: 12),

                _DetailsCard(
                  data: data,
                  surface: t.surface,
                  border: t.border,
                  textColor: t.textPrimary,
                  mutedColor: t.textMuted,
                  primary: t.primary,
                ),

                const SizedBox(height: 24),

                _SectionTitle(
                  title: "Today's Timetable",
                  textColor: t.textPrimary,
                ),

                const SizedBox(height: 12),

                timetable.when(
                  loading: () => _LoadingCard(primary: t.primary),
                  error: (error, stack) => _InlineError(
                    message: 'Could not load timetable.',
                    primary: t.primary,
                    onRetry: () {
                      ref.invalidate(studentTimetableProvider);
                    },
                  ),
                  data: (schedule) => _TimetableCard(
                    data: schedule,
                    primary: t.primary,
                    surface: t.surface,
                    border: t.border,
                    textColor: t.textPrimary,
                    mutedColor: t.textMuted,
                  ),
                ),

                const SizedBox(height: 24),

                _SectionTitle(
                  title: 'Upcoming Exams',
                  textColor: t.textPrimary,
                ),

                const SizedBox(height: 12),

                _ExamList(
                  exams: data.examItems,
                  primary: t.primary,
                  surface: t.surface,
                  border: t.border,
                  textColor: t.textPrimary,
                  mutedColor: t.textMuted,
                ),

                // DISCIPLINE HISTORY
                const SizedBox(height: 24),

                _SectionTitle(
                  title: 'Student Discipline',
                  textColor: t.textPrimary,
                ),

                const SizedBox(height: 12),

                _DisciplineHistoryCard(
                  primary: t.primary,
                  surface: t.surface,
                  border: t.border,
                  textColor: t.textPrimary,
                  mutedColor: t.textMuted,
                ),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DisciplineHistoryCard extends StatelessWidget {
  final Color primary;
  final Color surface;
  final Color border;
  final Color textColor;
  final Color mutedColor;

  _DisciplineHistoryCard({
    required this.primary,
    required this.surface,
    required this.border,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          context.push('/student/discipline');
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                height: 50,
                width: 50,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.history_edu_rounded,
                  color: primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Discipline History',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'View discipline reports sent by your teachers',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: mutedColor,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================================================
// WELCOME CARD
// ======================================================

class _WelcomeCard extends StatelessWidget {
  final StudentDashboardData data;
  final Color primary;

  _WelcomeCard({
    required this.data,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final section = data.section.isEmpty ? '' : ' • ${data.section}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.waving_hand_rounded,
                color: Colors.white,
                size: 21,
              ),
              SizedBox(width: 8),
              Text(
                'Welcome back!',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            data.studentName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeaderBadge(
                icon: Icons.school_rounded,
                text: '${data.className}$section',
              ),
              _HeaderBadge(
                icon: Icons.confirmation_number_rounded,
                text: 'Roll No: ${data.rollNo}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ======================================================
// HEADER BADGE
// ======================================================

class _HeaderBadge extends StatelessWidget {
  final IconData icon;
  final String text;

  _HeaderBadge({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: Colors.white,
            size: 15,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// SECTION TITLE
// ======================================================

class _SectionTitle extends StatelessWidget {
  final String title;
  final Color textColor;

  const _SectionTitle({
    required this.title,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: textColor,
      ),
    );
  }
}

// ======================================================
// STATISTICS CARD
// ======================================================

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color surface;
  final Color border;
  final Color textColor;
  final Color mutedColor;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.surface,
    required this.border,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 20,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.arrow_outward_rounded,
                size: 16,
                color: mutedColor,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ======================================================
// STUDENT DETAILS CARD
// ======================================================

class _DetailsCard extends StatelessWidget {
  final StudentDashboardData data;
  final Color surface;
  final Color border;
  final Color textColor;
  final Color mutedColor;
  final Color primary;

  _DetailsCard({
    required this.data,
    required this.surface,
    required this.border,
    required this.textColor,
    required this.mutedColor,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          _DetailRow(
            label: 'Admission number',
            value: data.admissionNo,
            icon: Icons.badge_outlined,
            textColor: textColor,
            mutedColor: mutedColor,
            primary: primary,
          ),
          Divider(height: 22, color: border),
          _DetailRow(
            label: 'Class',
            value:
                '${data.className}${data.section.isEmpty ? '' : ' - ${data.section}'}',
            icon: Icons.class_outlined,
            textColor: textColor,
            mutedColor: mutedColor,
            primary: primary,
          ),
          Divider(height: 22, color: border),
          _DetailRow(
            label: 'Roll number',
            value: data.rollNo,
            icon: Icons.format_list_numbered,
            textColor: textColor,
            mutedColor: mutedColor,
            primary: primary,
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color textColor;
  final Color mutedColor;
  final Color primary;

  _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.textColor,
    required this.mutedColor,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          color: primary,
          size: 19,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: mutedColor,
              fontSize: 13,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

// ======================================================
// TIMETABLE CARD
// ======================================================

class _TimetableCard extends StatelessWidget {
  final StudentTimetableData data;
  final Color primary;
  final Color surface;
  final Color border;
  final Color textColor;
  final Color mutedColor;

  _TimetableCard({
    required this.data,
    required this.primary,
    required this.surface,
    required this.border,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    if (data.items.isEmpty) {
      return _EmptyCard(
        icon: Icons.event_busy_rounded,
        message: 'No timetable available for today.',
        surface: surface,
        border: border,
        textColor: mutedColor,
      );
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        children: data.items.map((period) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    '${period['period'] ?? '-'}',
                    style: TextStyle(
                      color: primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        period['subject']?.toString() ?? 'Subject',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        period['teacherName']?.toString() ??
                            'Teacher not assigned',
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${period['startTime'] ?? ''} - ${period['endTime'] ?? ''}',
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ======================================================
// UPCOMING EXAMS
// ======================================================

class _ExamList extends StatelessWidget {
  final List<Map<String, dynamic>> exams;
  final Color primary;
  final Color surface;
  final Color border;
  final Color textColor;
  final Color mutedColor;

  _ExamList({
    required this.exams,
    required this.primary,
    required this.surface,
    required this.border,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    if (exams.isEmpty) {
      return _EmptyCard(
        icon: Icons.event_available_rounded,
        message: 'No upcoming published exams.',
        surface: surface,
        border: border,
        textColor: mutedColor,
      );
    }

    return Column(
      children: exams.map((exam) {
        final start = DateTime.tryParse(
          exam['startDate']?.toString() ?? '',
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(
                Icons.assignment_rounded,
                color: primary,
                size: 25,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exam['name']?.toString() ?? 'Exam',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      exam['category']?.toString() ?? 'Examination',
                      style: TextStyle(
                        fontSize: 12,
                        color: mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                start == null
                    ? 'Date TBA'
                    : '${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')}/${start.year}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ======================================================
// EMPTY CARD
// ======================================================

class _EmptyCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color surface;
  final Color border;
  final Color textColor;

  const _EmptyCard({
    required this.icon,
    required this.message,
    required this.surface,
    required this.border,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 28,
            color: textColor,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: textColor),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// LOADING CARD
// ======================================================

class _LoadingCard extends StatelessWidget {
  final Color primary;

  _LoadingCard({
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: CircularProgressIndicator(
          color: primary,
        ),
      ),
    );
  }
}

// ======================================================
// INLINE ERROR
// ======================================================

class _InlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final Color primary;

  _InlineError({
    required this.message,
    required this.onRetry,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(message),
        ),
        TextButton(
          onPressed: onRetry,
          style: TextButton.styleFrom(
            foregroundColor: primary,
          ),
          child: const Text('Retry'),
        ),
      ],
    );
  }
}

// ======================================================
// DASHBOARD ERROR
// ======================================================

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final Color primary;
  final Color textColor;
  final Color mutedColor;

  _ErrorView({
    required this.message,
    required this.onRetry,
    required this.primary,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to load student dashboard',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: mutedColor,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
