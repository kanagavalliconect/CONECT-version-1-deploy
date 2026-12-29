import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelBuildingsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const HostelBuildingsPage({super.key, this.collegeId});

  @override
  ConsumerState<HostelBuildingsPage> createState() => _HostelBuildingsPageState();
}

class _HostelBuildingsPageState extends ConsumerState<HostelBuildingsPage> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _wardenCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  String _selectedType = 'BOYS';
  bool _creating = false;

  // View-only state
  bool _showForm = false;
  String _query = '';
  String _filter = 'ALL';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _wardenCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_nameCtrl.text.isEmpty || _addressCtrl.text.isEmpty) {
      _snack('Name and address are required');
      return;
    }
    setState(() => _creating = true);
    try {
      await ref.read(hostelsProvider.notifier).create(
        name: _nameCtrl.text.trim(),
        type: _selectedType,
        address: _addressCtrl.text.trim(),
        wardenName: _wardenCtrl.text.trim().isEmpty ? null : _wardenCtrl.text.trim(),
        contactNo: _contactCtrl.text.trim().isEmpty ? null : _contactCtrl.text.trim(),
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) {
        _nameCtrl.clear();
        _addressCtrl.clear();
        _wardenCtrl.clear();
        _contactCtrl.clear();
        setState(() {
          _selectedType = 'BOYS';
          _showForm = false;
        });
        _snack('Hostel created');
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Widget _boxed(Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hostelsAsync = ref.watch(hostelsProvider);

    return PopScope(
      canPop: !_showForm,
      onPopInvoked: (didPop) {
        if (!didPop) setState(() => _showForm = false);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Scaffold(
            backgroundColor: AppColors.background,
            floatingActionButton: _showForm || !hostelsAsync.hasValue
                ? null
                : FloatingActionButton.extended(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    onPressed: () => setState(() => _showForm = true),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Hostel Building'),
                  ),
            body: Column(children: [
              _header(),
              Expanded(
                child: _showForm
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: _boxed(_addForm()),
                      )
                    : hostelsAsync.when(
                        loading: () => const Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primary)),
                        error: (e, _) => HErrorState(
                          message: e.toString().replaceAll('Exception: ', ''),
                          onRetry: () => ref
                              .read(hostelsProvider.notifier)
                              .load(overrideCollegeId: widget.collegeId),
                        ),
                        data: (hostels) => _list(hostels),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _list(List<Hostel> all) {
    final q = _query.trim().toLowerCase();
    final shown = all
        .where((h) =>
            (_filter == 'ALL' || h.isBoys == (_filter == 'BOYS')) &&
            (h.name.toLowerCase().contains(q) ||
                h.address.toLowerCase().contains(q)))
        .toList();
    final bottom = MediaQuery.of(context).padding.bottom;

    return Stack(children: [
      Positioned(left: 0, right: 0, bottom: 0, child: _bottomArt()),
      ListView(
        padding: EdgeInsets.fromLTRB(12, 8, 12, 96 + bottom),
        children: [
          _boxed(Column(children: [
            _overview(all),
            const SizedBox(height: 14),
            _searchRow(),
            const SizedBox(height: 10),
            Row(children: [
              _chip('All', 'ALL', Icons.grid_view_rounded),
              _chip('Boys', 'BOYS', Icons.male_rounded),
              _chip('Girls', 'GIRLS', Icons.female_rounded),
            ]),
            const SizedBox(height: 12),
          ])),
          if (all.isEmpty)
            HEmptyState(
              icon: Icons.apartment_rounded,
              title: 'No hostels yet',
              message: 'Create your first hostel building',
              action: HPrimaryButton(
                text: 'Create Hostel',
                onPressed: () => setState(() => _showForm = true),
                icon: Icons.add_rounded,
              ),
            )
          else if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No matching hostels')),
            ),
          for (final h in shown) _boxed(_hostelCard(h)),
        ],
      ),
    ]);
  }

  Text _t(String v, double size,
          [Color c = Colors.white, FontWeight w = FontWeight.w600]) =>
      Text(v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(double o) => Color.alphaBlend(
      AppColors.primary.withOpacity(o), AppColors.surface);

  Widget _header() {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 22),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Icon(Icons.apartment_rounded, size: 34, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t('Hostel Buildings', 18, Colors.white, FontWeight.w800),
                _t('Manage campus accommodation', 12),
              ],
            ),
          ),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white30),
            ),
            child: const Center(
              child: Badge(
                smallSize: 8,
                child: Icon(Icons.notifications_none_rounded,
                    size: 22, color: Colors.white),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _overview(List<Hostel> all) {
    final boys = all.where((h) => h.isBoys).length;
    Widget line() => Container(width: 1, height: 40, color: Colors.white38);
    Widget count(String label, int n, IconData icon) => SizedBox(
          width: 76,
          child: Column(children: [
            Icon(icon, size: 24, color: Colors.white),
            FittedBox(fit: BoxFit.scaleDown, child: _t(label, 11)),
            _t('$n', 18, Colors.white, FontWeight.w800),
          ]),
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(children: [
        Positioned(
          right: -8,
          top: -16,
          child: Icon(Icons.location_city_rounded,
              size: 104, color: Colors.white.withOpacity(.10)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 4, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Icon(Icons.apartment_rounded,
                  size: 44, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t('Buildings Overview', 14, Colors.white,
                        FontWeight.w800),
                    _t('Total Hostel Buildings', 11),
                    _t('${all.length}', 32, Colors.white, FontWeight.w800),
                  ],
                ),
              ),
            ),
            line(),
            count('Boys Hostels', boys, Icons.person_rounded),
            line(),
            count('Girls Hostels', all.length - boys, Icons.person_3_rounded),
          ]),
        ),
      ]),
    );
  }

  Widget _searchRow() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    );
    return Row(children: [
      Expanded(
        child: TextFormField(
          initialValue: _query,
          onChanged: (v) => setState(() => _query = v),
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search hostel building...',
            hintStyle:
                const TextStyle(fontSize: 13, color: AppColors.textMuted),
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            isDense: true,
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: border,
            enabledBorder: border,
          ),
        ),
      ),
      const SizedBox(width: 8),
      PopupMenuButton<String>(
        onSelected: (v) => setState(() => _filter = v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'ALL', child: Text('All')),
          PopupMenuItem(value: 'BOYS', child: Text('Boys')),
          PopupMenuItem(value: 'GIRLS', child: Text('Girls')),
        ],
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(children: [
            const Icon(Icons.filter_alt_rounded,
                size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            _t('Filter', 13, AppColors.primary, FontWeight.w800),
          ]),
        ),
      ),
    ]);
  }

  Widget _chip(String label, String value, IconData icon) {
    final on = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on ? AppColors.primary : _tint(.12),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => setState(() => _filter = value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(children: [
              Icon(icon,
                  size: 18, color: on ? Colors.white : AppColors.primary),
              const SizedBox(width: 6),
              _t(label, 13, on ? Colors.white : AppColors.textPrimary),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _hostelCard(Hostel h) {
    Widget info(IconData icon, String v) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(icon, size: 14, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(child: _t(v, 12, AppColors.textPrimary)),
          ]),
        );
    final phone = h.contactNo ?? '';
    final gender = h.isBoys ? Icons.male_rounded : Icons.female_rounded;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        elevation: 2,
        shadowColor: AppColors.primary.withOpacity(.25),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push(
              '/college/${widget.collegeId ?? ''}/hostel/${h.id}/rooms'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Container(
                width: 110,
                height: 96,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _tint(.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.surface,
                      child: Icon(Icons.apartment_rounded,
                          size: 32, color: AppColors.primary),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(gender, size: 13, color: Colors.white),
                      const SizedBox(width: 3),
                      _t(h.isBoys ? 'Boys' : 'Girls', 10),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t(h.name, 15, AppColors.primary, FontWeight.w800),
                    info(Icons.location_on_rounded, h.address),
                    if (h.wardenName != null)
                      info(Icons.person_rounded, '${h.wardenName} (Warden)'),
                    if (phone.isNotEmpty) info(Icons.call_rounded, phone),
                  ],
                ),
              ),
              CircleAvatar(
                radius: 15,
                backgroundColor: _tint(.14),
                child: const Icon(Icons.chevron_right_rounded,
                    size: 22, color: AppColors.primary),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _bottomArt() => IgnorePointer(
        child: ClipPath(
          clipper: _FooterClipper(),
          child: Container(
            height: 40 + MediaQuery.of(context).padding.bottom,
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
          ),
        ),
      );

  BoxDecoration _card() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(0.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Widget _addForm() {
    return Container(
      decoration: _card(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
            child: const Row(children: [
              Icon(Icons.add_home_work_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Text('Add Hostel Building',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                HTextField(
                  controller: _nameCtrl,
                  label: 'Hostel Name',
                  hint: 'e.g. Boys Hostel A',
                ),
                const SizedBox(height: 12),
                HTextField(
                  controller: _addressCtrl,
                  label: 'Address',
                  hint: 'e.g. North Campus',
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: HTextField(
                      controller: _wardenCtrl,
                      label: 'Warden Name',
                      hint: 'Optional',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: HTextField(
                      controller: _contactCtrl,
                      label: 'Contact No',
                      hint: 'Optional',
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _selectedType,
                  decoration: InputDecoration(
                    labelText: 'Hostel Type',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                    filled: true,
                    fillColor: AppColors.surfaceAlt,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'BOYS', child: Text('Boys')),
                    DropdownMenuItem(value: 'GIRLS', child: Text('Girls')),
                  ],
                  onChanged: (v) => setState(() => _selectedType = v!),
                ),
                const SizedBox(height: 16),
                HPrimaryButton(
                  text: 'Create Hostel',
                  loading: _creating,
                  onPressed: _create,
                  icon: Icons.add_rounded,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _FooterClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 8)
    ..cubicTo(s.width * .3, 44, s.width * .7, 40, s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}