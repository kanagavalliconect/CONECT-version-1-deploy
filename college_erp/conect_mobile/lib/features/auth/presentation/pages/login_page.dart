import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/conect_logo_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
// ─────────────────────────────────────────────────────────────
// Role enum + selector (kept in this file for portability)
// ─────────────────────────────────────────────────────────────
enum UserRole { student, parent, teacher, admin, superAdmin, public }

final selectedRoleProvider = StateProvider<UserRole>((_) => UserRole.student);

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.onChangeInstitution});

  final VoidCallback? onChangeInstitution;
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _email = TextEditingController();
  final _pwd = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _pwdFocus = FocusNode();

  bool _loading = false;
  bool _obscure = true;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _pwdFocus.addListener(() {
      if (!_pwdFocus.hasFocus) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pwdFocus.hasFocus || !_scrollController.hasClients) {
          return;
        }
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _email.dispose();
    _pwd.dispose();
    _pwdFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    HapticFeedback.lightImpact();

    try {
      final role = ref.read(selectedRoleProvider);
      final success = await ref.read(authProvider.notifier).login(
            email: _email.text.trim(),
            password: _pwd.text,
            role: _roleToBackend(role),
          );

      if (!mounted) return;

      if (success) {
        HapticFeedback.mediumImpact();
        // ✅ Route based on server-returned role + institutionType
        final user = ref.read(authProvider).user;
        final actualRole = user?.role ?? '';

        if (role == UserRole.public) {
          context.go('/public/home');
        } else if (role == UserRole.superAdmin || actualRole == 'SUPER_ADMIN') {
          context.go('/admin/dashboard');
        } else if (actualRole == 'COLLEGE_FACULTY' || actualRole == 'TEACHER') {
          context.go('/teacher/home');
        } else if (actualRole == 'COLLEGE_STUDENT' || actualRole == 'STUDENT') {
          context.go('/student/home');
        } else if (actualRole == 'PARENT' || role == UserRole.parent) {
          context.go('/parent/dashboard');
        } else if (actualRole == 'COLLEGE_ADMIN' ||
            user?.institutionType == 'COLLEGE') {
          context.go('/college/dashboard');
        } else if (actualRole == 'ADMIN' || role == UserRole.admin) {
          context.go('/admin/dashboard');
        } else {
          context.go('/campus');
        }
      } else {
        final msg = ref.read(authProvider).error ?? 'Login failed';
        _showError(_stripException(msg));
      }
    } catch (e) {
      if (mounted) _showError(_stripException(e.toString()));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _stripException(String s) => s
      .replaceFirst('Exception: ', '')
      .replaceFirst('DioException: ', '')
      .trim();

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(msg)),
            ],
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ─────────────────────────────────────────────────────────────


  String _roleToBackend(UserRole r) => switch (r) {
        UserRole.student => 'COLLEGE_STUDENT',
        UserRole.parent => 'PARENT',
        UserRole.teacher => 'TEACHER',
        UserRole.admin => 'ADMIN',
        UserRole.superAdmin => 'SUPER_ADMIN',
        UserRole.public => 'PUBLIC',
      };

  String _roleLabel(UserRole r) => switch (r) {
        UserRole.student => 'Student',
        UserRole.parent => 'Parent',
        UserRole.teacher => 'Teacher',
        UserRole.admin => 'Admin',
        UserRole.superAdmin => 'Super Admin',
        UserRole.public => 'Public',
      };

  IconData _roleIcon(UserRole r) => switch (r) {
        UserRole.student => Icons.school_outlined,
        UserRole.parent => Icons.family_restroom_rounded,
        UserRole.teacher => Icons.co_present_rounded,
        UserRole.admin => Icons.admin_panel_settings_outlined,
        UserRole.superAdmin => Icons.verified_user_outlined,
        UserRole.public => Icons.public_outlined,
      };

  @override
  Widget build(BuildContext context) {
    // Responsive split — 900px+ gets side-by-side hero + form
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: isWide ? AppColors.background : AppColors.primary,
      body: SafeArea(
        child: isWide ? _buildWebLayout() : _buildMobileLayout(),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────
  // MOBILE / TABLET
  // ───────────────────────────────────────────────────────────
  Widget _buildMobileLayout() {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width >= 600;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(
            0, 0, 0, bottomPadding + 24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isTablet ? 560 : 720),
            child: Column(
              children: [
                // ─── Brand hero ───
                _mobileHero(),
                // ─── Form card ───
                Transform.translate(
                  offset: const Offset(0, -28),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 24 : 16,
                    ),
                    child: _formCard(compact: !isTablet),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _mobileHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 80),
      decoration: const BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Column(
        children: [
          const SizedBox(
            width: 270,
            height: 110,
            child: ConectLogoImage(),
          ),
          const SizedBox(height: 6),
          Text(
            'Welcome back 👋',
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────
  // WEB / DESKTOP
  // ───────────────────────────────────────────────────────────
  Widget _buildWebLayout() {
    return Row(
      children: [
        // Left: full-height brand hero
        Expanded(
          flex: 5,
          child: Container(
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(
                      width: 320,
                      height: 130,
                      child: ConectLogoImage(),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Your Digital Campus\nstarts here.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        letterSpacing: -1.2,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'One login. Every role.\nFeeds, careers, fees, chat — all in one place.',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.75),
                        fontSize: 16,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 48),
                    _featureRow(Icons.school_rounded, 'Campus & AI studio'),
                    const SizedBox(height: 14),
                    _featureRow(Icons.currency_rupee_rounded,
                        'Fees, attendance & reports'),
                    const SizedBox(height: 14),
                    _featureRow(
                        Icons.chat_bubble_rounded, 'Parent–Teacher chat'),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Right: form panel
        Expanded(
          flex: 4,
          child: Container(
            color: AppColors.background,
            child: Center(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.all(48),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: _formCard(compact: false, web: true),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _featureRow(IconData icon, String text) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 14),
        Text(
          text,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────
  // THE FORM CARD (shared across mobile/web)
  // ───────────────────────────────────────────────────────────
  Widget _formCard({required bool compact, bool web = false}) {
    return Container(
      padding: EdgeInsets.all(compact ? 24 : 32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.onChangeInstitution != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _loading ? null : widget.onChangeInstitution,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Change institution'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ),
            // Header
            Text(
              web ? 'Sign in' : 'Sign in to continue',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Choose your role and enter credentials',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 22),

            // ─── Role selector ───
            const _FieldLabel('I am a'),
            const SizedBox(height: 10),
            _RoleSelector(
              enabled: !_loading,
              onChanged: (r) {
                HapticFeedback.selectionClick();
                ref.read(selectedRoleProvider.notifier).state = r;
              },
              labelBuilder: _roleLabel,
              iconBuilder: _roleIcon,
            ),
            const SizedBox(height: 20),

            // ─── Email ───
            const _FieldLabel('Email'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !_loading,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => _pwdFocus.requestFocus(),
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.isEmpty) return 'Email is required';
                final ok =
                    RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$').hasMatch(s);
                if (!ok) return 'Enter a valid email';
                return null;
              },
              decoration: const InputDecoration(
                hintText: 'you@school.com',
                prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 16),

            // ─── Password ───
            const _FieldLabel('Password'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _pwd,
              focusNode: _pwdFocus,
              obscureText: _obscure,
              enabled: !_loading,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _login(),
              validator: (v) {
                if ((v ?? '').isEmpty) return 'Password is required';
                if ((v ?? '').length < 6) return 'Min 6 characters';
                return null;
              },
              decoration: InputDecoration(
                hintText: '••••••••',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),

            // ─── Sign in ───
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _loading ? null : _login,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Sign In',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            // ─── Footer ───
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'New here?',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Contact your school administrator to get access.'),
                              ),
                            );
                          },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Contact School',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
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
}

// ─────────────────────────────────────────────────────────────
// Small widgets
// ─────────────────────────────────────────────────────────────
class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }
}

/// Horizontal scrollable role chips with icons.
class _RoleSelector extends ConsumerWidget {
  final bool enabled;
  final ValueChanged<UserRole> onChanged;
  final String Function(UserRole) labelBuilder;
  final IconData Function(UserRole) iconBuilder;

  const _RoleSelector({
    required this.enabled,
    required this.onChanged,
    required this.labelBuilder,
    required this.iconBuilder,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedRoleProvider);
    final roles =
        UserRole.values.where((role) => role != UserRole.public).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 30) / 4;
        return SizedBox(
          height: 78,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: roles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final r = roles[i];
              final isSel = selected == r;

              return GestureDetector(
                onTap: enabled ? () => onChanged(r) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  width: cardWidth,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
                  decoration: BoxDecoration(
                    color: isSel ? AppColors.primary : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSel ? AppColors.primary : AppColors.border,
                      width: isSel ? 1.8 : 1.2,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        iconBuilder(r),
                        size: 22,
                        color: isSel ? Colors.white : AppColors.textMuted,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        labelBuilder(r),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                          color: isSel ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
