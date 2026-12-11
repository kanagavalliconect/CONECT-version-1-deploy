class SuperAdminRouteInfo {
  final String title;
  final String parentPath;
  final bool isRoot;
  final bool showBackButton;

  const SuperAdminRouteInfo({
    required this.title,
    this.parentPath = '/admin/dashboard',
    this.isRoot = false,
    this.showBackButton = false,
  });
}

class SuperAdminRoutes {
  static const Map<String, SuperAdminRouteInfo> routes = {
    '/admin/dashboard': SuperAdminRouteInfo(title: 'Dashboard', isRoot: true),
    '/admin/institutions':
        SuperAdminRouteInfo(title: 'Institution Management', isRoot: true),
    '/admin/managers': SuperAdminRouteInfo(title: 'All Managers', isRoot: true),
    '/admin/modules':
        SuperAdminRouteInfo(title: 'Module Management', isRoot: true),
    '/admin/subscriptions':
        SuperAdminRouteInfo(title: 'Subscriptions', isRoot: true),
    '/admin/payments': SuperAdminRouteInfo(title: 'Payments', isRoot: true),
    '/admin/users': SuperAdminRouteInfo(title: 'User Management', isRoot: true),
    '/admin/reports':
        SuperAdminRouteInfo(title: 'Reports & Analytics', isRoot: true),
    '/admin/themes':
        SuperAdminRouteInfo(title: 'Theme Management', isRoot: true),
    '/admin/announcements':
        SuperAdminRouteInfo(title: 'Notifications', isRoot: true),
    '/admin/audit-logs': SuperAdminRouteInfo(title: 'Audit Logs', isRoot: true),
    '/admin/settings':
        SuperAdminRouteInfo(title: 'Platform Settings', isRoot: true),
    '/admin/managers/assignments':
        SuperAdminRouteInfo(title: 'Institution Assignments', isRoot: true),
    '/admin/managers/permissions':
        SuperAdminRouteInfo(title: 'Manager Permissions', isRoot: true),
    '/admin/managers/reports':
        SuperAdminRouteInfo(title: 'Manager Reports', isRoot: true),
    '/admin/institutions/create': SuperAdminRouteInfo(
        title: 'Add Institution',
        parentPath: '/admin/institutions',
        showBackButton: true),
    '/admin/institutions/:id': SuperAdminRouteInfo(
        title: 'Institution Details',
        parentPath: '/admin/institutions',
        showBackButton: true),
    '/admin/institutions/:id/theme': SuperAdminRouteInfo(
        title: 'Theme Management',
        parentPath: '/admin/institutions',
        showBackButton: true),
    '/admin/institutions/:id/modules': SuperAdminRouteInfo(
        title: 'Manage Modules',
        parentPath: '/admin/institutions',
        showBackButton: true),
    '/admin/managers/create': SuperAdminRouteInfo(
        title: 'Add Manager',
        parentPath: '/admin/managers',
        showBackButton: true),
    '/admin/managers/:id': SuperAdminRouteInfo(
        title: 'Manager Profile',
        parentPath: '/admin/managers',
        showBackButton: true),
    '/admin/managers/:id/edit': SuperAdminRouteInfo(
        title: 'Edit Manager',
        parentPath: '/admin/managers',
        showBackButton: true),
    '/admin/managers/:id/assign': SuperAdminRouteInfo(
        title: 'Assign Institution',
        parentPath: '/admin/managers',
        showBackButton: true),
    '/admin/managers/:id/permissions': SuperAdminRouteInfo(
        title: 'Manage Permissions',
        parentPath: '/admin/managers',
        showBackButton: true),
    '/admin/managers/:id/activity': SuperAdminRouteInfo(
        title: 'Manager Activity',
        parentPath: '/admin/managers',
        showBackButton: true),
    '/admin/super/moderation': SuperAdminRouteInfo(
        title: 'Platform Moderation',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/create-post': SuperAdminRouteInfo(
        title: 'Create Post',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/content-moderation': SuperAdminRouteInfo(
        title: 'Content Moderation',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/jobs/create': SuperAdminRouteInfo(
        title: 'Post a Job',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/events/create': SuperAdminRouteInfo(
        title: 'Create Event',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/feed/create': SuperAdminRouteInfo(
        title: 'Create Post',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/feed-admin': SuperAdminRouteInfo(
        title: 'Platform Campus Feed',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/events': SuperAdminRouteInfo(
        title: 'Platform Events',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/careers': SuperAdminRouteInfo(
        title: 'Platform Careers',
        parentPath: '/admin/dashboard',
        showBackButton: true),
    '/admin/super/saved-posts': SuperAdminRouteInfo(
        title: 'Saved Posts',
        parentPath: '/admin/dashboard',
        showBackButton: true),
  };

  static SuperAdminRouteInfo getInfo(String location) {
    if (routes.containsKey(location)) return routes[location]!;
    for (final entry in routes.entries) {
      if (entry.key.contains(':id')) {
        final pattern = entry.key.replaceAll(':id', '[^/]+');
        final regex = RegExp('^${pattern}\$');
        if (regex.hasMatch(location)) return entry.value;
      }
    }
    return const SuperAdminRouteInfo(title: 'Super Admin', isRoot: true);
  }
}
