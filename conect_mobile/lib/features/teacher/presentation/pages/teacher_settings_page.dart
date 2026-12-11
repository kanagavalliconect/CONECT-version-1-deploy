import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../shell/presentation/shell_page.dart';

class TeacherSettingsPage extends ConsumerStatefulWidget {
  const TeacherSettingsPage({super.key});

  @override
  ConsumerState<TeacherSettingsPage> createState() =>
      _TeacherSettingsPageState();
}

class _TeacherSettingsPageState extends ConsumerState<TeacherSettingsPage> {
  bool attendanceNotifications = true;
  bool homeworkNotifications = true;
  bool examNotifications = true;
  bool announcementNotifications = true;

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: t.surface,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () => ShellPage.shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SettingsProfileCard(
              primary: t.primary,
              onTap: () => context.push('/teacher/profile'),
            ),

            const SizedBox(height: 22),

            _sectionTitle('Account', t.textPrimary),
            _SettingsTile(
              icon: Icons.person_outline,
              title: 'My Profile',
              subtitle: 'View and update your personal information',
              color: t.primary,
              onTap: () => context.push('/teacher/profile'),
            ),
            _SettingsTile(
              icon: Icons.lock_outline,
              title: 'Change Password',
              subtitle: 'Update your account password',
              color: Colors.deepPurple,
              onTap: () {
                _showInformationDialog(
                  context,
                  'Change Password',
                  'Connect this option to your existing password update screen or API.',
                );
              },
            ),

            const SizedBox(height: 20),

            _sectionTitle('Notifications', t.textPrimary),
            _SettingsSwitchTile(
              icon: Icons.fact_check_outlined,
              title: 'Attendance Notifications',
              subtitle: 'Receive attendance-related updates',
              value: attendanceNotifications,
              onChanged: (value) {
                setState(() => attendanceNotifications = value);
              },
            ),
            _SettingsSwitchTile(
              icon: Icons.assignment_outlined,
              title: 'Homework Notifications',
              subtitle: 'Receive homework and submission updates',
              value: homeworkNotifications,
              onChanged: (value) {
                setState(() => homeworkNotifications = value);
              },
            ),
            _SettingsSwitchTile(
              icon: Icons.quiz_outlined,
              title: 'Examination Notifications',
              subtitle: 'Receive examination reminders',
              value: examNotifications,
              onChanged: (value) {
                setState(() => examNotifications = value);
              },
            ),
            _SettingsSwitchTile(
              icon: Icons.campaign_outlined,
              title: 'School Announcements',
              subtitle: 'Receive important school announcements',
              value: announcementNotifications,
              onChanged: (value) {
                setState(() => announcementNotifications = value);
              },
            ),

            const SizedBox(height: 20),

            _sectionTitle('Support', t.textPrimary),
            _SettingsTile(
              icon: Icons.help_outline,
              title: 'Help & Support',
              subtitle: 'Get assistance with the application',
              color: Colors.teal,
              onTap: () {
                _showInformationDialog(
                  context,
                  'Help & Support',
                  'Please contact your institution administrator for assistance.',
                );
              },
            ),
            _SettingsTile(
              icon: Icons.info_outline,
              title: 'About Conect',
              subtitle: 'Application information and version',
              color: Colors.blue,
              onTap: () {
                showAboutDialog(
                  context: context,
                  applicationName: 'Conect',
                  applicationVersion: '1.0.0',
                  applicationLegalese: 'Education Management Platform',
                );
              },
            ),
            _SettingsTile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privacy & Security',
              subtitle: 'Information about account privacy',
              color: Colors.orange,
              onTap: () {
                _showInformationDialog(
                  context,
                  'Privacy & Security',
                  'Your account access is controlled by your institution. '
                      'Contact your administrator for account-related assistance.',
                );
              },
            ),

            const SizedBox(height: 24),

            Center(
              child: Text(
                'Conect • Teacher Portal',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showInformationDialog(
    BuildContext context,
    String title,
    String message,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _SettingsProfileCard extends StatelessWidget {
  final Color primary;
  final VoidCallback onTap;

  _SettingsProfileCard({
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: primary,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 29,
              backgroundColor: Colors.white24,
              child: Icon(
                Icons.person,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Teacher Account',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'View your profile details',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white,
              size: 17,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: Theme.of(context).dividerColor.withOpacity(0.25),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 5,
        ),
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.10),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: Theme.of(context).dividerColor.withOpacity(0.25),
        ),
      ),
      child: SwitchListTile(
        secondary: Icon(icon, color: Colors.blueGrey),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        value: value,
        activeColor: Theme.of(context).colorScheme.primary,
        onChanged: onChanged,
      ),
    );
  }
}
