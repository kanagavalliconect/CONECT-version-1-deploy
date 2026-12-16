import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/school_back_navigation.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import 'package:conect_mobile/shared/widgets/app_drawer.dart' as app_drawer;

class ShellPage extends ConsumerStatefulWidget {
  final StatefulNavigationShell shell;

  const ShellPage({
    super.key,
    required this.shell,
  });

  static final GlobalKey<ScaffoldState> shellScaffoldKey =
      app_drawer.shellScaffoldKey;

  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage> {
  final List<int> _branchHistory = [];

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final shell = widget.shell;
    final t = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;

    final role = (user?.role ?? '').toUpperCase();
    final modules = user?.modules ?? [];

    final isPublic = user == null || role == 'PUBLIC' || role == 'GUEST';

    final isParent = role == 'PARENT';

    bool hasModule(String key) {
      if (role == 'SUPER_ADMIN') return true;

      final normalizedKey = key.toLowerCase();
      final disabled = (user?.disabledModules ?? const <String>[])
          .map((module) => module.toLowerCase())
          .contains(normalizedKey);
      if (disabled) return false;

      return modules
              .map((module) => module.toLowerCase())
              .contains(normalizedKey) ||
          modules.contains('*') ||
          const {'feed', 'careers'}.contains(normalizedKey);
    }

    // --------------------------------------------------
    // ACTIVE THEME COLORS
    // --------------------------------------------------

    final brandColor = t.primary;
    final backgroundColor = t.background;
    final bottomColor = t.bottomNav;

    // --------------------------------------------------
    // ROLE-BASED NAVIGATION
    // --------------------------------------------------

    final List<_NavTab> availableTabs;

    if (isParent) {
      availableTabs = [
        const _NavTab(
          index: 5,
          icon: Icons.home_rounded,
          label: 'Home',
        ),
        const _NavTab(
          index: 1,
          icon: Icons.work_outline_rounded,
          label: 'Careers',
        ),
        if (hasModule('feed'))
          const _NavTab(
            index: 0,
            icon: Icons.dynamic_feed_outlined,
            label: 'Feeds',
          ),
        const _NavTab(
          index: 2,
          icon: Icons.school_rounded,
          label: 'My Campus',
        ),
        if (hasModule('events'))
          const _NavTab(
            index: 3,
            icon: Icons.calendar_month_outlined,
            label: 'Events',
          ),
        const _NavTab(
          index: 4,
          icon: Icons.sports_esports_outlined,
          label: 'Games',
        ),
      ];
    } else {
      availableTabs = [
        const _NavTab(
          index: 0,
          icon: Icons.dynamic_feed_outlined,
          label: 'Feeds',
        ),
        const _NavTab(
          index: 1,
          icon: Icons.work_outline_rounded,
          label: 'Careers',
        ),
        if (!isPublic)
          const _NavTab(
            index: 2,
            icon: Icons.school_rounded,
            label: 'My Campus',
          ),
        const _NavTab(
          index: 3,
          icon: Icons.calendar_month_outlined,
          label: 'Events',
        ),
        const _NavTab(
          index: 4,
          icon: Icons.sports_esports_outlined,
          label: 'Games',
        ),
      ];
    }

    // --------------------------------------------------
    // CENTRALIZED BUTTON THEME
    // --------------------------------------------------

    final currentTheme = Theme.of(context);

    final themedData = currentTheme.copyWith(
      scaffoldBackgroundColor: backgroundColor,
      colorScheme: currentTheme.colorScheme.copyWith(
        primary: brandColor,
        onPrimary: t.buttonText,
        secondary: t.secondary,
        surface: t.surface,
        onSurface: t.textPrimary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.buttonPrimary,
          foregroundColor: t.buttonText,
          disabledBackgroundColor: t.buttonDisabled,
          disabledForegroundColor: t.buttonDisabledText,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.buttonPrimary,
          foregroundColor: t.buttonText,
          disabledBackgroundColor: t.buttonDisabled,
          disabledForegroundColor: t.buttonDisabledText,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    // --------------------------------------------------
    // MAIN SHELL - NO DEFAULT HEADER
    // --------------------------------------------------

    return SchoolBackNavigationScope(
      role: role,
      location: GoRouterState.of(context).uri.path,
      onBack: () {
        if (_branchHistory.isNotEmpty) {
          shell.goBranch(_branchHistory.removeLast(), initialLocation: false);
          return true;
        }
        if (shell.currentIndex != 0) {
          shell.goBranch(0, initialLocation: false);
          return true;
        }
        return false;
      },
      child: Theme(
        data: themedData,
        child: Scaffold(
          key: ShellPage.shellScaffoldKey,

          backgroundColor: backgroundColor,

          // Drawer remains available for individual pages
          // through shellScaffoldKey.currentState?.openDrawer().

          drawer: const app_drawer.AppDrawer(),

          // No default AppBar.
          appBar: null,

          extendBody: false,

          // ------------------------------------------------
          // PAGE CONTENT
          // ------------------------------------------------

          body: shell,

          // ------------------------------------------------
          // ROLE-BASED BOTTOM NAVIGATION
          // ------------------------------------------------

          bottomNavigationBar: availableTabs.isEmpty
              ? null
              : SafeArea(
                  top: false,
                  child: Container(
                    height: 70,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: bottomColor,
                      border: Border(
                        top: BorderSide(
                          color:
                              Color.lerp(t.border, t.surface, 0.45) ?? t.border,
                          width: 0.8,
                        ),
                      ),
                    ),
                    child: Row(
                      children: availableTabs.map((tab) {
                        return Expanded(
                          child: _buildNavItem(
                            tab: tab,
                            isActive: shell.currentIndex == tab.index,
                            tokens: t,
                            onTap: () {
                              _navigateToBranch(tab.index);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // ------------------------------------------------------
  // BRANCH NAVIGATION
  // ------------------------------------------------------

  void _navigateToBranch(int index) {
    final shell = widget.shell;
    if (index != shell.currentIndex) {
      _branchHistory.add(shell.currentIndex);
    }
    shell.goBranch(
      index,
      initialLocation: true,
    );
  }

  // ------------------------------------------------------
  // PROFESSIONAL NAVIGATION ITEM
  // ------------------------------------------------------

  Widget _buildNavItem({
    required _NavTab tab,
    required bool isActive,
    required ThemeTokens tokens,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 3,
        vertical: 6,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          splashColor: tokens.primary.withOpacity(0.12),
          highlightColor: tokens.primary.withOpacity(0.06),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(
              horizontal: 3,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: isActive ? tokens.selectedItem : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: isActive ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    tab.icon,
                    size: 21,
                    color: isActive
                        ? tokens.selectedNavigationText
                        : tokens.unselectedItem,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    color: isActive
                        ? tokens.selectedNavigationText
                        : tokens.unselectedItem,
                    fontSize: 10,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  ),
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------
// NAVIGATION TAB MODEL
// --------------------------------------------------------

class _NavTab {
  final int index;

  final IconData icon;

  final String label;

  const _NavTab({
    required this.index,
    required this.icon,
    required this.label,
  });
}
