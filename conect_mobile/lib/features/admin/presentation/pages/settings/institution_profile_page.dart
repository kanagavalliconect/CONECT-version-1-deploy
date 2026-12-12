import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/settings_provider.dart';

class InstitutionProfilePage extends ConsumerStatefulWidget {
  const InstitutionProfilePage({super.key});

  @override
  ConsumerState<InstitutionProfilePage> createState() =>
      _InstitutionProfilePageState();
}

class _InstitutionProfilePageState
    extends ConsumerState<InstitutionProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _type = TextEditingController();
  final _board = TextEditingController();
  final _establishedYear = TextEditingController();
  final _website = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _altPhone = TextEditingController();
  final _addressLine1 = TextEditingController();
  final _addressLine2 = TextEditingController();
  final _city = TextEditingController();
  final _district = TextEditingController();
  final _state = TextEditingController();
  final _country = TextEditingController();
  final _pincode = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _type,
      _board,
      _establishedYear,
      _website,
      _email,
      _phone,
      _altPhone,
      _addressLine1,
      _addressLine2,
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

  Future<void> _load() async {
    if (_loaded) return;
    final p = await ref.read(institutionProfileProvider.future);
    _name.text = p.name;
    _type.text = p.type;
    _board.text = p.board ?? '';
    _establishedYear.text = p.establishedYear?.toString() ?? '';
    _website.text = p.website ?? '';
    _email.text = p.email ?? '';
    _phone.text = p.phone ?? '';
    _altPhone.text = p.altPhone ?? '';
    _addressLine1.text = p.addressLine1 ?? '';
    _addressLine2.text = p.addressLine2 ?? '';
    _city.text = p.city ?? '';
    _district.text = p.district ?? '';
    _state.text = p.state ?? '';
    _country.text = p.country ?? '';
    _pincode.text = p.pincode ?? '';
    _loaded = true;
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).updateInstitution({
        'name': _name.text.trim(),
        'type': _type.text.trim(),
        'board': _board.text.trim(),
        'establishedYear': int.tryParse(_establishedYear.text),
        'website': _website.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'altPhone': _altPhone.text.trim(),
        'addressLine1': _addressLine1.text.trim(),
        'addressLine2': _addressLine2.text.trim(),
        'city': _city.text.trim(),
        'district': _district.text.trim(),
        'state': _state.text.trim(),
        'country': _country.text.trim(),
        'pincode': _pincode.text.trim(),
      });
      ref.invalidate(institutionProfileProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Institution profile updated âœ“')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(institutionProfileProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (p) {
          _load();
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (p.logoUrl != null && p.logoUrl!.isNotEmpty)
                  Center(
                    child: CircleAvatar(
                      radius: 40,
                      backgroundImage: NetworkImage(p.logoUrl!),
                    ),
                  ),
                const SizedBox(height: 12),
                Center(
                  child: Text(p.code,
                      style: TextStyle(
                          fontSize: 12,
                          color: t.textMuted,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 20),
                _field(t, _name, 'Institution Name', required: true),
                _field(t, _type, 'Type'),
                _field(t, _board, 'Board'),
                _field(t, _establishedYear, 'Established Year',
                    keyboard: TextInputType.number),
                _field(t, _website, 'Website'),
                _field(t, _email, 'Email',
                    keyboard: TextInputType.emailAddress),
                _field(t, _phone, 'Phone', keyboard: TextInputType.phone),
                _field(t, _altPhone, 'Alternate Phone',
                    keyboard: TextInputType.phone),
                const SizedBox(height: 12),
                Text('Address',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: t.textMuted,
                        letterSpacing: 0.5)),
                const SizedBox(height: 8),
                _field(t, _addressLine1, 'Address Line 1'),
                _field(t, _addressLine2, 'Address Line 2'),
                _field(t, _city, 'City'),
                _field(t, _district, 'District'),
                _field(t, _state, 'State'),
                _field(t, _country, 'Country'),
                _field(t, _pincode, 'Pincode', keyboard: TextInputType.number),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.textOnPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save),
                    label: Text(
                      _saving ? 'Saving...' : 'Save Institution Profile',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _field(
    ThemeTokens t,
    TextEditingController c,
    String label, {
    bool required = false,
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        style: TextStyle(color: t.textPrimary),
        validator: required
            ? (v) =>
                (v == null || v.trim().isEmpty) ? '$label is required' : null
            : null,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          labelStyle: TextStyle(color: t.textMuted),
          filled: true,
          fillColor: t.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.border, width: 1.2),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.border, width: 1.2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: t.primary, width: 1.8),
          ),
        ),
      ),
    );
  }
}
