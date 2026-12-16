import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:conect_college_erp/main.dart' as college_erp;

import '../../../../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';

enum InstitutionType { school, college }

enum UserRole {
  student,
  parent,
  teacher,
  admin,
  superAdmin,
  public,
  collegeStudent,
  collegeFaculty,
  collegeAdmin,
}

final selectedRoleProvider = StateProvider<UserRole>((_) => UserRole.student);

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage>
    with SingleTickerProviderStateMixin {
  final _email = TextEditingController();
  final _pwd = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _pwdFocus = FocusNode();

  bool _loading = false;
  bool _obscure = true;
  bool _showInstitutionChoice = true;
  bool _publicOnlyLogin = false;
  InstitutionType _institution = InstitutionType.school;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _email.dispose();
    _pwd.dispose();
    _pwdFocus.dispose();
    _animationController.dispose();
    super.dispose();
  }

  String _roleToBackend(UserRole r) => switch (r) {
        UserRole.student => 'STUDENT',
        UserRole.parent => 'PARENT',
        UserRole.teacher => 'TEACHER',
        UserRole.admin => 'ADMIN',
        UserRole.superAdmin => 'SUPER_ADMIN',
        UserRole.public => 'PUBLIC',
        UserRole.collegeStudent => 'COLLEGE_STUDENT',
        UserRole.collegeFaculty => 'COLLEGE_FACULTY',
        UserRole.collegeAdmin => 'COLLEGE_ADMIN',
      };

  String _roleLabel(UserRole r) => switch (r) {
        UserRole.student => 'Student',
        UserRole.parent => 'Parent',
        UserRole.teacher => 'Teacher',
        UserRole.admin => 'Admin',
        UserRole.superAdmin => 'Super Admin',
        UserRole.public => 'Public',
        UserRole.collegeStudent => 'College Student',
        UserRole.collegeFaculty => 'College Faculty',
        UserRole.collegeAdmin => 'College Admin',
      };

  IconData _roleIcon(UserRole r) => switch (r) {
        UserRole.student => Icons.school_rounded,
        UserRole.parent => Icons.family_restroom_rounded,
        UserRole.teacher => Icons.co_present_rounded,
        UserRole.admin => Icons.admin_panel_settings_rounded,
        UserRole.superAdmin => Icons.verified_user_rounded,
        UserRole.public => Icons.public_rounded,
        UserRole.collegeStudent => Icons.school_rounded,
        UserRole.collegeFaculty => Icons.co_present_rounded,
        UserRole.collegeAdmin => Icons.admin_panel_settings_rounded,
      };

  List<UserRole> get _institutionRoles => _institution == InstitutionType.school
      ? const [
          UserRole.student,
          UserRole.parent,
          UserRole.teacher,
          UserRole.admin,
          UserRole.superAdmin,
        ]
      : const [
          UserRole.collegeStudent,
          UserRole.collegeFaculty,
          UserRole.collegeAdmin,
        ];

  void _selectInstitution(
    InstitutionType institution, {
    bool publicOnly = false,
  }) {
    if (_loading) return;
    HapticFeedback.selectionClick();
    setState(() {
      _institution = institution;
      _publicOnlyLogin = publicOnly;
      _showInstitutionChoice = false;
    });
    ref.read(selectedRoleProvider.notifier).state = publicOnly
        ? UserRole.public
        : institution == InstitutionType.school
            ? UserRole.student
            : UserRole.collegeStudent;
    _pwd.clear();
  }

  void _openCollegeErp() {
    if (_loading) return;
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProviderScope(
          child: college_erp.ConectApp(
            onChangeInstitution: _returnToInstitutionChooser,
          ),
        ),
      ),
    );
  }

  void _returnToInstitutionChooser() {
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  void _backToInstitutionChoice() {
    if (_loading) return;
    _email.clear();
    _pwd.clear();
    setState(() => _showInstitutionChoice = true);
  }

  String _stripException(String s) => s
      .replaceFirst('Exception: ', '')
      .replaceFirst('DioException: ', '')
      .trim();

  String _loginDestination(String fallback, {bool adminOnly = false}) {
    final requested = GoRouterState.of(context).uri.queryParameters['redirect'];
    if (requested == null) return fallback;
    final uri = Uri.tryParse(requested);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        !uri.path.startsWith('/')) {
      return fallback;
    }
    // An institution admin must land inside the school administration area,
    // even when login was opened from a stale or cross-role deep link.
    if (adminOnly && uri.path != '/admin' && !uri.path.startsWith('/admin/')) {
      return fallback;
    }
    return uri.toString();
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(msg)),
            ],
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _loginWithGoogle() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final success = await ref.read(authProvider.notifier).loginWithGoogle();

      if (!mounted) return;

      if (success) {
        HapticFeedback.mediumImpact();
        context.go(_loginDestination('/feeds'));
      } else {
        final message = ref.read(authProvider).error ?? 'Google login failed';

        _showError(_stripException(message));
      }
    } catch (e) {
      if (mounted) {
        _showError(_stripException(e.toString()));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _login() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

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

        switch (role) {
          case UserRole.public:
            context.go(_loginDestination('/feeds'));
            break;

          case UserRole.superAdmin:
            context.go(_loginDestination('/admin/dashboard'));
            break;
          case UserRole.admin:
            context.go(_loginDestination('/admin/home', adminOnly: true));
            break;
          case UserRole.teacher:
            context.go(_loginDestination('/teacher/dashboard'));
            break;
          case UserRole.student:
            context.go(_loginDestination('/student/dashboard'));
            break;
          case UserRole.parent:
            context.go(_loginDestination('/parent/dashboard'));
            break;
          case UserRole.collegeAdmin:
          case UserRole.collegeFaculty:
          case UserRole.collegeStudent:
            context.go(_loginDestination('/campus'));
            break;
        }
      } else {
        final msg = ref.read(authProvider).error ?? 'Login failed';

        _showError(_stripException(msg));
      }
    } catch (e) {
      if (mounted) {
        _showError(_stripException(e.toString()));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppColors.primary,
      resizeToAvoidBottomInset: true,
      body: _showInstitutionChoice
          ? _buildInstitutionChoice()
          : isWide
              ? _buildWebLayout()
              : _buildMobileLayout(),
    );
  }

  Widget _buildInstitutionChoice() {
    return Container(
      decoration: BoxDecoration(gradient: AppColors.primaryGradient),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.16),
                      blurRadius: 30,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 76,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          Color(0xFF0F1728),
                          BlendMode.srcIn,
                        ),
                        child: Image.asset(
                          'assets/images/conect_logo_silver_transparent.png',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose your institution to continue',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: AppColors.textMuted, fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    _institutionOption(
                      title: 'School',
                      subtitle: 'Open the School sign in',
                      icon: Icons.school_rounded,
                      onTap: () => _selectInstitution(InstitutionType.school),
                    ),
                    const SizedBox(height: 12),
                    _institutionOption(
                      title: 'College',
                      subtitle: 'Open the College sign in',
                      icon: Icons.account_balance_rounded,
                      onTap: _openCollegeErp,
                    ),
                    const SizedBox(height: 12),
                    _institutionOption(
                      title: 'Public',
                      subtitle: 'Open the Public sign in',
                      icon: Icons.public_rounded,
                      onTap: () => _selectInstitution(
                        InstitutionType.school,
                        publicOnly: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _institutionOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _loading ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // MOBILE LAYOUT
  // =========================================================

  Widget _buildMobileLayout() {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width >= 600;

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? 560 : 480,
              ),
              child: Column(
                children: [
                  _mobileHero(isTablet),
                  Transform.translate(
                    offset: const Offset(0, -30),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isTablet ? 24 : 18,
                      ),
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: _loginCard(compact: !isTablet),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Text(
                      '© Conect • Your Digital Campus',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.78),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mobileHero(bool isTablet) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        isTablet ? 48 : 34,
        24,
        isTablet ? 76 : 66,
      ),
      child: Column(
        children: [
          SizedBox(
            width: 270,
            height: 154,
            child: Image.asset(
              'assets/images/conect_logo_silver_transparent.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Welcome back 👋',
            style: TextStyle(
              color: Colors.white.withOpacity(0.88),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your digital campus, all in one place.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.75),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // WEB LAYOUT
  // =========================================================

  Widget _buildWebLayout() {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 320,
                      height: 184,
                      child: Image.asset(
                        'assets/images/conect_logo_silver_transparent.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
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
                      'One platform. Every role.\n'
                      'Feeds, careers, fees, chat — all in one place.',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.75),
                        fontSize: 16,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 48),
                    _featureRow(
                      Icons.dynamic_feed_rounded,
                      'Campus feed & AI studio',
                    ),
                    const SizedBox(height: 14),
                    _featureRow(
                      Icons.currency_rupee_rounded,
                      'Fees, attendance & reports',
                    ),
                    const SizedBox(height: 14),
                    _featureRow(
                      Icons.chat_bubble_rounded,
                      'Parent–Teacher chat',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Container(
            color: AppColors.background,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: _loginCard(compact: false),
                  ),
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

  Widget _loginCard({
    required bool compact,
  }) {
    final role = ref.watch(selectedRoleProvider);

    return _cardContainer(
      compact: compact,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _backToInstitutionChoice,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Change institution'),
              ),
            ),
            Text(
              _publicOnlyLogin
                  ? 'Public sign in'
                  : _institution == InstitutionType.school
                      ? 'School sign in'
                      : 'College sign in',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _publicOnlyLogin
                  ? 'Sign in to your public account.'
                  : _institution == InstitutionType.school
                      ? 'Choose your school account type to continue.'
                      : 'Choose your college account type to continue.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 17),
            _roleSelector(),
            const SizedBox(height: 20),
            const _FieldLabel('Email address'),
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

                final ok = RegExp(
                  r'^[\w.\-]+@([\w\-]+\.)+[\w\-]{2,}$',
                ).hasMatch(s);

                if (!ok) return 'Enter a valid email';

                return null;
              },
              decoration: _inputDecoration(
                hint: 'you@school.com',
                icon: Icons.mail_outline_rounded,
              ),
            ),
            const SizedBox(height: 18),
            const _FieldLabel('Password'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _pwd,
              focusNode: _pwdFocus,
              obscureText: _obscure,
              keyboardType: TextInputType.visiblePassword,
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !_loading,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _login(),
              validator: (v) {
                if ((v ?? '').isEmpty) {
                  return 'Password is required';
                }

                if ((v ?? '').length < 6) {
                  return 'Min 6 characters';
                }

                return null;
              },
              decoration: _inputDecoration(
                hint: 'Enter your password',
                icon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.textMuted,
                    size: 20,
                  ),
                  onPressed: () {
                    setState(() => _obscure = !_obscure);
                  },
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _loading
                    ? null
                    : () => context.push(
                          '/forgot',
                          extra: _roleToBackend(ref.read(selectedRoleProvider)),
                        ),
                child: Text(
                  'Forgot password?',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 53,
              child: FilledButton(
                onPressed: _loading ? null : _login,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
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
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Sign In',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 9),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 19,
                          ),
                        ],
                      ),
              ),
            ),
            if (role == UserRole.public) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                    ),
                    child: Text(
                      'OR',
                      style: TextStyle(
                        color: AppColors.textMuted.withOpacity(0.8),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _loading ? null : _loginWithGoogle,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  backgroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  side: BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.network(
                      'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                      width: 20,
                      height: 20,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.g_mobiledata_rounded,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Continue with Google',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed:
                    _loading ? null : () => context.push('/public-register'),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Create Public Account'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Need an account?',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Contact your school administrator '
                                  'to get access.',
                                ),
                              ),
                            );
                          },
                    child: Text(
                      'Contact School',
                      style: TextStyle(
                        fontSize: 12,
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

  Widget _roleSelector() {
    if (_publicOnlyLogin) {
      return Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.public_rounded, color: AppColors.primary),
            SizedBox(width: 10),
            Text('Public account',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }
    final selectedRole = ref.watch(selectedRoleProvider);
    final roles = _institutionRoles;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 27) / 4;
        return SizedBox(
          height: 78,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: roles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 9),
            itemBuilder: (context, index) {
              final role = roles[index];
              final selected = role == selectedRole;

              return Material(
                color: selected ? AppColors.primary : AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(15),
                child: InkWell(
                  onTap: _loading
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          ref.read(selectedRoleProvider.notifier).state = role;
                          _pwd.clear();
                        },
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    width: cardWidth,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.border,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _roleIcon(role),
                          size: 21,
                          color: selected ? Colors.white : AppColors.primary,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _roleLabel(role),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                selected ? Colors.white : AppColors.textPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // =========================================================
  // SHARED CARD
  // =========================================================

  Widget _cardContainer({
    required bool compact,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 21 : 32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppColors.border.withOpacity(0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surfaceAlt.withOpacity(0.65),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 17,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: AppColors.border.withOpacity(0.8),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: AppColors.primary,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.danger,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.danger,
          width: 1.5,
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        letterSpacing: 0.2,
      ),
    );
  }
}
