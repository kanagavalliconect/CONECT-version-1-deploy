import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/managers_provider.dart';

class AllPermissionsPage extends ConsumerWidget {
  const AllPermissionsPage({super.key});

  String _safeInitial(dynamic value) {
    final s = value?.toString() ?? '';
    if (s.isEmpty) return '?';
    return s[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissionsAsync = ref.watch(allPermissionsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Manager Permissions Overview',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: SuperAdminTheme.textPrimary),
          ),
          const SizedBox(height: 4),
          const Text(
            'See which managers have which modules enabled.',
            style: TextStyle(color: SuperAdminTheme.textMuted),
          ),
          const SizedBox(height: 24),
          permissionsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(
                    color: SuperAdminTheme.maroonPrimary),
              ),
            ),
            error: (e, _) => Center(child: Text('Error: $e')),
            data: (managers) {
              if (managers.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(48),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: SuperAdminTheme.border),
                  ),
                  child: const Center(
                    child: Text('No managers yet',
                        style: TextStyle(color: SuperAdminTheme.textMuted)),
                  ),
                );
              }

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: Column(
                  children: managers.map<Widget>((m) {
                    final name = m['name']?.toString() ?? 'Unknown';
                    final email = m['email']?.toString() ?? '';
                    final perms = (m['managerPermissions'] as List?) ?? [];
                    final enabledCount = perms
                        .where((p) => p is Map && p['enabled'] == true)
                        .length;
                    final schoolMap = m['school'];
                    final schoolName = schoolMap is Map
                        ? (schoolMap['name']?.toString() ?? 'Unassigned')
                        : 'Unassigned';

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        border: Border(
                            bottom: BorderSide(color: SuperAdminTheme.border)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                            child: Text(
                              _safeInitial(m['name']),
                              style: const TextStyle(
                                color: SuperAdminTheme.maroonPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                Text(email,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: SuperAdminTheme.textMuted)),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              schoolName,
                              style: TextStyle(
                                color: schoolName == 'Unassigned'
                                    ? SuperAdminTheme.danger
                                    : SuperAdminTheme.textPrimary,
                                fontStyle: schoolName == 'Unassigned'
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: SuperAdminTheme.maroonPrimary
                                    .withOpacity(0.08),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$enabledCount module${enabledCount == 1 ? '' : 's'}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: SuperAdminTheme.maroonPrimary,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit,
                                size: 18, color: SuperAdminTheme.textMuted),
                            onPressed: () => context
                                .push('/admin/managers/${m['id']}/permissions'),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
