import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/teachers_provider.dart';
import '../../../data/models/teacher_model.dart';
import '../students/student_status_chip.dart';
import '../../../data/models/teacher_model.dart';

class TeacherProfilePage extends ConsumerWidget {
  final String teacherId;
  const TeacherProfilePage({super.key, required this.teacherId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(teacherDetailProvider(teacherId));

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('$e', style: TextStyle(color: t.danger)),
          ),
        ),
        data: (s) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerCard(t, s),
              const SizedBox(height: 16),
              _performanceCard(t, ref, s.id),
              const SizedBox(height: 16),
              _section(t, 'Contact', [
                _row(t, Icons.email, 'Email', s.email),
                _row(t, Icons.phone, 'Phone',
                    _valueOrNotProvided(s.phone)),
              ]),
              const SizedBox(height: 16),
              _section(t, 'Professional', [
                _row(t, Icons.school, 'Qualification',
                    _valueOrNotProvided(s.qualification)),
                _row(t, Icons.workspace_premium, 'Specialization',
                    _valueOrNotProvided(s.specialization)),
                _row(t, Icons.calendar_month, 'Joining Date',
                    _fmtDate(s.joiningDate)),
              ]),
              const SizedBox(height: 16),
              if (s.subjects.isNotEmpty)
                _section(
                  t,
                  'Subjects',
                  [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: s.subjects
                          .map(
                            (sub) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: t.accent.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                sub,
                                style: TextStyle(
                                  color: t.accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/admin/teachers/${s.id}/id-card'),
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text('ID Card'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.primary,
                        side: BorderSide(color: t.primary, width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        final changed = await context
                            .push<bool>('/admin/teachers/${s.id}/edit');
                        if (changed == true) {
                          ref.invalidate(teacherDetailProvider(s.id));
                          ref.invalidate(teachersListProvider);
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: t.primary,
                        foregroundColor: t.textOnPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _resetTeacherPassword(context, ref, s),
                  icon: const Icon(Icons.lock_reset_outlined),
                  label: const Text('Reset teacher password'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.primary,
                    side: BorderSide(color: t.primary, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _resetTeacherPassword(
    BuildContext context,
    WidgetRef ref,
    TeacherModel teacher,
  ) async {
    final t = ref.read(themeTokensProvider);
    final newPassword = await showDialog<String>(
      context: context,
      builder: (_) => TeacherPasswordResetDialog(
        teacherEmail: teacher.email,
        tokens: t,
      ),
    );
    if (newPassword == null) return;
    try {
      final message = await ref
          .read(teachersRepositoryProvider)
          .resetPassword(teacher.id, newPassword);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$message. Share the new password securely.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _performanceCard(ThemeTokens t, WidgetRef ref, String id) {
    final perfAsync = ref.watch(teacherPerformanceProvider(id));
    return perfAsync.when(
      loading: () => Container(
        height: 100,
        alignment: Alignment.center,
        child: CircularProgressIndicator(color: t.primary),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (p) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: CircularProgressIndicator(
                      value: p.attendancePercent / 100,
                      strokeWidth: 8,
                      color: p.attendancePercent >= 75
                          ? t.success
                          : p.attendancePercent >= 50
                              ? t.warning
                              : t.danger,
                      backgroundColor: t.border,
                    ),
                  ),
                  Text(
                    '${p.attendancePercent}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: t.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attendance (last 90 days)',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${p.presentDays} present of ${p.totalDays} days',
                    style: TextStyle(fontSize: 11.5, color: t.textMuted),
                  ),
                  if (p.classes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${p.classes.length} class${p.classes.length == 1 ? '' : 'es'} assigned',
                      style: TextStyle(fontSize: 11.5, color: t.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmArchive(BuildContext context, WidgetRef ref) async {
    final t = ref.read(themeTokensProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text('Archive teacher?', style: TextStyle(color: t.textPrimary)),
        content: Text(
          'The teacher will be marked INACTIVE and removed from active lists.',
          style: TextStyle(color: t.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Archive', style: TextStyle(color: t.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(teachersRepositoryProvider).archive(teacherId);
      ref.invalidate(teachersListProvider);
      if (context.mounted) context.pop(true);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _headerCard(ThemeTokens t, TeacherModel s) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: t.primaryGradient,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: Colors.white.withOpacity(0.2),
              backgroundImage: (s.avatarUrl != null && s.avatarUrl!.isNotEmpty)
                  ? NetworkImage(s.avatarUrl!)
                  : null,
              child: (s.avatarUrl == null || s.avatarUrl!.isEmpty)
                  ? Text(
                      s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: t.textOnPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 26,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    style: TextStyle(
                      color: t.textOnPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Emp ${s.employeeNo}'
                    '${s.specialization != null ? ' Â· ${s.specialization}' : ''}',
                    style: TextStyle(
                      color: t.textOnPrimary.withOpacity(0.85),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  StudentStatusChip(status: s.status),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _section(ThemeTokens t, String title, List<Widget> rows) => Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border, width: 1.2),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: t.textMuted,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            ...rows,
          ],
        ),
      );

  Widget _row(ThemeTokens t, IconData icon, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, size: 16, color: t.textMuted),
            const SizedBox(width: 8),
            SizedBox(
              width: 110,
              child: Text(label,
                  style: TextStyle(fontSize: 12, color: t.textMuted)),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );

  String _fmtDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return 'Not provided';
    return iso.split('T').first;
  }

  String _valueOrNotProvided(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? 'Not provided' : cleaned;
  }
}

class TeacherPasswordResetDialog extends StatefulWidget {
  final String teacherEmail;
  final ThemeTokens tokens;

  const TeacherPasswordResetDialog({
    super.key,
    required this.teacherEmail,
    required this.tokens,
  });

  @override
  State<TeacherPasswordResetDialog> createState() =>
      _TeacherPasswordResetDialogState();
}

class _TeacherPasswordResetDialogState
    extends State<TeacherPasswordResetDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    return AlertDialog(
      backgroundColor: t.surface,
      title: Text('Reset teacher password',
          style: TextStyle(color: t.textPrimary)),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Set a new password for ${widget.teacherEmail}. They can sign in with it immediately.',
              style: TextStyle(color: t.textMuted),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'New password'),
              validator: (value) => (value == null || value.length < 8)
                  ? 'Use at least 8 characters'
                  : null,
            ),
            TextFormField(
              controller: _confirmPassword,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              validator: (value) => value != _password.text
                  ? 'Passwords do not match'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _password.text);
            }
          },
          style: FilledButton.styleFrom(backgroundColor: t.primary),
          child: const Text('Reset password'),
        ),
      ],
    );
  }
}
