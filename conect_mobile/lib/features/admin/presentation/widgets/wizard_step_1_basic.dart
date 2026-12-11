import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep1Basic extends ConsumerStatefulWidget {
  const WizardStep1Basic({super.key});
  @override
  ConsumerState<WizardStep1Basic> createState() => _WizardStep1BasicState();
}

class _WizardStep1BasicState extends ConsumerState<WizardStep1Basic> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _websiteCtrl;

  static const _types = [
    'Primary School',
    'Middle School',
    'High School',
    'Higher Secondary',
    'International School',
  ];
  static const _boards = [
    'CBSE',
    'ICSE',
    'State Board',
    'Matriculation',
    'Other',
  ];

  @override
  void initState() {
    super.initState();

    final s = ref.read(addInstitutionProvider);

    _nameCtrl = TextEditingController(text: s.name);
    _codeCtrl = TextEditingController(text: s.code);
    _yearCtrl = TextEditingController(text: s.establishedYear ?? '');
    _descCtrl = TextEditingController(text: s.description);
    _websiteCtrl = TextEditingController(text: s.website);

    // Automatically generate institution code when the screen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _codeCtrl.text.trim().isEmpty) {
        _generateInstitutionCode();
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _yearCtrl.dispose();
    _descCtrl.dispose();
    _websiteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBanner() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
          source: ImageSource.gallery, maxWidth: 1280, imageQuality: 80);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final base64Str = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      ref
          .read(addInstitutionProvider.notifier)
          .update((s) => s.copyWith(bannerBase64: base64Str));
    } catch (e) {
      _showError('Failed to pick image: $e');
    }
  }

  Future<void> _generateInstitutionCode({bool force = false}) async {
    try {
      final response = await DioClient.instance.client.get(
        '/schools/generate-code',
      );

      final data = response.data;

      // Supports either a direct string or a JSON response.
      final String? code = data is String
          ? data
          : data is Map
              ? (data['code'] ?? data['institutionCode'])?.toString()
              : null;

      if (code == null || code.isEmpty) {
        throw Exception('Invalid institution code response');
      }

      if (!mounted) return;
      if (!force && _codeCtrl.text.trim().isNotEmpty) return;

      _codeCtrl.text = code;

      ref.read(addInstitutionProvider.notifier).update(
            (s) => s.copyWith(code: code),
          );
    } catch (e) {
      if (mounted) {
        _showError('Unable to generate institution code. Please try again.');
      }
      debugPrint('Institution code generation error: $e');
    }
  }

  Future<void> _pickLogo() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        imageQuality: 80,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (bytes.length > 500 * 1024) {
        _showError('Logo must be under 500 KB');
        return;
      }

      final base64Str = 'data:image/png;base64,${base64Encode(bytes)}';
      ref.read(addInstitutionProvider.notifier).update(
            (s) => s.copyWith(logoBase64: base64Str),
          );
    } catch (e) {
      _showError('Failed to pick image: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(addInstitutionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WizardSectionTitle(
          title: 'Basic Institution Information',
          subtitle: 'Enter the core details about the school',
        ),
        WizardField(
          controller: _nameCtrl,
          label: 'School Name *',
          hint: 'e.g. Springfield High School',
          icon: Icons.business_rounded,
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(name: v)),
        ),
        WizardField(
          controller: _codeCtrl,
          label: 'Institution Code *',
          hint: 'Generated automatically. You can edit it.',
          icon: Icons.qr_code_2_rounded,
          onChanged: (value) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(code: value.trim().toUpperCase())),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
            LengthLimitingTextInputFormatter(32),
          ],
          suffix: IconButton(
            tooltip: 'Generate another code',
            onPressed: () => _generateInstitutionCode(force: true),
            icon: Icon(Icons.refresh_rounded,
                color: AppColors.primary, size: 20),
          ),
        ),
        WizardDropdown(
          label: 'School Type *',
          value: s.type,
          items: _types,
          icon: Icons.category_outlined,
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(type: v!)),
        ),
        WizardDropdown(
          label: 'Education Board',
          value: s.board.isEmpty ? null : s.board,
          items: _boards,
          icon: Icons.account_balance_rounded,
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(board: v ?? '')),
        ),
        WizardField(
          controller: _yearCtrl,
          label: 'Established Year',
          hint: 'e.g. 1995',
          icon: Icons.calendar_month_outlined,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(establishedYear: v)),
        ),
        const SizedBox(height: 4),
        const WizardFieldLabel('School Logo'),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _pickLogo,
          child: Container(
            height: 120,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    s.logoBase64 != null ? AppColors.success : AppColors.border,
                width: 1.5,
              ),
            ),
            child: s.logoBase64 != null
                ? Row(
                    children: [
                      const SizedBox(width: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          base64Decode(s.logoBase64!.split(',').last),
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Logo uploaded',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.success,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Tap to change',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => ref
                            .read(addInstitutionProvider.notifier)
                            .update((s) => s.copyWith(logoBase64: '')),
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        color: AppColors.primary,
                        size: 32,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Click to upload logo',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'PNG or JPG, max 500 KB',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 4),
        const WizardFieldLabel('Dashboard Banner (Optional)'),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _pickBanner,
          child: Container(
            height: 100, // Shorter than logo box
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: s.bannerBase64 != null
                    ? AppColors.success
                    : AppColors.border,
                width: 1.5,
              ),
            ),
            child: s.bannerBase64 != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      base64Decode(s.bannerBase64!.split(',').last),
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.panorama_outlined,
                          color: AppColors.primary, size: 32),
                      SizedBox(height: 8),
                      Text('Click to upload banner (16:6)',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        WizardField(
          controller: _descCtrl,
          label: 'School Description',
          hint: 'Brief description of the institution',
          icon: Icons.description_outlined,
          maxLines: 3,
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(description: v)),
        ),
        WizardField(
          controller: _websiteCtrl,
          label: 'Website',
          hint: 'https://example.edu',
          icon: Icons.language_rounded,
          keyboardType: TextInputType.url,
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(website: v)),
        ),
      ],
    );
  }
}
