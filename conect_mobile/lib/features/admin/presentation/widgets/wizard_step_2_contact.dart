import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep2Contact extends ConsumerStatefulWidget {
  const WizardStep2Contact({super.key});
  @override
  ConsumerState<WizardStep2Contact> createState() => _WizardStep2ContactState();
}

class _WizardStep2ContactState extends ConsumerState<WizardStep2Contact> {
  late final _email = TextEditingController();
  late final _phone = TextEditingController();
  late final _altPhone = TextEditingController();
  late final _addr1 = TextEditingController();
  late final _addr2 = TextEditingController();
  late final _city = TextEditingController();
  late final _district = TextEditingController();
  late final _state = TextEditingController();
  late final _country = TextEditingController();
  late final _pincode = TextEditingController();

  static const _countries = ['India', 'USA', 'UK', 'UAE', 'Singapore'];

  @override
  void initState() {
    super.initState();
    final s = ref.read(addInstitutionProvider);
    _email.text = s.email;
    _phone.text = s.phone;
    _altPhone.text = s.altPhone;
    _addr1.text = s.addressLine1;
    _addr2.text = s.addressLine2;
    _city.text = s.city;
    _district.text = s.district;
    _state.text = s.state;
    _country.text = s.country;
    _pincode.text = s.pincode;
  }

  @override
  void dispose() {
    for (final c in [
      _email,
      _phone,
      _altPhone,
      _addr1,
      _addr2,
      _city,
      _district,
      _state,
      _country,
      _pincode,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _update(AddInstitutionState Function(AddInstitutionState) fn) {
    ref.read(addInstitutionProvider.notifier).update(fn);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(addInstitutionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WizardSectionTitle(
          title: 'Contact & Address',
          subtitle: 'How can parents and staff reach the school?',
        ),
        WizardField(
          controller: _email,
          label: 'Official Email',
          hint: 'admin@school.edu',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          onChanged: (v) => _update((s) => s.copyWith(email: v)),
        ),
        WizardField(
          controller: _phone,
          label: 'Primary Phone',
          hint: '+91 98765 43210',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          onChanged: (v) => _update((s) => s.copyWith(phone: v)),
        ),
        WizardField(
          controller: _altPhone,
          label: 'Alternate Phone',
          hint: 'Optional',
          icon: Icons.phone_iphone_rounded,
          keyboardType: TextInputType.phone,
          onChanged: (v) => _update((s) => s.copyWith(altPhone: v)),
        ),
        const SizedBox(height: 8),
        const WizardFieldLabel('Address'),
        const SizedBox(height: 8),
        WizardField(
          controller: _addr1,
          label: 'Address Line 1',
          hint: 'Street address',
          icon: Icons.home_outlined,
          onChanged: (v) => _update((s) => s.copyWith(addressLine1: v)),
        ),
        WizardField(
          controller: _addr2,
          label: 'Address Line 2',
          hint: 'Apartment, suite, etc. (optional)',
          icon: Icons.apartment_outlined,
          onChanged: (v) => _update((s) => s.copyWith(addressLine2: v)),
        ),
        Row(
          children: [
            Expanded(
              child: WizardField(
                controller: _city,
                label: 'City',
                hint: 'Mumbai',
                icon: Icons.location_city_outlined,
                onChanged: (v) => _update((s) => s.copyWith(city: v)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WizardField(
                controller: _district,
                label: 'District',
                hint: 'Optional',
                icon: Icons.map_outlined,
                onChanged: (v) => _update((s) => s.copyWith(district: v)),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: WizardField(
                controller: _state,
                label: 'State',
                hint: 'Maharashtra',
                icon: Icons.flag_outlined,
                onChanged: (v) => _update((s) => s.copyWith(state: v)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WizardField(
                controller: _pincode,
                label: 'Pincode',
                hint: '400001',
                icon: Icons.pin_drop_outlined,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onChanged: (v) => _update((s) => s.copyWith(pincode: v)),
              ),
            ),
          ],
        ),
        WizardDropdown(
          label: 'Country',
          value: s.country,
          items: _countries,
          icon: Icons.public_rounded,
          onChanged: (v) => _update((s) => s.copyWith(country: v!)),
        ),
      ],
    );
  }
}
