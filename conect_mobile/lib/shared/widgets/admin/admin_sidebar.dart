
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/theme_tokens.dart';
import '../../../features/auth/presentation/providers/auth_provider.dart';
import 'admin_nav.dart';
import 'admin_tokens.dart';

class AdminSidebar extends ConsumerWidget {
  final bool collapsed;
  final VoidCallback? onNavigate;

  const AdminSidebar({
    super.key,
    this.collapsed = false,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;
    final location = GoRouterState.of(context).uri.path;

    return Container(
      color: t.surface,
      child: SafeArea(
        child: Column(
          children: [
            _Brand(
              collapsed: collapsed,
              schoolName: user?.schoolName,
            ),

            Divider(height: 1, color: t.border),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AdminSpacing.md,
                  vertical: AdminSpacing.md,
                ),
                children: [
                  // Back to App - visible only in expanded mode.
                  if (!collapsed) ...[
                    _BackToApp(
                      onTap: () {
                        onNavigate?.call();
                        context.go('/feeds');
                      },
                    ),
                    const SizedBox(height: AdminSpacing.md),
                    Divider(height: 1, color: t.border),
                    const SizedBox(height: AdminSpacing.md),
                  ],

                  // Existing navigation items.
                  for (final item in adminNavItems) ...[
                    _Tile(
                      item: item,
                      collapsed: collapsed,
                      active: adminIsActive(location, item.path),
                      onTap: () {
                        onNavigate?.call();

                        if (location != item.path) {
                          context.go(item.path);
                        }
                      },
                    ),
                    const SizedBox(height: AdminSpacing.xs),
                  ],
                ],
              ),
            ),

            Divider(height: 1, color: t.border),

            // Existing authenticated user footer.
            _Footer(
              collapsed: collapsed,
              name: user?.displayName ?? 'Admin',
              role: user?.role ?? 'ADMIN',
              onSignOut: () async {
                HapticFeedback.mediumImpact();
                onNavigate?.call();

                await ref.read(authProvider.notifier).logout();

                if (context.mounted) {
                  context.go('/login');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// BRAND
// -----------------------------------------------------------------------------

class _Brand extends ConsumerWidget {
  final bool collapsed;
  final String? schoolName;

  const _Brand({
    required this.collapsed,
    this.schoolName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final displayName = (schoolName?.trim().isNotEmpty ?? false)
        ? schoolName!.trim()
        : 'Conect';

    final logo = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(AdminRadius.control),
        boxShadow: [
          BoxShadow(
            color: t.primary.withOpacity(0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        Icons.school_rounded,
        size: 21,
        color: t.textOnPrimary,
      ),
    );

    return SizedBox(
      height: AdminSizes.topBarHeight + 4,
      child: collapsed
          ? Center(
              child: Tooltip(
                message: displayName,
                child: logo,
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AdminSpacing.lg,
              ),
              child: Row(
                children: [
                  logo,
                  const SizedBox(width: AdminSpacing.md),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AdminText.cardTitle(t).copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'School Admin',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AdminText.caption(t).copyWith(
                            letterSpacing: 0.2,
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

// -----------------------------------------------------------------------------
// BACK TO APP
// -----------------------------------------------------------------------------

class _BackToApp extends ConsumerWidget {
  final VoidCallback onTap;

  const _BackToApp({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AdminRadius.control),
      child: InkWell(
        borderRadius: BorderRadius.circular(AdminRadius.control),
        hoverColor: t.primary.withOpacity(0.06),
        focusColor: t.primary.withOpacity(0.10),
        splashColor: t.primary.withOpacity(0.12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AdminSpacing.md,
            vertical: AdminSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                Icons.arrow_back_rounded,
                size: 18,
                color: t.textMuted,
              ),
              const SizedBox(width: AdminSpacing.sm),
              Expanded(
                child: Text(
                  'Back to App',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdminText.caption(t).copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.textMuted,
                  ),
                ),
              ),
              Icon(
                Icons.open_in_new_rounded,
                size: 15,
                color: t.textMuted.withOpacity(0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// NAVIGATION TILE
// -----------------------------------------------------------------------------

class _Tile extends ConsumerWidget {
  final AdminNavItem item;
  final bool collapsed;
  final bool active;
  final VoidCallback onTap;

  const _Tile({
    required this.item,
    required this.collapsed,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final foreground = active ? t.primary : t.textPrimary;

    final background = active
        ? t.primary.withOpacity(0.10)
        : Colors.transparent;

    final radius = BorderRadius.circular(AdminRadius.control);

    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOut,
      height: 46,
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius,
        border: Border.all(
          color: active
              ? t.primary.withOpacity(0.12)
              : Colors.transparent,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          hoverColor: t.primary.withOpacity(0.07),
          focusColor: t.primary.withOpacity(0.10),
          splashColor: t.primary.withOpacity(0.12),
          highlightColor: t.primary.withOpacity(0.06),
          onTap: onTap,
          child: Stack(
            children: [
              if (active)
                Positioned(
                  left: 0,
                  top: 9,
                  bottom: 9,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: t.primary,
                      borderRadius: BorderRadius.circular(
                        AdminRadius.pill,
                      ),
                    ),
                  ),
                ),

              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: collapsed ? 0 : AdminSpacing.md,
                ),
                child: Row(
                  mainAxisAlignment: collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    Icon(
                      item.icon,
                      size: AdminSizes.icon,
                      color: foreground,
                    ),

                    if (!collapsed) ...[
                      const SizedBox(width: AdminSpacing.md),

                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.2,
                            letterSpacing: 0.1,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: foreground,
                          ),
                        ),
                      ),

                      if (active)
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: t.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (collapsed) {
      return Tooltip(
        message: item.label,
        waitDuration: const Duration(milliseconds: 350),
        child: tile,
      );
    }

    return tile;
  }
}

// -----------------------------------------------------------------------------
// FOOTER
// -----------------------------------------------------------------------------

class _Footer extends ConsumerWidget {
  final bool collapsed;
  final String name;
  final String role;
  final VoidCallback onSignOut;

  const _Footer({
    required this.collapsed,
    required this.name,
    required this.role,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final signOut = IconButton(
      tooltip: 'Sign out',
      onPressed: onSignOut,
      style: IconButton.styleFrom(
        foregroundColor: t.danger,
        hoverColor: t.danger.withOpacity(0.08),
        focusColor: t.danger.withOpacity(0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AdminRadius.control),
        ),
      ),
      icon: const Icon(Icons.logout_rounded),
      iconSize: AdminSizes.icon,
    );

    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AdminSpacing.md,
        ),
        child: Center(
          child: Tooltip(
            message: 'Sign out',
            child: signOut,
          ),
        ),
      );
    }

    final displayName = name.trim().isEmpty ? 'Admin' : name.trim();
    final initial = displayName[0].toUpperCase();

    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.md),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: t.primary.withOpacity(0.12),
            child: Text(
              initial,
              style: TextStyle(
                color: t.primary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),

          const SizedBox(width: AdminSpacing.md),

          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdminText.bodyStrong(t).copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdminText.caption(t),
                ),
              ],
            ),
          ),

          const SizedBox(width: AdminSpacing.xs),

          signOut,
        ],
      ),
    );
  }
}
