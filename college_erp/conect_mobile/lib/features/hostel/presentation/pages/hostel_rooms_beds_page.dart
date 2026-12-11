import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelRoomsBedsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final String hostelId;
  final String hostelName;
  const HostelRoomsBedsPage({
    super.key,
    this.collegeId,
    required this.hostelId,
    required this.hostelName,
  });

  @override
  ConsumerState<HostelRoomsBedsPage> createState() => _HostelRoomsBedsPageState();
}

class _HostelRoomsBedsPageState extends ConsumerState<HostelRoomsBedsPage> {
  final _roomNumCtrl = TextEditingController();
  final _floorCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  bool _creatingRoom = false;

  @override
  void dispose() {
    _roomNumCtrl.dispose();
    _floorCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    if (_roomNumCtrl.text.isEmpty || _floorCtrl.text.isEmpty || _capacityCtrl.text.isEmpty) {
      _snack('All fields required');
      return;
    }
    setState(() => _creatingRoom = true);
    try {
      await ref.read(hostelRoomsProvider(widget.hostelId).notifier).create(
        roomNumber: _roomNumCtrl.text.trim(),
        floor: int.tryParse(_floorCtrl.text.trim()) ?? 0,
        capacity: int.tryParse(_capacityCtrl.text.trim()) ?? 0,
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) {
        _roomNumCtrl.clear();
        _floorCtrl.clear();
        _capacityCtrl.clear();
        _snack('Room created');
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _creatingRoom = false);
    }
  }

  Future<void> _createBed(String roomId) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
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
                    color: AppColors.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add_rounded, color: AppColors.primary, size: 24),
                ),
                const SizedBox(height: 16),
                const Text('Add Bed',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 16),
                HTextField(
                  controller: controller,
                  label: 'Bed Number',
                  hint: 'e.g. 101A',
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context),
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Add',
                        onPressed: () => Navigator.pop(context, controller.text.trim()),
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
    if (result == null || result.isEmpty) return;
    try {
      await ref.read(hostelBedsProvider(roomId).notifier).create(
        bedNumber: result,
        overrideCollegeId: widget.collegeId,
      );
      _snack('Bed added');
    } catch (e) {
      _snack('Error: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final roomsAsync = ref.watch(hostelRoomsProvider(widget.hostelId));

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
            title: Text(widget.hostelName,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    letterSpacing: 0.2)),
          ),
          SliverToBoxAdapter(child: _addRoomForm()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            sliver: roomsAsync.when(
              data: (rooms) {
                if (rooms.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: HEmptyState(
                      icon: Icons.meeting_room_rounded,
                      title: 'No rooms yet',
                      message: 'Add your first room to get started',
                      action: HPrimaryButton(
                        text: 'Add Room',
                        onPressed: () {},
                        icon: Icons.add_rounded,
                      ),
                    ),
                  );
                }

                final totalRooms = rooms.length;
                final totalBeds = rooms.fold<int>(0, (sum, r) => sum + r.capacity);
                final occupiedBeds = rooms.fold<int>(0, (sum, r) => sum + r.occupiedBeds);

                return SliverToBoxAdapter(
                  child: Column(
                    children: [
                      HSectionHeader(
                        title: 'Rooms Overview',
                        subtitle: '$totalRooms rooms  |  $occupiedBeds/$totalBeds beds occupied',
                      ),
                      const SizedBox(height: 12),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 1.15,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemCount: 3,
                        itemBuilder: (ctx, i) {
                          return [
                            HStatCard(
                              title: 'Total Rooms',
                              value: totalRooms.toString(),
                              icon: Icons.meeting_room_rounded,
                              color: AppColors.accent,
                            ),
                            HStatCard(
                              title: 'Total Beds',
                              value: totalBeds.toString(),
                              icon: Icons.bed_rounded,
                              color: AppColors.purple,
                            ),
                            HStatCard(
                              title: 'Occupied',
                              value: occupiedBeds.toString(),
                              icon: Icons.house_rounded,
                              color: AppColors.danger,
                            ),
                          ][i];
                        },
                      ),
                      const SizedBox(height: 20),
                      HSectionHeader(
                        title: 'Rooms',
                        subtitle: 'Tap a room to manage its beds',
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                );
              },
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => ref.read(hostelRoomsProvider(widget.hostelId).notifier).load(
                    overrideCollegeId: widget.collegeId,
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 100),
            sliver: roomsAsync.when(
              data: (rooms) => rooms.isEmpty
                  ? const SliverFillRemaining(hasScrollBody: false, child: SizedBox.shrink())
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => _roomCard(rooms[i]),
                        childCount: rooms.length,
                      ),
                    ),
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Error: $e')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addRoomForm() {
    return HPremiumCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HSectionHeader(
            title: 'Add Room',
            subtitle: 'Create a new room in this hostel',
          ),
          const SizedBox(height: 16),
          HTextField(
            controller: _roomNumCtrl,
            label: 'Room Number',
            hint: 'e.g. 101',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: HTextField(
                  controller: _floorCtrl,
                  label: 'Floor',
                  hint: 'e.g. 1',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: HTextField(
                  controller: _capacityCtrl,
                  label: 'Capacity',
                  hint: 'e.g. 4',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          HPrimaryButton(
            text: 'Create Room',
            loading: _creatingRoom,
            onPressed: _createRoom,
            icon: Icons.add_rounded,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _roomCard(HostelRoom r) {
    final statusColor = hStatusColor(r.status);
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
                  color: AppColors.accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.meeting_room_rounded,
                    color: AppColors.accent, size: 24),
              ),
              title: Text('Room ${r.roomNumber}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      HChip(label: hStatusLabel(r.status), color: statusColor),
                      const SizedBox(width: 10),
                      const Icon(Icons.layers_rounded, size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text('Floor ${r.floor}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(width: 10),
                      const Icon(Icons.people_rounded, size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text('${r.occupiedBeds}/${r.capacity} beds',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    ],
                  ),
                ],
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                    onPressed: () {
                      context.push('/college/${widget.collegeId ?? ''}/hostel/${widget.hostelId}/room/${r.id}/beds');
                    },
                  ),
                  const SizedBox(height: 4),
                  IconButton(
                    icon: const Icon(Icons.add_rounded, color: AppColors.primary, size: 20),
                    onPressed: () => _createBed(r.id),
                  ),
                ],
              ),
            ),
            if (r.beds.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: r.beds.map((b) => _bedChip(b)).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bedChip(HostelBed b) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: b.isOccupied
            ? AppColors.danger.withOpacity(0.12)
            : AppColors.success.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: b.isOccupied ? AppColors.danger : AppColors.success,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(b.bedNumber,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: b.isOccupied ? AppColors.danger : AppColors.success)),
          if (b.studentName != null) ...[
            const SizedBox(width: 6),
            Text(b.studentName!,
                style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }
}
