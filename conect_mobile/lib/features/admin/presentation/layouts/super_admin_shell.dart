import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/navigation/school_back_navigation.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class SuperAdminShell extends ConsumerStatefulWidget {
  final Widget child;
  static final GlobalKey<ScaffoldState> shellScaffoldKey =
      GlobalKey<ScaffoldState>();
  const SuperAdminShell({super.key, required this.child});

  @override
  ConsumerState<SuperAdminShell> createState() => _SuperAdminShellState();
}

class _SuperAdminShellState extends ConsumerState<SuperAdminShell> {
  final TextEditingController _searchController = TextEditingController();
  String _drawerSearchQuery = '';
  int _visibleSearchMatches = 0;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_handleSearchChanged);
  }

  void _handleSearchChanged() {
    setState(() => _drawerSearchQuery = _searchController.text.trim());
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 1024;
    final tokens = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;
    final location = GoRouterState.of(context).uri.path;
    final showDrawer = !isDesktop;
    const headerTitles = {
      '/admin/dashboard': 'Super Admin',
      '/admin/super/saved-posts': 'Saved Posts',
      '/admin/institutions': 'Institution Management',
      '/admin/users': 'User Management',
      '/admin/reports': 'Reports & Analytics',
      '/admin/settings': 'Platform Settings',
      '/admin/subscriptions': 'Subscription / Plan Management',
      '/admin/super/create-post': 'Create Post',
      '/admin/super/content-moderation': 'Content Moderation',
      '/admin/super/moderation': 'Content Moderation',
      '/admin/super/events/create': 'Create Event',
    };
    final headerTitle =
        headerTitles[location] ?? _headerTitleForLocation(location);
    final isCreateEvent = location == '/admin/super/events/create';

    return SchoolBackNavigationScope(
      role: user?.role,
      location: location,
      child: Scaffold(
        key: SuperAdminShell.shellScaffoldKey,
        onDrawerChanged: SchoolNavigationHistory.isSchoolRole(user?.role)
            ? SchoolBackNavigationScope.setDrawerOpen
            : null,
        backgroundColor: tokens.background,
        drawer: showDrawer
            ? _buildDrawer(context, location, width: _drawerWidth(screenWidth))
            : null,
        body: Row(
          children: [
            if (isDesktop) _buildDesktopSidebar(context, location, screenWidth),
            Expanded(
              child: Column(
                children: [
                  if (headerTitle != null)
                    _buildPageHeader(
                      context,
                      isDesktop,
                      headerTitle,
                      showBackButton: isCreateEvent,
                    ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: isDesktop
                          ? const BorderRadius.only(
                              topLeft: Radius.circular(24))
                          : BorderRadius.zero,
                      child: widget.child,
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

  String? _headerTitleForLocation(String location) {
    final segments = location.split('/')..removeWhere((part) => part.isEmpty);
    if (segments.length == 3 &&
        segments[1] == 'institutions' &&
        segments[2] != 'create') {
      return 'Institution Details';
    }
    if (segments.length == 4 && segments[1] == 'institutions') {
      return switch (segments[3]) {
        'theme' => 'Theme Management',
        'modules' => 'Manage Modules',
        _ => 'Institution Details',
      };
    }
    return null;
  }

  Widget _buildPageHeader(BuildContext context, bool isDesktop, String title,
      {bool showBackButton = false}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: SuperAdminTheme.maroonPrimary,
        border: Border(bottom: BorderSide(color: Colors.white24)),
      ),
      child: Row(
        children: [
          if (showBackButton)
            IconButton(
              tooltip: 'Back to Campus Events',
              onPressed: () => context.go('/admin/super/events'),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            )
          else if (!isDesktop)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open navigation drawer',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded, color: Colors.white),
              ),
            ),
          if (isDesktop || showBackButton) const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          NotificationBell(
            iconColor: Colors.white,
            buttonColor: Colors.transparent,
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar(
      BuildContext context, String location, double screenWidth) {
    final tokens = ref.watch(themeTokensProvider);
    return Container(
      width: _drawerWidth(screenWidth),
      color: tokens.sidebar,
      child: Column(
        children: [
          _buildBrandHeader(),
          Expanded(child: _buildNavList(context, location)),
          _buildFooter(context),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, String location,
      {required double width}) {
    final tokens = ref.watch(themeTokensProvider);
    return Drawer(
      width: width,
      backgroundColor: tokens.sidebar,
      child: SafeArea(
        child: Column(
          children: [
            _buildBrandHeader(),
            Expanded(child: _buildNavList(context, location)),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    final tokens = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;
    final name = user?.displayName ?? 'Super Admin';
    final avatarUrl = user?.avatarUrl;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 18),
      decoration: BoxDecoration(
        border: Border(
            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: const Icon(Icons.school_outlined,
                    color: Colors.white, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text('CONECT',
                    style: TextStyle(
                        color: tokens.textOnPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3)),
              ),
              Icon(Icons.verified_user_outlined,
                  color: Colors.white.withValues(alpha: 0.55), size: 18),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white.withValues(alpha: 0.15),
                backgroundImage: avatarUrl == null || avatarUrl.isEmpty
                    ? null
                    : NetworkImage(avatarUrl),
                child: avatarUrl == null || avatarUrl.isEmpty
                    ? Text(name.isEmpty ? 'S' : name[0].toUpperCase(),
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700))
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('SUPER ADMIN',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.62),
                            letterSpacing: 0.8,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavList(BuildContext context, String location) {
    final tokens = ref.watch(themeTokensProvider);
    _visibleSearchMatches = 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _buildDrawerSearch(tokens),
          _buildNavItem(context, 'Dashboard', Icons.dashboard_rounded,
              '/admin/dashboard', location),

          // 👇 Change these paths to the new Super Admin routes 👇
          _buildNavItem(context, 'Campus Feed', Icons.dynamic_feed_rounded,
              '/admin/super/feed', location),

          _buildNavItem(context, 'Events', Icons.event_rounded,
              '/admin/super/events', location),

          _buildNavItem(context, 'Careers', Icons.work_rounded,
              '/admin/super/careers', location),

          _buildNavItem(context, 'Saved Posts', Icons.bookmark_rounded,
              '/admin/super/saved-posts', location),

          _buildNavItem(context, 'Institution Management',
              Icons.school_outlined, '/admin/institutions', location),
          _buildNavItem(context, 'Subscription / Plan Management',
              Icons.card_membership_outlined, '/admin/subscriptions', location),
          _buildNavItem(context, 'User Management', Icons.people_outline,
              '/admin/users', location),
          _buildNavItem(context, 'Reports & Analytics', Icons.insights_outlined,
              '/admin/reports', location),
          _buildNavItem(context, 'Settings', Icons.settings_outlined,
              '/admin/settings', location),
          if (_drawerSearchQuery.isNotEmpty && _visibleSearchMatches == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'No menu items found',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.62),
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDrawerSearch(ThemeTokens tokens) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search menu',
          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.58)),
          prefixIcon: Icon(Icons.search_rounded,
              color: Colors.white.withValues(alpha: 0.68), size: 21),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: _searchController.clear,
                  icon: Icon(Icons.close_rounded,
                      color: Colors.white.withValues(alpha: 0.68), size: 19),
                ),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.08),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide:
                BorderSide(color: Colors.white.withValues(alpha: 0.13)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(
              color: tokens.textOnPrimary.withValues(alpha: 0.75),
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, String title, IconData icon,
      String path, String currentLocation) {
    final query = _drawerSearchQuery.toLowerCase();
    if (query.isNotEmpty && !title.toLowerCase().contains(query)) {
      return const SizedBox.shrink();
    }
    if (query.isNotEmpty) _visibleSearchMatches++;

    // ✅ Fixed: Uses startsWith to correctly highlight nested and exact routes
    final isActive =
        currentLocation == path || currentLocation.startsWith('$path/');

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: InkWell(
        onTap: () {
          final scaffold = SuperAdminShell.shellScaffoldKey.currentState;
          if (scaffold?.isDrawerOpen == true) {
            scaffold!.closeDrawer();
          }
          context.push(path);
        },
        borderRadius: BorderRadius.circular(14),
        splashColor: Colors.white.withValues(alpha: 0.08),
        highlightColor: Colors.white.withValues(alpha: 0.04),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: isActive
                ? Colors.white.withValues(alpha: 0.13)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActive
                  ? Colors.white.withValues(alpha: 0.09)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                height: 34,
                child: Icon(icon,
                    color: Colors.white.withValues(alpha: isActive ? 1 : 0.78),
                    size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color:
                            Colors.white.withValues(alpha: isActive ? 1 : 0.78),
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 13)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: isActive ? 6 : 0,
                height: 6,
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(
        children: [
          Divider(color: Colors.white.withValues(alpha: 0.14), height: 1),
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () async {
                final scaffold = SuperAdminShell.shellScaffoldKey.currentState;
                if (scaffold?.isDrawerOpen == true) {
                  scaffold!.closeDrawer();
                }
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
              borderRadius: BorderRadius.circular(14),
              splashColor: Colors.white.withValues(alpha: 0.08),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.logout_outlined,
                        color: Colors.white.withValues(alpha: 0.78), size: 20),
                    const SizedBox(width: 13),
                    Text('Logout',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _drawerWidth(double screenWidth) =>
      (screenWidth * 0.82).clamp(280.0, 320.0).toDouble();
}
