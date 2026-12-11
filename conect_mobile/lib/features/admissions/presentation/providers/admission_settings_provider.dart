
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_settings_api.dart';
import '../../data/models/admission_setting_model.dart';
import '../../data/models/admission_seat_model.dart';

final admissionSettingsApiProvider =
    Provider<AdmissionSettingsApi>((ref) {
  return AdmissionSettingsApi();
});

final admissionSettingsProvider = FutureProvider.family<
    AdmissionSettingModel?, String>((ref, academicYear) async {
  final api = ref.watch(admissionSettingsApiProvider);

  return api.getSettings(academicYear);
});

final admissionSeatsProvider = FutureProvider.family<
    List<AdmissionSeatModel>, String>((ref, academicYear) async {
  final api = ref.watch(admissionSettingsApiProvider);

  return api.getSeats(academicYear);
});
