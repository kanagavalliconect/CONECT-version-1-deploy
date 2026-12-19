import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Back history used only by the School application roles.
class SchoolNavigationHistory {
  SchoolNavigationHistory._();

  static final List<String> _routes = <String>[];

  static bool isSchoolRole(String? role) => const {
        'PUBLIC',
        'SUPER_ADMIN',
        'ADMIN',
        'TEACHER',
        'STUDENT',
        'PARENT',
        'STAFF',
        'GUEST',
      }.contains(role?.toUpperCase());

  static bool isSchoolLocation(String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    return !path.startsWith('/admin/college') &&
        !path.startsWith('/college/') &&
        path != '/college';
  }

  static void recordTransition({
    required String? role,
    required String from,
    required String to,
  }) {
    if (!isSchoolRole(role) ||
        !isSchoolLocation(from) ||
        !isSchoolLocation(to) ||
        from == to) {
      return;
    }

    if (_routes.isEmpty || _routes.last != from) {
      _routes.add(from);
    }
  }

  static String? takePrevious({required String role, required String current}) {
    if (!isSchoolRole(role) || !isSchoolLocation(current)) return null;
    while (_routes.isNotEmpty) {
      final previous = _routes.removeLast();
      if (previous != current && isSchoolLocation(previous)) return previous;
    }
    return null;
  }

  static void clear() => _routes.clear();

  static String homeFor(String role) => switch (role.toUpperCase()) {
        'SUPER_ADMIN' => '/admin/dashboard',
        'ADMIN' => '/admin/home',
        'TEACHER' => '/teacher/dashboard',
        'STUDENT' => '/student/dashboard',
        'PARENT' => '/parent/dashboard',
        'STAFF' => '/campus',
        _ => '/feeds',
      };

  static bool isHome(String role, String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    return path == homeFor(role);
  }
}

/// Intercepts device back only for School roles and routes. Native GoRouter
/// pushes still pop normally before the drawer history is considered.
class SchoolBackNavigationScope extends StatelessWidget {
  static final ValueNotifier<bool> drawerOpen = ValueNotifier<bool>(false);

  static void setDrawerOpen(bool isOpen) {
    drawerOpen.value = isOpen;
  }

  const SchoolBackNavigationScope({
    required this.role,
    required this.location,
    required this.child,
    this.onBack,
    super.key,
  });

  final String? role;
  final String location;
  final Widget child;
  final bool Function()? onBack;

  @override
  Widget build(BuildContext context) {
    final active = SchoolNavigationHistory.isSchoolRole(role) &&
        SchoolNavigationHistory.isSchoolLocation(location);
    if (!active) return child;

    final normalizedRole = role!.toUpperCase();
    final isHome = SchoolNavigationHistory.isHome(normalizedRole, location);
    final canPopRoute = GoRouter.of(context).canPop();

    return ValueListenableBuilder<bool>(
      valueListenable: drawerOpen,
      builder: (context, drawerIsOpen, _) => PopScope<Object?>(
        canPop: drawerIsOpen || (!isHome && canPopRoute),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || drawerIsOpen) return;
          _handleBack(context, normalizedRole, isHome);
        },
        child: child,
      ),
    );
  }

  Future<void> _handleBack(
    BuildContext context,
    String normalizedRole,
    bool isHome,
  ) async {
    final previous = SchoolNavigationHistory.takePrevious(
      role: normalizedRole,
      current: location,
    );
    if (previous != null) {
      if (context.mounted) context.go(previous);
      return;
    }

    if (onBack?.call() ?? false) return;

    if (!isHome) {
      if (context.mounted) {
        context.go(SchoolNavigationHistory.homeFor(normalizedRole));
      }
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Exit CONECT?'),
        content: const Text('Are you sure you want to exit the application?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('NO'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('YES'),
          ),
        ],
      ),
    );

    if (shouldExit == true) await SystemNavigator.pop();
  }
}
