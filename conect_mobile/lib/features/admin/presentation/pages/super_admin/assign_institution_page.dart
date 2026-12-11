import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';
import '../../providers/managers_provider.dart';

class AssignInstitutionPage extends ConsumerStatefulWidget {
  final String managerId;
  const AssignInstitutionPage({super.key, required this.managerId});

  @override
  ConsumerState<AssignInstitutionPage> createState() =>
      _AssignInstitutionPageState();
}

class _AssignInstitutionPageState extends ConsumerState<AssignInstitutionPage> {
  String? _schoolId;
  bool _loading = false;

  Future<void> _assign() async {
    if (_schoolId == null) return;
    setState(() => _loading = true);
    try {
      await DioClient.instance.client
          .post('/users/managers/${widget.managerId}/assign', data: {
        'schoolId': _schoolId,
        'reason': 'Reassigned by Super Admin',
      });
      ref.invalidate(managerDetailProvider(widget.managerId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Assigned successfully'),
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
    final schoolsAsync = ref.watch(availableSchoolsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SuperAdminTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Assign Manager to Institution',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('Select a school to assign this manager to.',
                  style: TextStyle(color: SuperAdminTheme.textMuted)),
              const SizedBox(height: 24),
              schoolsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error: $e'),
                data: (schools) => DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                      labelText: 'School', border: OutlineInputBorder()),
                  items: schools
                      .map((s) => DropdownMenuItem(
                            value: s['id'] as String,
                            child: Text('${s['name']} (${s['code']})'),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _schoolId = v),
                ),
              ),
              const SizedBox(height: 32),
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
                      onPressed: _loading ? null : _assign,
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
                          : const Text('Assign'),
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
