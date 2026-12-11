import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import '../providers/schools_provider.dart';
import '../widgets/wizard_step_1_basic.dart';
import '../widgets/wizard_step_2_contact.dart';
import '../widgets/wizard_step_3_admin.dart';
import '../widgets/wizard_step_4_academic.dart';
import '../widgets/wizard_step_5_subscription.dart';
import '../widgets/wizard_step_6_modules.dart';
import '../widgets/wizard_review_page.dart';
import 'package:dio/dio.dart'; // <--- ADD THIS

class AddInstitutionPage extends ConsumerStatefulWidget {
  const AddInstitutionPage({super.key});
  @override
  ConsumerState<AddInstitutionPage> createState() => _AddInstitutionPageState();
}

class _AddInstitutionPageState extends ConsumerState<AddInstitutionPage> {
  int _step = 0;
  bool _submitting = false;

  static const _totalSteps = 7;
  static Color get _brand => AppColors.primary;
  static const Color _pageBackground = Color(0xFFF7F8FA);
  static const Color _borderColor = Color(0xFFE2E8F0);
  static const Color _mutedText = Color(0xFF64748B);
  static const Color _successColor = Color(0xFF0F9D78);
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

  Future<void> _saveDraft() async {
    final state = ref.read(addInstitutionProvider);
    if (state.name.trim().length < 2 || state.code.trim().isEmpty) {
      _showInfo('Enter an institution name and code before saving a draft');
      setState(() => _step = 0);
      return;
    }
    setState(() => _submitting = true);
    try {
      await DioClient.instance.client.post('/schools/draft', data: {
        'name': state.name.trim(),
        'code': state.code.trim().toUpperCase(),
        'type': state.type,
        'board': state.board.isEmpty ? null : state.board,
        'establishedYear': int.tryParse(state.establishedYear ?? ''),
        'logoUrl': state.logoBase64,
        'bannerUrl': state.bannerBase64,
        'description': state.description.isEmpty ? null : state.description,
        'website': state.website.isEmpty ? null : state.website,
        'email': state.email.isEmpty ? null : state.email,
        'phone': state.phone.isEmpty ? null : state.phone,
        'altPhone': state.altPhone.isEmpty ? null : state.altPhone,
        'addressLine1': state.addressLine1.isEmpty ? null : state.addressLine1,
        'addressLine2': state.addressLine2.isEmpty ? null : state.addressLine2,
        'city': state.city.isEmpty ? null : state.city,
        'district': state.district.isEmpty ? null : state.district,
        'state': state.state.isEmpty ? null : state.state,
        'country': state.country,
        'pincode': state.pincode.isEmpty ? null : state.pincode,
        'academicYear': state.academicYear,
        'classesOffered': state.classesOffered,
        'sections': state.sections,
        'medium': state.medium,
        'studentCapacity': int.tryParse(state.studentCapacity ?? ''),
        'staffCapacity': int.tryParse(state.staffCapacity ?? ''),
        'workingDays': state.workingDays,
        'sessionStartDate': state.sessionStartDate?.toIso8601String(),
        'sessionEndDate': state.sessionEndDate?.toIso8601String(),
        'subscriptionPlan': state.subscriptionPlan,
        'subscriptionStart': state.subscriptionStart?.toIso8601String(),
        'subscriptionEnd': state.subscriptionEnd?.toIso8601String(),
      });
      if (!mounted) return;
      ref.read(addInstitutionProvider.notifier).reset();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Institution draft saved'),
        behavior: SnackBarBehavior.floating,
      ));
      ref.invalidate(schoolsListProvider);
      context.pop();
    } catch (error) {
      if (mounted) _showError('Could not save draft: $error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
          'bannerUrl': state.bannerBase64,
          'description': state.description.isEmpty ? null : state.description,
          'website': state.website.isEmpty ? null : state.website,
          'email': state.email.isEmpty ? null : state.email,
          'phone': state.phone.isEmpty ? null : state.phone,
          'altPhone': state.altPhone.isEmpty ? null : state.altPhone,
          'addressLine1':
              state.addressLine1.isEmpty ? null : state.addressLine1,
          'addressLine2':
              state.addressLine2.isEmpty ? null : state.addressLine2,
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
            'phone': state.adminPhone,
            'avatarUrl': state.adminAvatarUrl,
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
          'sessionStartDate': state.sessionStartDate?.toIso8601String(),
          'sessionEndDate': state.sessionEndDate?.toIso8601String(),
          'subscriptionPlan': state.subscriptionPlan,
          'subscriptionStart': state.subscriptionStart?.toIso8601String(),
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
                    color: AppColors.success.withValues(alpha: 0.12),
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
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Code: ${school['code'] ?? ''}',
                    style: TextStyle(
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
        String msg = 'Failed to register institution';

        // Check if it's a DioException (server responded with error like 409)
        if (e is DioException && e.response?.data != null) {
          final data = e.response!.data;

          // Try to read the exact message from the backend
          if (data is Map<String, dynamic>) {
            msg = data['message'] ?? data['error'] ?? msg;
          } else if (data is String) {
            msg = data;
          }
        }
        // Fallback if it's a generic error
        else {
          msg = e
              .toString()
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

    return Container(
      color: _pageBackground,
      child: Column(
        children: [
          _buildStepper(isWide),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 40 : 16,
                vertical: isWide ? 28 : 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 760,
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.03, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey<int>(_step),
                      child: _buildStepContent(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildStepper(bool isWide) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 40 : 16,
        vertical: 18,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  const double circleSize = 32;
                  const int stepCount = 7;

                  final double connectorWidth =
                      (constraints.maxWidth - (circleSize * stepCount)) /
                          (stepCount - 1);

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      stepCount * 2 - 1,
                      (index) {
                        if (index.isEven) {
                          final stepIndex = index ~/ 2;
                          final isActive = stepIndex == _step;
                          final isDone = stepIndex < _step;

                          return InkWell(
                            onTap: stepIndex <= _step
                                ? () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _step = stepIndex;
                                    });
                                  }
                                : null,
                            borderRadius: BorderRadius.circular(30),
                            child: AnimatedContainer(
                              duration: const Duration(
                                milliseconds: 250,
                              ),
                              width: circleSize,
                              height: circleSize,
                              decoration: BoxDecoration(
                                color: isDone
                                    ? _successColor
                                    : isActive
                                        ? _brand
                                        : const Color(
                                            0xFFF1F3F6,
                                          ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDone
                                      ? _successColor
                                      : isActive
                                          ? _brand
                                          : _borderColor,
                                ),
                              ),
                              child: Center(
                                child: isDone
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      )
                                    : Icon(
                                        _stepIcons[stepIndex],
                                        size: 15,
                                        color: isActive
                                            ? Colors.white
                                            : _mutedText,
                                      ),
                              ),
                            ),
                          );
                        }

                        final completedStep = index ~/ 2;

                        return SizedBox(
                          width: connectorWidth.clamp(4.0, 100.0),
                          child: AnimatedContainer(
                            duration: const Duration(
                              milliseconds: 250,
                            ),
                            height: 2,
                            color: completedStep < _step
                                ? _successColor
                                : _borderColor,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _brand,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Step ${_step + 1} of $_totalSteps',
                    style: TextStyle(
                      color: _brand,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 1,
                    height: 12,
                    color: _borderColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _stepTitles[_step],
                    style: const TextStyle(
                      color: _mutedText,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(
            color: _borderColor,
            width: 0.8,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 760,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_step < _totalSteps - 1)
                    Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                            onPressed: _submitting ? null : _saveDraft,
                            icon: const Icon(Icons.save_outlined, size: 18),
                            label: const Text('Save Draft'),
                            style:
                                TextButton.styleFrom(foregroundColor: _brand))),
                  Row(
                    children: [
                      if (_step > 0) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _submitting ? null : _prev,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                            ),
                            label: const Text('Previous'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _brand,
                              side: const BorderSide(
                                color: _borderColor,
                              ),
                              minimumSize: const Size(0, 52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: _step == 0 ? 1 : 2,
                        child: FilledButton(
                          onPressed: _submitting ? null : _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: _brand,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor:
                                _brand.withValues(alpha: 0.5),
                            minimumSize: const Size(0, 52),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      isLast
                                          ? 'Register Institution'
                                          : 'Continue',
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      isLast
                                          ? Icons.check_circle_outline
                                          : Icons.arrow_forward_rounded,
                                      size: 18,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
