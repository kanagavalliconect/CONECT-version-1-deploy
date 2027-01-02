import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import 'admin_lesson_plan_page.dart';
import 'faculty_lesson_plan_page.dart';
import 'student_lesson_plan_page.dart';
import 'parent_lesson_plan_page.dart';
import '../providers/lesson_plan_provider.dart';
import '../models/lesson_plan_model.dart';

/// Role-based dispatcher: shows the appropriate lesson-plan page per role.
class LessonPlanHomePage extends ConsumerWidget {
  final String collegeId;
  const LessonPlanHomePage({super.key, required this.collegeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).user?.role ?? '';

    final Widget page;
    switch (role) {
      case 'COLLEGE_ADMIN':
      case 'SUPER_ADMIN':
        page = const AdminLessonPlanPage();
        break;
      case 'COLLEGE_FACULTY':
        page = const FacultyLessonPlanPage();
        break;
      case 'COLLEGE_STUDENT':
      case 'STUDENT':
        page = const StudentLessonPlanPage();
        break;
      case 'PARENT':
        page = const ParentLessonPlanPage();
        break;
      default:
        page = const SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Lesson plans not available for your role.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted)),
            ),
          ),
        );
    }

    return Scaffold(backgroundColor: AppColors.background, body: page);
  }
}

/// Full lesson plan detail.
class LessonPlanDetailPage extends ConsumerWidget {
  final String id;
  const LessonPlanDetailPage({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(lessonPlanDetailProvider(id));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(context),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: async.when(
                      data: (p) => _DetailView(plan: p),
                      loading: () => const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primary)),
                      error: (e, _) => Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(children: [
                            const Icon(Icons.cloud_off_rounded,
                                size: 48, color: AppColors.danger),
                            const SizedBox(height: 12),
                            Text('Error: $e',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: AppColors.danger)),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => ref
                                  .invalidate(lessonPlanDetailProvider(id)),
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: AppColors.textWhite),
                              child: const Text('Retry'),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              4, MediaQuery.of(context).padding.top + 8, 12, 24),
          child: Row(children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.maybePop(context),
            ),
            const Expanded(
              child: Text('Lesson Plan Detail',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          ]),
        ),
      );
}

class _DetailView extends StatelessWidget {
  final LessonPlanModel plan;
  const _DetailView({required this.plan});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
          12, 10, 12, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        _banner(),
        _section('Description', Icons.notes_rounded, [
          Text(plan.lessonTitle ?? '-', style: _body),
        ]),
        _section('Learning Objectives', Icons.flag_rounded,
            [for (final o in plan.objectives) _bullet(o.description)]),
        _section('Classroom Activities', Icons.groups_rounded,
            [for (final a in plan.activities) _bullet(a.title)]),
        _section('Assessments', Icons.fact_check_rounded, [
          for (final a in plan.assessments)
            _bullet('${a.type ?? 'Assessment'}: ${a.description ?? '-'}')
        ]),
        _section('Attachments', Icons.attach_file_rounded, [
          for (final a in plan.attachments)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                const Icon(Icons.insert_drive_file_rounded,
                    size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(a.fileName, style: _body)),
              ]),
            ),
        ]),
      ],
    );
  }

  static const _body = TextStyle(
      fontSize: 14, height: 1.35, color: AppColors.textPrimary);

  Widget _banner() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(plan.topic,
              style: const TextStyle(
                  fontSize: 19,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _chip(Icons.menu_book_rounded, plan.subject?.name ?? '-'),
            _chip(Icons.person_rounded, plan.staff?.name ?? '-'),
            _chip(Icons.groups_rounded, plan.batchDivision ?? '-'),
          ]),
        ]),
      );

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: Colors.white24, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
        ]),
      );

  Widget _section(String title, IconData icon, List<Widget> items) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ClipPath(
                clipper: _TabClipper(),
                child: Container(
                  width: 240,
                  height: 36,
                  padding: const EdgeInsets.only(left: 14, right: 36),
                  decoration: const BoxDecoration(
                      gradient: AppColors.primaryGradient),
                  child: Row(children: [
                    Icon(icon, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.primary.withOpacity(.10),
                      blurRadius: 12,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: items.isEmpty
                    ? const [
                        Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text('None added',
                              style: TextStyle(
                                  fontSize: 13, color: AppColors.textMuted)),
                        ),
                      ]
                    : items,
              ),
            ),
          ],
        ),
      );

  Widget _bullet(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, size: 7, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: _body)),
        ]),
      );
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}