import 'package:flutter_riverpod/flutter_riverpod.dart';

class ModuleConfig {
  final String key;
  final bool enabled;
  const ModuleConfig({required this.key, required this.enabled});
}

class AddInstitutionState {
  // Step 1: Basic Info
  final String name;
  final String code;
  final String type;
  final String board;
  final String? establishedYear;
  final String? logoBase64;
  final String description;
  final String website;
  final String? bannerBase64;

  // Step 2: Contact
  final String email;
  final String phone;
  final String altPhone;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String district;
  final String state;
  final String country;
  final String pincode;

  // Step 3: Admin
  final String adminName;
  final String adminEmail;
  final String adminUsername;
  final String adminPassword;

  // Step 4: Academic
  final String academicYear;
  final List<String> classesOffered;
  final List<String> sections;
  final String medium;
  final String? studentCapacity;
  final String? staffCapacity;
  final List<String> workingDays;
  final DateTime? sessionStartDate;
  final DateTime? sessionEndDate;

  // Step 5: Subscription
  final String subscriptionPlan;
  final DateTime? subscriptionStart;
  final DateTime? subscriptionEnd;
  final String status;
  final String? adminPhone;
  final String? adminAvatarUrl;

  // Step 6: Modules
  final Map<String, bool> modules;

  const AddInstitutionState({
    this.name = '',
    this.code = '',
    this.type = 'High School',
    this.board = '',
    this.establishedYear,
    this.logoBase64,
    this.description = '',
    this.website = '',
    this.email = '',
    this.phone = '',
    this.altPhone = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.country = 'India',
    this.pincode = '',
    this.adminName = '',
    this.adminEmail = '',
    this.adminUsername = '',
    this.adminPassword = '',
    this.academicYear = '2026-2027',
    this.classesOffered = const [],
    this.sections = const [],
    this.medium = 'English',
    this.studentCapacity,
    this.staffCapacity,
    this.workingDays = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
    this.sessionStartDate,
    this.sessionEndDate,
    this.subscriptionPlan = 'Basic',
    this.subscriptionStart,
    this.subscriptionEnd,
    this.status = 'PENDING',
    this.modules = const {},
    this.adminPhone,
    this.adminAvatarUrl,
    this.bannerBase64,
  });

  AddInstitutionState copyWith({
    String? name,
    String? code,
    String? type,
    String? board,
    String? establishedYear,
    String? logoBase64,
    String? description,
    String? website,
    String? email,
    String? phone,
    String? altPhone,
    String? addressLine1,
    String? addressLine2,
    String? city,
    String? district,
    String? state,
    String? country,
    String? pincode,
    String? adminName,
    String? adminEmail,
    String? adminUsername,
    String? adminPassword,
    String? academicYear,
    List<String>? classesOffered,
    List<String>? sections,
    String? medium,
    String? studentCapacity,
    String? staffCapacity,
    List<String>? workingDays,
    DateTime? sessionStartDate,
    DateTime? sessionEndDate,
    String? subscriptionPlan,
    DateTime? subscriptionStart,
    DateTime? subscriptionEnd,
    String? status,
    String? adminPhone,
    String? adminAvatarUrl,
    Map<String, bool>? modules,
    String? bannerBase64,
  }) {
    return AddInstitutionState(
      name: name ?? this.name,
      code: code ?? this.code,
      type: type ?? this.type,
      board: board ?? this.board,
      establishedYear: establishedYear ?? this.establishedYear,
      logoBase64: logoBase64 ?? this.logoBase64,
      description: description ?? this.description,
      website: website ?? this.website,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      altPhone: altPhone ?? this.altPhone,
      addressLine1: addressLine1 ?? this.addressLine1,
      addressLine2: addressLine2 ?? this.addressLine2,
      city: city ?? this.city,
      district: district ?? this.district,
      state: state ?? this.state,
      country: country ?? this.country,
      pincode: pincode ?? this.pincode,
      adminName: adminName ?? this.adminName,
      adminEmail: adminEmail ?? this.adminEmail,
      adminUsername: adminUsername ?? this.adminUsername,
      adminPassword: adminPassword ?? this.adminPassword,
      academicYear: academicYear ?? this.academicYear,
      classesOffered: classesOffered ?? this.classesOffered,
      sections: sections ?? this.sections,
      medium: medium ?? this.medium,
      studentCapacity: studentCapacity ?? this.studentCapacity,
      staffCapacity: staffCapacity ?? this.staffCapacity,
      workingDays: workingDays ?? this.workingDays,
      sessionStartDate: sessionStartDate ?? this.sessionStartDate,
      sessionEndDate: sessionEndDate ?? this.sessionEndDate,
      subscriptionPlan: subscriptionPlan ?? this.subscriptionPlan,
      subscriptionStart: subscriptionStart ?? this.subscriptionStart,
      subscriptionEnd: subscriptionEnd ?? this.subscriptionEnd,
      status: status ?? this.status,
      modules: modules ?? this.modules,
      adminPhone: adminPhone ?? this.adminPhone,
      adminAvatarUrl: adminAvatarUrl ?? this.adminAvatarUrl,
      bannerBase64: bannerBase64 ?? this.bannerBase64,
    );
  }
}

class AddInstitutionNotifier extends StateNotifier<AddInstitutionState> {
  AddInstitutionNotifier() : super(const AddInstitutionState());

  void update(AddInstitutionState Function(AddInstitutionState) fn) {
    state = fn(state);
  }

  void reset() {
    state = const AddInstitutionState();
  }
}

final addInstitutionProvider =
    StateNotifierProvider<AddInstitutionNotifier, AddInstitutionState>(
  (ref) => AddInstitutionNotifier(),
);
