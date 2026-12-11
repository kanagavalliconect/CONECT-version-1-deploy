import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/settings_models.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/models/settings_models.dart';
import '../../data/repositories/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository();
});

final institutionProfileProvider =
    FutureProvider.autoDispose<InstitutionProfileModel>((ref) async {
  return ref.watch(settingsRepositoryProvider).getInstitution();
});

class AdminUsersFilter {
  final String? search;
  final String? role;

  const AdminUsersFilter({this.search, this.role});

  AdminUsersFilter copyWith({
    String? search,
    String? role,
    bool clearSearch = false,
    bool clearRole = false,
  }) {
    return AdminUsersFilter(
      search: clearSearch ? null : (search ?? this.search),
      role: clearRole ? null : (role ?? this.role),
    );
  }
}

final adminUsersFilterProvider =
    StateProvider<AdminUsersFilter>((ref) => const AdminUsersFilter());

final adminUsersProvider =
    FutureProvider.autoDispose<List<AdminUserModel>>((ref) async {
  final f = ref.watch(adminUsersFilterProvider);
  return ref.watch(settingsRepositoryProvider).listUsers(
        search: f.search,
        role: f.role,
      );
});

final auditLogPageProvider = StateProvider<int>((ref) => 1);

final auditLogProvider =
    FutureProvider.autoDispose<AuditLogPageResult>((ref) async {
  final page = ref.watch(auditLogPageProvider);
  return ref.watch(settingsRepositoryProvider).auditLog(page: page);
});

final notificationPrefsProvider =
    FutureProvider.autoDispose<NotificationPreferencesModel>((ref) async {
  return ref.watch(settingsRepositoryProvider).getNotificationPreferences();
});
