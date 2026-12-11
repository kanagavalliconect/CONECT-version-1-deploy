import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../features/admin/presentation/providers/super_admin_provider.dart'; // Uses your real institution provider

class ThemeLibraryPage extends ConsumerWidget {
  const ThemeLibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final institutionsAsync = ref.watch(superAdminInstitutionsProvider);

    return Scaffold(
      backgroundColor: SuperAdminTheme.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Institution Theme Control',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: SuperAdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Assign and override themes for specific institutions.',
              style: TextStyle(color: SuperAdminTheme.textMuted),
            ),
            const SizedBox(height: 24),
            institutionsAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: SuperAdminTheme.maroonPrimary)),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (institutions) {
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 350,
                    mainAxisExtent: 160,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: institutions.length,
                  itemBuilder: (context, index) {
                    final inst = institutions[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: SuperAdminTheme.border),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: SuperAdminTheme.maroonPrimary
                                    .withOpacity(0.1),
                                child: Text(inst.name[0],
                                    style: const TextStyle(
                                        color: SuperAdminTheme.maroonPrimary,
                                        fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(inst.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    Text(inst.code,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: SuperAdminTheme.textMuted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              _colorDot(
                                  SuperAdminTheme.maroonPrimary),
                              _colorDot(const Color(0xFF1E3A8A)), // Ocean Blue
                              _colorDot(
                                  const Color(0xFF065F46)), // Forest Green
                              const Spacer(),
                              TextButton(
                                onPressed: () {
                                  // Routes to your existing ThemeManagementPage
                                  context
                                      .push('/admin/schools/${inst.id}/theme');
                                },
                                child: const Text('Manage Theme'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorDot(Color color) {
    return Container(
      width: 16,
      height: 16,
      margin: const EdgeInsets.only(right: 4),
      decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1)),
    );
  }
}
