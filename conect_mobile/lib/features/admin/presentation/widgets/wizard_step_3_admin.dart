import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../providers/add_institution_provider.dart';

class WizardStep3Admin extends ConsumerWidget {
  const WizardStep3Admin({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final state = ref.watch(addInstitutionProvider);
    final notifier = ref.read(addInstitutionProvider.notifier);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Admin Account',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 4),
          Text('This account will manage the institution.',
              style: TextStyle(fontSize: 13, color: t.textMuted)),
          const SizedBox(height: 24),

          // Avatar picker
          Center(
            child: GestureDetector(
              onTap: () async {
                final picker = ImagePicker();
                final file = await picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 512,
                  imageQuality: 80,
                );
                if (file == null) return;
                final bytes = await file.readAsBytes();
                final b64 = base64Encode(bytes);
                notifier.update((s) =>
                    s.copyWith(adminAvatarUrl: 'data:image/jpeg;base64,$b64'));
              },
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: t.surfaceAlt,
                    backgroundImage: (state.adminAvatarUrl != null &&
                            state.adminAvatarUrl!.isNotEmpty)
                        ? MemoryImage(
                            base64Decode(state.adminAvatarUrl!.split(',').last))
                        : null,
                    child: (state.adminAvatarUrl == null ||
                            state.adminAvatarUrl!.isEmpty)
                        ? Icon(Icons.person, size: 44, color: t.textMuted)
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: t.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt,
                          size: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text('Tap to upload admin photo',
                style: TextStyle(fontSize: 11, color: t.textMuted)),
          ),
          const SizedBox(height: 24),

          TextFormField(
            initialValue: state.adminName,
            onChanged: (v) => notifier.update((s) => s.copyWith(adminName: v)),
            decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.person_outline_rounded, size: 20)),
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: state.adminEmail,
            keyboardType: TextInputType.emailAddress,
            onChanged: (v) => notifier.update((s) => s.copyWith(adminEmail: v)),
            decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline_rounded, size: 20)),
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: state.adminUsername,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(adminUsername: v)),
            decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.alternate_email_rounded, size: 20)),
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: state.adminPassword,
            obscureText: true,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(adminPassword: v)),
            decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline_rounded, size: 20)),
          ),
        ],
      ),
    );
  }
}
