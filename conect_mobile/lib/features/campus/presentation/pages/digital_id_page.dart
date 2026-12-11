import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../../shared/id_card_pdf_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class DigitalIdPage extends ConsumerWidget {
  const DigitalIdPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final t = ref.watch(themeTokensProvider);
    if (user == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final idPrefix = user.id.length > 6 ? user.id.substring(0, 6) : user.id;
    final idString = 'CAMP-${idPrefix.toUpperCase()}';
    final role = user.role.toUpperCase();
    final details = <String, String>{
      'Email': user.email,
      'Institution': user.schoolName ?? 'Campus',
    };

    return Scaffold(
      drawer: const AppDrawer(),
      backgroundColor: t.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.appBar,
        foregroundColor: t.appBarText,
        iconTheme: IconThemeData(color: t.appBarIcon),
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        title: Text(
          'Digital ID Card',
          style: TextStyle(color: t.appBarText, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AspectRatio(
                aspectRatio: 1.586,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: t.primaryGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: t.primary.withOpacity(0.3),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.school_rounded,
                              color: t.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              user.schoolName ?? 'Campus Connect',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 72,
                              height: 86,
                              child: user.avatarUrl?.isNotEmpty == true
                                  ? Image.network(
                                      user.avatarUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _initials(user.displayName),
                                    )
                                  : _initials(user.displayName),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  role,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'ID: $idString',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _info('Account', 'Verified'),
                          _info('ID', idString),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 155,
                  child: OutlinedButton.icon(
                    onPressed: () => IdCardPdfService.printCard(
                      context,
                      name: user.displayName,
                      role: role,
                      id: idString,
                      institution: user.schoolName ?? 'Campus Connect',
                      photoUrl: user.avatarUrl ?? '',
                      details: details,
                    ),
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Print ID'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.primary,
                      side: BorderSide(color: t.primary),
                    ),
                  ),
                ),
                SizedBox(
                  width: 155,
                  child: FilledButton.icon(
                    onPressed: () => IdCardPdfService.downloadCard(
                      context,
                      name: user.displayName,
                      role: role,
                      id: idString,
                      institution: user.schoolName ?? 'Campus Connect',
                      photoUrl: user.avatarUrl ?? '',
                      details: details,
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Download PDF'),
                    style: FilledButton.styleFrom(
                      backgroundColor: t.buttonPrimary,
                      foregroundColor: t.buttonText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _initials(String name) => Container(
        color: Colors.white.withOpacity(0.2),
        alignment: Alignment.center,
        child: Text(
          name.isEmpty ? '?' : name[0].toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  Widget _info(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 10,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
