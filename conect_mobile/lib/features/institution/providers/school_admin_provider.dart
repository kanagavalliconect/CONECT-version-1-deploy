import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../auth/presentation/providers/auth_provider.dart';

class SchoolAdminInfo {
  final String? adminName;
  final String? adminAvatarUrl;
  final String? adminEmail;
  final String? adminPhone;
  final String? schoolName;
  final String? schoolLogoUrl;
  const SchoolAdminInfo({
    this.adminName,
    this.adminAvatarUrl,
    this.adminEmail,
    this.adminPhone,
    this.schoolName,
    this.schoolLogoUrl,
  });
}

final schoolAdminProvider =
    FutureProvider.autoDispose.family<SchoolAdminInfo, String>(
  (ref, schoolId) async {
    final user = ref.watch(authProvider).user;
    if (user == null) return const SchoolAdminInfo();
    if (user.role != 'SUPER_ADMIN' && user.schoolId != schoolId) {
      return const SchoolAdminInfo();
    }
    try {
      final res = await DioClient.instance.client
          .get('/schools/$schoolId/admin-profile');
      final data = res.data as Map<String, dynamic>;
      final admin = (data['admin'] as Map<String, dynamic>?) ?? {};
      final inst = (data['institution'] as Map<String, dynamic>?) ?? {};
      return SchoolAdminInfo(
        adminName: admin['name']?.toString(),
        adminAvatarUrl: admin['avatarUrl']?.toString(),
        adminEmail: admin['email']?.toString(),
        adminPhone: admin['phone']?.toString(),
        schoolName: inst['name']?.toString(),
        schoolLogoUrl: inst['logoUrl']?.toString(),
      );
    } catch (_) {
      return const SchoolAdminInfo();
    }
  },
);
