import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../features/admin/presentation/providers/platform_settings_provider.dart';

class PlatformSettingsPage extends ConsumerStatefulWidget {
  const PlatformSettingsPage({super.key});

  @override
  ConsumerState<PlatformSettingsPage> createState() =>
      _PlatformSettingsPageState();
}

class _PlatformSettingsPageState extends ConsumerState<PlatformSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _maintenanceMode = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _initData(PlatformSettingsModel settings) {
    if (_nameController.text.isEmpty) {
      _nameController.text = settings.platformName;
      _emailController.text = settings.supportEmail;
      _phoneController.text = settings.supportPhone;
      _maintenanceMode = settings.maintenanceMode;
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await DioClient.instance.client.put('/settings/platform', data: {
        'platformName': _nameController.text.trim(),
        'supportEmail': _emailController.text.trim(),
        'supportPhone': _phoneController.text.trim(),
        'maintenanceMode': _maintenanceMode,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Platform settings updated successfully'),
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

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(platformSettingsProvider);

    // âœ… Removed Scaffold to use SuperAdminShell header
    return settingsAsync.when(
      loading: () => const Center(
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary)),
      error: (e, _) => Center(child: Text('Error loading settings: $e')),
      data: (settings) {
        _initData(settings);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Platform Settings',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: SuperAdminTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage global configuration for the entire SaaS platform.',
                style: TextStyle(color: SuperAdminTheme.textMuted),
              ),
              const SizedBox(height: 32),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 800),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('General Information',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Platform Name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Support Email',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Support Phone',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v!.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 32),
                      const Text('System Status',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        title: const Text('Maintenance Mode',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text(
                            'If enabled, all non-admin users will see a maintenance page.'),
                        value: _maintenanceMode,
                        activeColor: SuperAdminTheme.maroonPrimary,
                        onChanged: (v) => setState(() => _maintenanceMode = v),
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _isSaving ? null : _saveSettings,
                          style: FilledButton.styleFrom(
                            backgroundColor: SuperAdminTheme.maroonPrimary,
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2))
                              : const Text('Save Settings'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
