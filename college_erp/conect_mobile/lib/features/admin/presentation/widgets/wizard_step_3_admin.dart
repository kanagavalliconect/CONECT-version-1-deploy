import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep3Admin extends ConsumerStatefulWidget {
  const WizardStep3Admin({super.key});
  @override
  ConsumerState<WizardStep3Admin> createState() =>
      _WizardStep3AdminState();
}

class _WizardStep3AdminState extends ConsumerState<WizardStep3Admin> {
  late final _name = TextEditingController();
  late final _email = TextEditingController();
  late final _username = TextEditingController();
  late final _password = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final s = ref.read(addInstitutionProvider);
    _name.text = s.adminName;
    _email.text = s.adminEmail;
    _username.text = s.adminUsername;
    _password.text = s.adminPassword;
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _username, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _update(AddInstitutionState Function(AddInstitutionState) fn) {
    ref.read(addInstitutionProvider.notifier).update(fn);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WizardSectionTitle(
          title: 'School Administrator',
          subtitle:
              'Create the initial admin account for this institution',
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary.withOpacity(0.2),
            ),
          ),
          child: Row(
            children: const [
              Icon(
                Icons.info_outline,
                color: AppColors.primary,
                size: 20,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'The admin can log in immediately after registration using the credentials you set here.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        WizardField(
          controller: _name,
          label: 'Full Name *',
          hint: 'e.g. Priya Sharma',
          icon: Icons.person_outline,
          onChanged: (v) => _update((s) => s.copyWith(adminName: v)),
        ),
        WizardField(
          controller: _email,
          label: 'Official Email *',
          hint: 'admin@school.edu',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          onChanged: (v) => _update((s) => s.copyWith(adminEmail: v)),
        ),
        WizardField(
          controller: _username,
          label: 'Username *',
          hint: 'priya.sharma',
          icon: Icons.person_rounded,
          onChanged: (v) =>
              _update((s) => s.copyWith(adminUsername: v)),
        ),
        WizardField(
          controller: _password,
          label: 'Temporary Password *',
          hint: 'Min 6 characters',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscure,
          suffix: IconButton(
            icon: Icon(
              _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 18,
              color: AppColors.textMuted,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
          onChanged: (v) =>
              _update((s) => s.copyWith(adminPassword: v)),
        ),
      ],
    );
  }
}