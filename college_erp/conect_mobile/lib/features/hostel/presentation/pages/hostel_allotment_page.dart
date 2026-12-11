import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelAllotmentPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const HostelAllotmentPage({super.key, this.collegeId});

  @override
  ConsumerState<HostelAllotmentPage> createState() => _HostelAllotmentPageState();
}

class _HostelAllotmentPageState extends ConsumerState<HostelAllotmentPage> {
  final _studentIdCtrl = TextEditingController();
  final _allotmentDateCtrl = TextEditingController();
  String _selectedHostelId = '';
  String _selectedRoomId = '';
  String _selectedBedId = '';
  List<Hostel> _hostels = [];
  List<HostelRoom> _rooms = [];
  List<HostelBed> _beds = [];
  bool _allotting = false;

  @override
  void dispose() {
    _studentIdCtrl.dispose();
    _allotmentDateCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHostels() async {
    try {
      await ref.read(hostelsProvider.notifier).load(
        overrideCollegeId: widget.collegeId,
      );
      final repo = ref.read(hostelRepositoryProvider);
      final list = await repo.listHostels(overrideCollegeId: widget.collegeId);
      if (mounted) setState(() => _hostels = list);
    } catch (_) {}
  }

  Future<void> _loadRooms(String hostelId) async {
    try {
      final repo = ref.read(hostelRepositoryProvider);
      final list = await repo.listRooms(hostelId, overrideCollegeId: widget.collegeId);
      if (mounted) setState(() => _rooms = list);
    } catch (_) {}
  }

  Future<void> _loadBeds(String roomId) async {
    try {
      final repo = ref.read(hostelRepositoryProvider);
      final list = await repo.listBeds(roomId, overrideCollegeId: widget.collegeId);
      if (mounted) setState(() => _beds = list.where((b) => !b.isOccupied).toList());
    } catch (_) {}
  }

  Future<void> _allot() async {
    if (_studentIdCtrl.text.isEmpty ||
        _selectedHostelId.isEmpty ||
        _selectedRoomId.isEmpty ||
        _selectedBedId.isEmpty ||
        _allotmentDateCtrl.text.isEmpty) {
      _snack('All fields required');
      return;
    }
    setState(() => _allotting = true);
    try {
      await ref.read(hostelAllotmentsProvider.notifier).allot(
        studentId: _studentIdCtrl.text.trim(),
        hostelId: _selectedHostelId,
        roomId: _selectedRoomId,
        bedId: _selectedBedId,
        allotmentDate: _allotmentDateCtrl.text.trim(),
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) {
        _studentIdCtrl.clear();
        _allotmentDateCtrl.clear();
        setState(() {
          _selectedHostelId = '';
          _selectedRoomId = '';
          _selectedBedId = '';
          _rooms = [];
          _beds = [];
        });
        _snack('Bed allotted');
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _allotting = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  void initState() {
    super.initState();
    _loadHostels();
  }

  @override
  Widget build(BuildContext context) {
    final allotmentsAsync = ref.watch(hostelAllotmentsProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.primaryGradient,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: const Text('Student Allotment',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    letterSpacing: 0.2)),
          ),
          SliverToBoxAdapter(child: _allotForm()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            sliver: allotmentsAsync.when(
              data: (allotments) => allotments.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: HEmptyState(
                        icon: Icons.bed_rounded,
                        title: 'No allotments yet',
                        message: 'Allot beds to students to get started',
                        action: null,
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.only(bottom: 100),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => _allotmentCard(allotments[i]),
                          childCount: allotments.length,
                        ),
                      ),
                    ),
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => ref.read(hostelAllotmentsProvider.notifier).load(
                    overrideCollegeId: widget.collegeId,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _allotForm() {
    return HPremiumCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HSectionHeader(
            title: 'Allot Bed to Student',
            subtitle: 'Assign a hostel bed to a student',
          ),
          const SizedBox(height: 16),
          HTextField(
            controller: _studentIdCtrl,
            label: 'Student ID',
            hint: 'e.g. STU2026001',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedHostelId.isEmpty ? null : _selectedHostelId,
            decoration: InputDecoration(
              labelText: 'Select Hostel',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            items: _hostels.map((h) => DropdownMenuItem(
              value: h.id,
              child: Text('${h.name} (${h.type == 'BOYS' ? 'Boys' : 'Girls'})'),
            )).toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _selectedHostelId = v;
                _selectedRoomId = '';
                _selectedBedId = '';
                _rooms = [];
                _beds = [];
              });
              _loadRooms(v);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedRoomId.isEmpty ? null : _selectedRoomId,
            decoration: InputDecoration(
              labelText: 'Select Room',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            items: _rooms.map((r) => DropdownMenuItem(
              value: r.id,
              child: Text('Room ${r.roomNumber} (${r.availableBeds}/${r.capacity} available)'),
            )).toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _selectedRoomId = v;
                _selectedBedId = '';
                _beds = [];
              });
              _loadBeds(v);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedBedId.isEmpty ? null : _selectedBedId,
            decoration: InputDecoration(
              labelText: 'Select Bed',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            items: _beds.map((b) => DropdownMenuItem(
              value: b.id,
              child: Text('Bed ${b.bedNumber}'),
            )).toList(),
            onChanged: (v) => setState(() => _selectedBedId = v ?? ''),
          ),
          const SizedBox(height: 12),
          HTextField(
            controller: _allotmentDateCtrl,
            label: 'Allotment Date',
            hint: 'YYYY-MM-DD',
          ),
          const SizedBox(height: 16),
          HPrimaryButton(
            text: 'Allot Bed',
            loading: _allotting,
            onPressed: _allot,
            icon: Icons.bed_rounded,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _allotmentCard(HostelAllotment a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HPremiumCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.purple.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.bed_rounded, color: AppColors.purple, size: 24),
              ),
              title: Text(a.studentName,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('${a.studentAdmissionNo}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      HChip(
                        label: a.hostelType == 'BOYS' ? 'Boys Hostel' : 'Girls Hostel',
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 10),
                      Text('${a.hostelName} > Room ${a.roomNumber} > Bed ${a.bedNumber}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Allotted: ${_formatDate(a.allotmentDate)}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
              trailing: a.isActive
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.exit_to_app_rounded, color: AppColors.danger, size: 20),
                          onPressed: () => _vacate(a.id),
                        ),
                        const Text('Vacate', style: TextStyle(fontSize: 10, color: AppColors.danger, fontWeight: FontWeight.w700)),
                      ],
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.textMuted.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text('Vacated', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _vacate(String allotmentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.exit_to_app_rounded, color: AppColors.danger, size: 24),
                ),
                const SizedBox(height: 16),
                const Text('Vacate Bed',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 12),
                const Text('Are you sure you want to vacate this bed?',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Vacate',
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(hostelAllotmentsProvider.notifier).vacate(
        allotmentId,
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) _snack('Bed vacated');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    }
  }

  String _formatDate(String dateStr) {
    try {
      final d = DateTime.parse(dateStr);
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return dateStr;
    }
  }
}
