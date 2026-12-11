import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/settings_provider.dart';
import '../../../data/models/settings_models.dart';
import '../../../data/models/settings_models.dart';

class NotificationPreferencesPage extends ConsumerStatefulWidget {
  const NotificationPreferencesPage({super.key});

  @override
  ConsumerState<NotificationPreferencesPage> createState() =>
      _NotificationPreferencesPageState();
}

class _NotificationPreferencesPageState
    extends ConsumerState<NotificationPreferencesPage> {
  NotificationPreferencesModel? _prefs;
  bool _saving = false;

  Future<void> _load() async {
    if (_prefs != null) return;
    final p = await ref.read(notificationPrefsProvider.future);
    _prefs = p;
    if (mounted) setState(() {});
  }

  Future<void> _toggle(NotificationPreferencesModel next) async {
    setState(() {
      _prefs = next;
      _saving = true;
    });
    try {
      await ref
          .read(settingsRepositoryProvider)
          .updateNotificationPreferences(next);
      ref.invalidate(notificationPrefsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(notificationPrefsProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (prefs) {
          _load();
          final p = _prefs ?? prefs;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Push Notification Preferences',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: t.textPrimary)),
              const SizedBox(height: 4),
              Text('Toggle which alerts you want to receive',
                  style: TextStyle(fontSize: 12, color: t.textMuted)),
              const SizedBox(height: 16),
              _switchTile(
                t,
                'Attendance Alerts',
                'Get notified when student attendance drops below 75%',
                p.attendanceAlerts,
                (v) => _toggle(p.copyWith(attendanceAlerts: v)),
              ),
              _switchTile(
                t,
                'Fee Reminders',
                'Receive reminders for pending and overdue fees',
                p.feeReminders,
                (v) => _toggle(p.copyWith(feeReminders: v)),
              ),
              _switchTile(
                t,
                'Exam Results',
                'Alert when exams are published',
                p.examResults,
                (v) => _toggle(p.copyWith(examResults: v)),
              ),
              _switchTile(
                t,
                'Announcements',
                'Important campus announcements',
                p.announcements,
                (v) => _toggle(p.copyWith(announcements: v)),
              ),
              _switchTile(
                t,
                'Weekly Digest',
                'Summary email every Monday morning',
                p.weeklyDigest,
                (v) => _toggle(p.copyWith(weeklyDigest: v)),
              ),
              if (_saving)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: t.primary),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _switchTile(
    ThemeTokens t,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: t.textPrimary)),
                Text(subtitle,
                    style: TextStyle(fontSize: 11, color: t.textMuted)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeColor: t.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
