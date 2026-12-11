import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';

class ManagePermissionsPage extends ConsumerStatefulWidget {
  final String managerId;
  const ManagePermissionsPage({super.key, required this.managerId});

  @override
  ConsumerState<ManagePermissionsPage> createState() =>
      _ManagePermissionsPageState();
}

class _ManagePermissionsPageState extends ConsumerState<ManagePermissionsPage> {
  final Map<String, bool> _permissions = {};
  bool _loading = false;
  bool _fetching = true;
  String? _managerName;
  String? _error;

  static const _allModules = [
    'STUDENT_MANAGEMENT',
    'TEACHER_MANAGEMENT',
    'ATTENDANCE',
    'EXAMINATION',
    'FEES',
    'TEACHER_PERFORMANCE',
    'CAMPUS_FEED',
    'SETTINGS',
    'REPORTS',
  ];

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    try {
      final res = await DioClient.instance.client
          .get('/users/managers/${widget.managerId}');
      final data = res.data;
      if (data is Map) {
        _managerName = data['name']?.toString();
        final perms = data['managerPermissions'];
        if (perms is List) {
          for (final p in perms) {
            if (p is Map && p['moduleKey'] != null) {
              _permissions[p['moduleKey'].toString()] = p['enabled'] == true;
            }
          }
        }
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _save() async {
    setState(() => _loading = true);
    try {
      final payload = _allModules
          .map((m) => {
                'moduleKey': m,
                'enabled': _permissions[m] ?? false,
              })
          .toList();

      await DioClient.instance.client.put(
        '/users/managers/${widget.managerId}/permissions',
        data: {'permissions': payload},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Permissions saved'),
              backgroundColor: SuperAdminTheme.success),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'),
              backgroundColor: SuperAdminTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_fetching) {
      return const Center(
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary));
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline,
                  color: SuperAdminTheme.danger, size: 48),
              const SizedBox(height: 12),
              Text('Error: $_error', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _fetching = true;
                    _error = null;
                  });
                  _loadExisting();
                },
                style: FilledButton.styleFrom(
                    backgroundColor: SuperAdminTheme.maroonPrimary),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 700),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SuperAdminTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Manage Permissions',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Manager: ${_managerName ?? widget.managerId}',
                  style: const TextStyle(color: SuperAdminTheme.textMuted)),
              const SizedBox(height: 24),
              ..._allModules.map((mod) {
                final enabled = _permissions[mod] ?? false;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: enabled
                          ? SuperAdminTheme.maroonPrimary.withOpacity(0.3)
                          : SuperAdminTheme.border,
                    ),
                  ),
                  child: SwitchListTile(
                    title: Text(mod.replaceAll('_', ' '),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(enabled ? 'Enabled' : 'Disabled',
                        style: TextStyle(
                            fontSize: 12,
                            color: enabled
                                ? SuperAdminTheme.success
                                : SuperAdminTheme.textMuted)),
                    value: enabled,
                    activeColor: SuperAdminTheme.maroonPrimary,
                    onChanged: (v) => setState(() => _permissions[mod] = v),
                  ),
                );
              }),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => context.pop(),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16)),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _loading ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: SuperAdminTheme.maroonPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Text('Save Permissions'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
