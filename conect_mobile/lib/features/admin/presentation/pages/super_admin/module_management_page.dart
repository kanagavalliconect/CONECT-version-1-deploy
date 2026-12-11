import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';
import '../../providers/super_admin_provider.dart'; // <── Real provider

class SuperAdminModuleManagementPage extends ConsumerStatefulWidget {
  const SuperAdminModuleManagementPage({super.key});

  @override
  ConsumerState<SuperAdminModuleManagementPage> createState() =>
      _SuperAdminModuleManagementPageState();
}

class _SuperAdminModuleManagementPageState
    extends ConsumerState<SuperAdminModuleManagementPage> {
  String? _selectedInstitutionId;
  String? _selectedInstitutionName;

  Map<String, bool> _workingModules = {};
  bool _isSaving = false;

  // This should eventually come from a global module catalogue endpoint
  // Hardcoded as fallback for now to match your backend enum
  final List<Map<String, dynamic>> _allModules = [
    {
      'key': 'STUDENT_MGMT',
      'name': 'Student Management',
      'price': 0,
      'category': 'Core'
    },
    {
      'key': 'TEACHER_MGMT',
      'name': 'Teacher Management',
      'price': 0,
      'category': 'Core'
    },
    {
      'key': 'ATTENDANCE',
      'name': 'Attendance',
      'price': 500,
      'category': 'Core'
    },
    {
      'key': 'EXAMS',
      'name': 'Examinations',
      'price': 1000,
      'category': 'Academic'
    },
    {
      'key': 'FEES',
      'name': 'Fees Management',
      'price': 1500,
      'category': 'Finance'
    },
    {
      'key': 'LMS',
      'name': 'Learning Management',
      'price': 2000,
      'category': 'Academic'
    },
    {
      'key': 'TRANSPORT',
      'name': 'Transport',
      'price': 800,
      'category': 'Operations'
    },
    {'key': 'HOSTEL', 'name': 'Hostel', 'price': 800, 'category': 'Operations'},
    {'key': 'LIBRARY', 'name': 'Library', 'price': 600, 'category': 'Academic'},
    {
      'key': 'CAMPUS_FEED',
      'name': 'Campus Feed',
      'price': 0,
      'category': 'Social'
    },
  ];

  Future<void> _saveModules() async {
    if (_selectedInstitutionId == null) return;

    setState(() => _isSaving = true);
    try {
      final payload = _workingModules.entries
          .map((e) => {'moduleKey': e.key, 'enabled': e.value.toString()})
          .toList();

      await DioClient.instance.client.put(
        '/schools/$_selectedInstitutionId/modules',
        data: {'modules': payload},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Modules updated successfully'),
            backgroundColor: SuperAdminTheme.success,
          ),
        );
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
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _selectInstitution(InstitutionModel institution) {
    setState(() {
      _selectedInstitutionId = institution.id;
      _selectedInstitutionName = institution.name;

      // Initialize toggles based on what the school currently has enabled
      _workingModules = {};
      for (var mod in _allModules) {
        // If the institution has this module enabled, show true
        // Note: You might need to adjust this based on how your backend returns modules
        _workingModules[mod['key']] = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final institutionsAsync =
        ref.watch(superAdminInstitutionsProvider); // <── Real Provider
    final isMobile = MediaQuery.of(context).size.width < 900;

    return Scaffold(
      backgroundColor: SuperAdminTheme.background,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Module & Purchase Control',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: SuperAdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left Pane
                  if (!isMobile)
                    Container(
                      width: 300,
                      margin: const EdgeInsets.only(right: 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: SuperAdminTheme.border),
                      ),
                      child: institutionsAsync.when(
                        loading: () => const Center(
                            child: CircularProgressIndicator(
                                color: SuperAdminTheme.maroonPrimary)),
                        error: (e, _) => Center(child: Text('Error: $e')),
                        data: (institutions) => ListView.separated(
                          itemCount: institutions.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final inst = institutions[index];
                            final isSelected =
                                inst.id == _selectedInstitutionId;

                            return ListTile(
                              selected: isSelected,
                              selectedTileColor: SuperAdminTheme.maroonPrimary
                                  .withOpacity(0.05),
                              leading: CircleAvatar(
                                backgroundColor: SuperAdminTheme.maroonPrimary
                                    .withOpacity(0.1),
                                child: Text(
                                  inst.name.isNotEmpty ? inst.name[0] : '?',
                                  style: const TextStyle(
                                      color: SuperAdminTheme.maroonPrimary,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              title: Text(
                                inst.name,
                                style: TextStyle(
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? SuperAdminTheme.maroonPrimary
                                      : SuperAdminTheme.textPrimary,
                                ),
                              ),
                              subtitle: Text(inst.code),
                              onTap: () => _selectInstitution(inst),
                            );
                          },
                        ),
                      ),
                    ),

                  // Right Pane
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: SuperAdminTheme.border),
                      ),
                      child: _selectedInstitutionId == null
                          ? const Center(
                              child: Text(
                                'Select an institution to manage modules',
                                style:
                                    TextStyle(color: SuperAdminTheme.textMuted),
                              ),
                            )
                          : _buildModuleConfigPane(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModuleConfigPane() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: SuperAdminTheme.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedInstitutionName ?? 'Institution',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const Text('Configure available modules',
                        style: TextStyle(
                            color: SuperAdminTheme.textMuted, fontSize: 13)),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveModules,
                style: FilledButton.styleFrom(
                  backgroundColor: SuperAdminTheme.maroonPrimary,
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.save),
                label: const Text('Save Changes'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: _allModules.length,
            separatorBuilder: (_, __) => const Divider(height: 24),
            itemBuilder: (context, index) {
              final mod = _allModules[index];
              final key = mod['key'] as String;
              final isEnabled = _workingModules[key] ?? false;
              final isFree = mod['price'] == 0;

              return Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isEnabled
                          ? SuperAdminTheme.maroonPrimary.withOpacity(0.1)
                          : SuperAdminTheme.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.extension,
                      color: isEnabled
                          ? SuperAdminTheme.maroonPrimary
                          : SuperAdminTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mod['name'],
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        Text(
                          mod['category'],
                          style: const TextStyle(
                              color: SuperAdminTheme.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isFree
                          ? SuperAdminTheme.success.withOpacity(0.1)
                          : SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isFree ? 'Free' : '₹${mod['price']}/mo',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isFree
                            ? SuperAdminTheme.success
                            : SuperAdminTheme.maroonPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Switch(
                    value: isEnabled,
                    activeColor: SuperAdminTheme.maroonPrimary,
                    onChanged: (val) {
                      setState(() {
                        _workingModules[key] = val;
                      });
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
