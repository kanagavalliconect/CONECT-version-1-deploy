
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../shell/presentation/shell_page.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class TeacherProfilePage extends ConsumerWidget {
  const TeacherProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;

    if (user == null) {
  return Scaffold(
    backgroundColor: t.surface,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: t.primary,
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      leading: IconButton(
        tooltip: 'Open navigation menu',
        icon: const Icon(Icons.menu_rounded),
        onPressed: () {
          ShellPage.shellScaffoldKey.currentState?.openDrawer();
        },
      ),
      title: const Text(
        'My Profile',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    body: const Center(
      child: Text('User information is unavailable.'),
    ),
  );
}

    

    return Scaffold(
      backgroundColor: t.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded),
          color: Colors.white,
          onPressed: () {
            ShellPage.shellScaffoldKey.currentState?.openDrawer();
          },
        ),
        title: const Text(
          'My Profile',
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
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: t.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 45,
                    backgroundColor: Colors.white24,
                    backgroundImage: user.avatarUrl != null &&
                            user.avatarUrl!.isNotEmpty
                        ? NetworkImage(user.avatarUrl!)
                        : null,
                    child: user.avatarUrl == null ||
                            user.avatarUrl!.isEmpty
                        ? Text(
                            user.displayName.isNotEmpty
                                ? user.displayName[0].toUpperCase()
                                : 'T',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    user.email,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      user.role,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            Text(
              'Personal Information',
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            _ProfileInfoTile(
              icon: Icons.person_outline,
              title: 'Full Name',
              value: user.displayName,
              color: t.primary,
            ),
            _ProfileInfoTile(
              icon: Icons.email_outlined,
              title: 'Email Address',
              value: user.email,
              color: Colors.blue,
            ),
            _ProfileInfoTile(
              icon: Icons.badge_outlined,
              title: 'Account Role',
              value: user.role,
              color: Colors.deepPurple,
            ),

            const SizedBox(height: 20),

            Text(
              'Institution Information',
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            _ProfileInfoTile(
              icon: Icons.school_outlined,
              title: 'Institution Name',
              value: user.schoolName?.isNotEmpty == true
                  ? user.schoolName!
                  : 'Not available',
              color: Colors.teal,
            ),
            _ProfileInfoTile(
              icon: Icons.domain_outlined,
              title: 'Institution Type',
              value: user.institutionType,
              color: Colors.orange,
            ),
            _ProfileInfoTile(
              icon: Icons.fingerprint,
              title: 'Account ID',
              value: user.id,
              color: Colors.blueGrey,
            ),
            _ProfileInfoTile(
              icon: Icons.account_balance_outlined,
              title: 'Institution ID',
              value: user.schoolId.isNotEmpty
                  ? user.schoolId
                  : 'Not available',
              color: Colors.indigo,
            ),

            const SizedBox(height: 20),

            Text(
              'Profile information is loaded from your logged-in account.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;

  const _ProfileInfoTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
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
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        subtitle: SelectableText(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
