
import 'package:flutter/material.dart';

class AdminNavChild {
  final String label;
  final String path;

  const AdminNavChild(this.label, this.path);
}

class AdminNavItem {
  final String label;
  final IconData icon;
  final String path;
  final List<AdminNavChild> children;

  const AdminNavItem(
    this.label,
    this.icon,
    this.path, {
    this.children = const [],
  });
}

const List<AdminNavItem> adminNavItems = [
  AdminNavItem('Dashboard', Icons.dashboard_outlined, '/admin/home'),
  AdminNavItem('Student Management', Icons.school_outlined, '/admin/students'),
  AdminNavItem('Teacher Management', Icons.person_outline, '/admin/teachers'),
  AdminNavItem('Attendance', Icons.fact_check_outlined, '/admin/attendance'),
  AdminNavItem('Examination', Icons.assignment_outlined, '/admin/exams'),
  AdminNavItem('Fees Management', Icons.receipt_long_outlined, '/admin/fees'),
  AdminNavItem(
    'Teacher Performance',
    Icons.trending_up,
    '/admin/teacher-performance',
  ),
  AdminNavItem('Campus Feed', Icons.dynamic_feed_outlined, '/admin/feed'),
  AdminNavItem('Settings', Icons.settings_outlined, '/admin/settings'),
];

bool adminIsActive(String current, String path) {
  final normalizedCurrent = _normalizePath(current);
  final normalizedPath = _normalizePath(path);

  if (normalizedPath == '/admin/home') {
    return normalizedCurrent == normalizedPath;
  }

  return normalizedCurrent == normalizedPath ||
      normalizedCurrent.startsWith('$normalizedPath/');
}

/// Returns true only when the current location exactly matches
/// one of the configured root navigation routes.
bool adminIsRootRoute(String location) {
  final normalized = _normalizePath(location);

  return adminNavItems.any(
    (item) => _normalizePath(item.path) == normalized,
  );
}

/// Finds the matching navigation item for a root or nested route.
AdminNavItem? adminNavFor(String location) {
  final normalized = _normalizePath(location);

  final matches = adminNavItems.where(
    (item) => adminIsActive(normalized, item.path),
  );

  if (matches.isEmpty) return null;

  // Prefer the most specific matching route.
  return matches.reduce(
    (a, b) => a.path.length >= b.path.length ? a : b,
  );
}

/// Returns the root route for the current admin section.
String adminParentRouteFor(String location) {
  return adminNavFor(location)?.path ?? '/admin/home';
}

String _normalizePath(String path) {
  final uri = Uri.tryParse(path);
  var result = uri?.path ?? path;

  if (result.length > 1 && result.endsWith('/')) {
    result = result.substring(0, result.length - 1);
  }

  return result;
}
