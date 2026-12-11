import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/id_card_pdf_service.dart';
import '../../providers/teachers_provider.dart';
import '../../../data/models/teacher_model.dart';

class TeacherIdCardPage extends ConsumerWidget {
  final String teacherId;
  const TeacherIdCardPage({super.key, required this.teacherId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(teacherDetailProvider(teacherId));

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (s) => LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth =
                (constraints.maxWidth - 32).clamp(280.0, 540.0).toDouble();
            final details = <String, String>{
              'Employee': s.employeeNo,
              'Department': s.specialization ?? 'Faculty',
              'Qualification': s.qualification ?? '—',
            };
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  width: cardWidth,
                  child: Column(
                    children: [
                      AspectRatio(
                        aspectRatio: 1.586,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: t.primaryGradient,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.15),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(16),
                          child: _card(t, s),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(
                            width: 155,
                            child: OutlinedButton.icon(
                              onPressed: () => IdCardPdfService.printCard(
                                context,
                                name: s.name,
                                role: 'TEACHER',
                                id: s.employeeNo,
                                institution: 'CONECT CAMPUS',
                                photoUrl: s.avatarUrl ?? '',
                                details: details,
                              ),
                              icon: const Icon(Icons.print_outlined),
                              label: const Text('Print ID'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: t.primary,
                                side: BorderSide(color: t.primary),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 155,
                            child: FilledButton.icon(
                              onPressed: () => IdCardPdfService.downloadCard(
                                context,
                                name: s.name,
                                role: 'TEACHER',
                                id: s.employeeNo,
                                institution: 'CONECT CAMPUS',
                                photoUrl: s.avatarUrl ?? '',
                                details: details,
                              ),
                              icon: const Icon(Icons.download_rounded),
                              label: const Text('Download PDF'),
                              style: FilledButton.styleFrom(
                                backgroundColor: t.buttonPrimary,
                                foregroundColor: t.buttonText,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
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
          },
        ),
      ),
    );
  }

  Widget _card(ThemeTokens t, TeacherModel s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.school, color: t.textOnPrimary, size: 22),
            const SizedBox(width: 8),
            Text(
              'FACULTY ID CARD',
              style: TextStyle(
                color: t.textOnPrimary,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                fontSize: 11,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'TEACHER',
                style: TextStyle(
                  color: t.textOnPrimary,
                  fontWeight: FontWeight.w900,
                  fontSize: 9,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Row(
          children: [
            ClipOval(
              child: SizedBox(
                width: 68,
                height: 68,
                child: s.avatarUrl?.isNotEmpty == true
                    ? Image.network(
                        s.avatarUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _portraitFallback(t, s.name),
                      )
                    : _portraitFallback(t, s.name),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textOnPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Emp: ${s.employeeNo}',
                    style: TextStyle(
                      color: t.textOnPrimary.withOpacity(0.9),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    s.specialization ?? 'Faculty',
                    style: TextStyle(
                      color: t.textOnPrimary.withOpacity(0.9),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Spacer(),
        Row(
          children: [
            _badge(t, Icons.school, s.qualification ?? 'N/A'),
            const SizedBox(width: 8),
            _badge(t, Icons.verified, 'Verified'),
            const Spacer(),
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.qr_code_2, color: t.textOnPrimary, size: 24),
            ),
          ],
        ),
      ],
    );
  }

  Widget _badge(ThemeTokens t, IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.18),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: t.textOnPrimary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: t.textOnPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget _portraitFallback(ThemeTokens t, String name) => Container(
        color: Colors.white.withOpacity(0.25),
        alignment: Alignment.center,
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            color: t.textOnPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 24,
          ),
        ),
      );
}
