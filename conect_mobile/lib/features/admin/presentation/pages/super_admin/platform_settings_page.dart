import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';

class PlatformSettingsPage extends ConsumerStatefulWidget {
  const PlatformSettingsPage({super.key});

  @override
  ConsumerState<PlatformSettingsPage> createState() =>
      _PlatformSettingsPageState();
}

class _PlatformSettingsPageState extends ConsumerState<PlatformSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(text: 'Conect');
  final _emailController = TextEditingController(text: 'support@conect.com');
  final _phoneController = TextEditingController(text: '+91 0000000000');

  bool _maintenanceMode = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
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
            content: Text('Failed to save (Backend route may be missing): $e'),
            backgroundColor: SuperAdminTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _settingsField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required TextInputType keyboardType,
  }) {
    const borderColor = Color(0xFFE5E7EB);
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: SuperAdminTheme.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: SuperAdminTheme.textMuted,
          fontSize: 13,
        ),
        prefixIcon: Icon(icon, color: SuperAdminTheme.maroonPrimary, size: 20),
        filled: true,
        fillColor: const Color(0xFFFAFAFB),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: SuperAdminTheme.maroonPrimary,
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SuperAdminTheme.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: SuperAdminTheme.danger,
            width: 1.3,
          ),
        ),
      ),
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Required' : null,
    );
  }

  Widget _sectionHeading({required IconData icon, required String title}) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: SuperAdminTheme.maroonPrimary.withValues(alpha: .07),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: SuperAdminTheme.maroonPrimary, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: SuperAdminTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -.2,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        final horizontalPadding = compact ? 16.0 : 28.0;

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            compact ? 20 : 28,
            horizontalPadding,
            36,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Manage global configuration for the entire SaaS platform.',
                    style: TextStyle(
                      color: SuperAdminTheme.textMuted,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  SizedBox(height: compact ? 22 : 28),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(compact ? 18 : 28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: SuperAdminTheme.maroonPrimary
                              .withValues(alpha: .045),
                          blurRadius: 22,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeading(
                            icon: Icons.business_outlined,
                            title: 'General Information',
                          ),
                          const SizedBox(height: 22),
                          LayoutBuilder(
                            builder: (context, fieldConstraints) {
                              final wide = fieldConstraints.maxWidth >= 680;
                              final nameField = _settingsField(
                                controller: _nameController,
                                label: 'Platform Name',
                                icon: Icons.apartment_outlined,
                                keyboardType: TextInputType.name,
                              );
                              final emailField = _settingsField(
                                controller: _emailController,
                                label: 'Support Email',
                                icon: Icons.mail_outline_rounded,
                                keyboardType: TextInputType.emailAddress,
                              );
                              final phoneField = _settingsField(
                                controller: _phoneController,
                                label: 'Support Phone',
                                icon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                              );

                              if (!wide) {
                                return Column(
                                  children: [
                                    nameField,
                                    const SizedBox(height: 16),
                                    emailField,
                                    const SizedBox(height: 16),
                                    phoneField,
                                  ],
                                );
                              }

                              return Column(
                                children: [
                                  nameField,
                                  const SizedBox(height: 16),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: emailField),
                                      const SizedBox(width: 16),
                                      Expanded(child: phoneField),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 28),
                          Divider(
                            height: 1,
                            color:
                                SuperAdminTheme.border.withValues(alpha: .75),
                          ),
                          const SizedBox(height: 24),
                          _sectionHeading(
                            icon: Icons.settings_outlined,
                            title: 'System Status',
                          ),
                          const SizedBox(height: 16),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFAFAFB),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: compact ? 12 : 16,
                                vertical: 5,
                              ),
                              title: const Text(
                                'Maintenance Mode',
                                style: TextStyle(
                                  color: SuperAdminTheme.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text(
                                  'If enabled, all non-admin users will see a maintenance page.',
                                  style: TextStyle(
                                    color: SuperAdminTheme.textMuted,
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              value: _maintenanceMode,
                              activeThumbColor: SuperAdminTheme.maroonPrimary,
                              onChanged: (value) =>
                                  setState(() => _maintenanceMode = value),
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: FilledButton.icon(
                              onPressed: _isSaving ? null : _saveSettings,
                              style: FilledButton.styleFrom(
                                backgroundColor: SuperAdminTheme.maroonPrimary,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: SuperAdminTheme
                                    .maroonPrimary
                                    .withValues(alpha: .55),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: _isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined, size: 19),
                              label: Text(
                                _isSaving ? 'Saving...' : 'Save Settings',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
