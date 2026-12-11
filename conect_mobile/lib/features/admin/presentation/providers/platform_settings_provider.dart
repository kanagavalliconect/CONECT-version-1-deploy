import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

// ─── Model for Platform Settings ───
class PlatformSettingsModel {
  final String platformName;
  final String supportEmail;
  final String supportPhone;
  final bool maintenanceMode;

  PlatformSettingsModel({
    required this.platformName,
    required this.supportEmail,
    required this.supportPhone,
    required this.maintenanceMode,
  });

  factory PlatformSettingsModel.fromJson(Map<String, dynamic> json) {
    return PlatformSettingsModel(
      platformName: json['platformName'] ?? 'Conect',
      supportEmail: json['supportEmail'] ?? 'support@conect.com',
      supportPhone: json['supportPhone'] ?? '+91 0000000000',
      maintenanceMode: json['maintenanceMode'] ?? false,
    );
  }
}

// ─── Provider: Fetch & Update Settings ───
final platformSettingsProvider =
    FutureProvider<PlatformSettingsModel>((ref) async {
  final res = await DioClient.instance.client.get('/settings/platform');
  return PlatformSettingsModel.fromJson(res.data);
});
