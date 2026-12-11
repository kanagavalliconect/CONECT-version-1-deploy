import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import '../widgets/wizard_step_1_basic.dart';
import '../widgets/wizard_step_2_contact.dart';
import '../widgets/wizard_step_3_admin.dart';
import '../widgets/wizard_step_placeholder.dart';
import '../widgets/wizard_step_4_academic.dart';
import '../widgets/wizard_step_5_subscription.dart';
import '../widgets/wizard_step_6_modules.dart';
import '../widgets/wizard_review_page.dart';

class AddInstitutionPage extends ConsumerStatefulWidget {
  const AddInstitutionPage({super.key});
  @override
  ConsumerState<AddInstitutionPage> createState() =>
      _AddInstitutionPageState();
}

class _AddInstitutionPageState extends ConsumerState<AddInstitutionPage> {
  int _step = 0;
  bool _submitting = false;
  bool _loadingCode = false;

    static const _totalSteps = 7;
  static const _stepTitles = [
    'Basic Info',
    'Contact',
    'Admin',
    'Academic',
    'Subscription',
    'Modules',
    'Review',
  ];
  static const _stepIcons = [
    Icons.business_rounded,
    Icons.location_on_outlined,
    Icons.person_outline,
    Icons.school_outlined,
    Icons.workspace_premium_outlined,
    Icons.tune_rounded,
    Icons.check_circle_outline,
  ];

  

  @override
  void initState() {
    super.initState();
    // Auto-generate code on first load
    Future.microtask(_generateCode);
  }

  Future<void> _generateCode() async {
    final current = ref.read(addInstitutionProvider);
    if (current.code.isNotEmpty) return;

    setState(() => _loadingCode = true);
    try {
      final res = await DioClient.instance.client.get('/schools/generate-code');
      final code = res.data['code'] as String? ?? '';
      if (mounted) {
        ref.read(addInstitutionProvider.notifier).update(
              (s) => s.copyWith(code: code),
            );
      }
    } catch (_) {
      // Silent fallback — user can type manually
    } finally {
      if (mounted) setState(() => _loadingCode = false);
    }
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  void _prev() {
    HapticFeedback.selectionClick();
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _submit() async {
    if (_step < 6) {
      _showInfo('Complete all steps first');
      return;
    }

    setState(() => _submitting = true);
    final state = ref.read(addInstitutionProvider);

    try {
      final res = await DioClient.instance.client.post(
        '/schools',
        data: {
          'name': state.name.trim(),
          'code': state.code.trim(),
          'type': state.type,
          'board': state.board.isEmpty ? null : state.board,
          'establishedYear': state.establishedYear != null
              ? int.tryParse(state.establishedYear!)
              : null,
          'logoUrl': state.logoBase64,
          'description':
              state.description.isEmpty ? null : state.description,
          'website': state.website.isEmpty ? null : state.website,
          'email': state.email.isEmpty ? null : state.email,
          'phone': state.phone.isEmpty ? null : state.phone,
          'altPhone': state.altPhone.isEmpty ? null : state.altPhone,
          'addressLine1': state.addressLine1.isEmpty
              ? null
              : state.addressLine1,
          'addressLine2': state.addressLine2.isEmpty
              ? null
              : state.addressLine2,
          'city': state.city.isEmpty ? null : state.city,
          'district': state.district.isEmpty ? null : state.district,
          'state': state.state.isEmpty ? null : state.state,
          'country': state.country,
          'pincode': state.pincode.isEmpty ? null : state.pincode,
          'admin': {
            'name': state.adminName.trim(),
            'email': state.adminEmail.trim(),
            'password': state.adminPassword,
            'username': state.adminUsername.trim(),
          },
          'academicYear': state.academicYear,
          'classesOffered': state.classesOffered,
          'sections': state.sections,
          'medium': state.medium,
          'studentCapacity': state.studentCapacity != null
              ? int.tryParse(state.studentCapacity!)
              : null,
          'staffCapacity': state.staffCapacity != null
              ? int.tryParse(state.staffCapacity!)
              : null,
          'workingDays': state.workingDays,
          'sessionStartDate':
              state.sessionStartDate?.toIso8601String(),
          'sessionEndDate': state.sessionEndDate?.toIso8601String(),
          'subscriptionPlan': state.subscriptionPlan,
          'subscriptionStart':
              state.subscriptionStart?.toIso8601String(),
          'subscriptionEnd': state.subscriptionEnd?.toIso8601String(),
          'status': state.status,
          'modules': state.modules.entries
              .map((e) => {
                    'moduleKey': e.key,
                    'enabled': e.value.toString(),
                  })
              .toList(),
        },
      );

      final school = res.data as Map<String, dynamic>;

      if (mounted) {
        HapticFeedback.mediumImpact();
        ref.read(addInstitutionProvider.notifier).reset();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    color: AppColors.success,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Institution Registered!',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${school['name'] ?? 'School'} has been added successfully.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Code: ${school['code'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      context.pop();
                    },
                    child: const Text('Back to Institutions'),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String msg = e.toString();
        if (msg.contains('already exists')) {
          msg = 'Institution code or email already exists';
        } else {
          msg = msg
              .replaceFirst('Exception: ', '')
              .replaceFirst('DioException: ', '');
        }
        _showError(msg);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showInfo(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 900;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Register New Institution',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildStepper(isWide),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 40 : 20,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _buildStepContent(),
                    ),
                  ),
                ),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepper(bool isWide) {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 40 : 16,
        vertical: 16,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Row(
                children: List.generate(_totalSteps, (i) {
                  final isActive = i == _step;
                  final isDone = i < _step;
                  return Expanded(
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isDone
                                ? AppColors.success
                                : isActive
                                    ? AppColors.primary
                                    : AppColors.surfaceAlt,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDone
                                  ? AppColors.success
                                  : isActive
                                      ? AppColors.primary
                                      : AppColors.border,
                              width: 1.5,
                            ),
                          ),
                          child: Center(
                            child: isDone
                                ? const Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 16,
                                  )
                                : Icon(
                                    _stepIcons[i],
                                    size: 15,
                                    color: isActive
                                        ? Colors.white
                                        : AppColors.textMuted,
                                  ),
                          ),
                        ),
                        if (i < _totalSteps - 1)
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              height: 2,
                              color: isDone
                                  ? AppColors.success
                                  : AppColors.border,
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              Text(
                'Step ${_step + 1} of $_totalSteps · ${_stepTitles[_step]}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

    Widget _buildStepContent() {
    switch (_step) {
      case 0:
        return const WizardStep1Basic();
      case 1:
        return const WizardStep2Contact();
      case 2:
        return const WizardStep3Admin();
      case 3:
        return const WizardStep4Academic();
      case 4:
        return const WizardStep5Subscription();
      case 5:
        return const WizardStep6Modules();
      case 6:
        return WizardReviewPage(
          onEditStep1: () => setState(() => _step = 0),
          onEditStep2: () => setState(() => _step = 1),
          onEditStep3: () => setState(() => _step = 2),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  

  Widget _buildFooter() {
    final isLast = _step == _totalSteps - 1;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: _submitting ? null : _prev,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Previous'),
                ),
              ),
            if (_step > 0) const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: _submitting ? null : _next,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(isLast ? 'Register Institution' : 'Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}