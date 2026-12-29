import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../data/models/virtual_classroom_models.dart';
import '../providers/virtual_classroom_provider.dart';

const _navy = Color(0xFF0F172A);
const _canvas = Color(0xFFF5F7FB);
const _ink = Color(0xFF172033);
const _muted = Color(0xFF64748B);
const _line = Color(0xFFE2E8F0);
const _green = Color(0xFF16A34A);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFDC2626);

class VirtualClassroomPage extends ConsumerStatefulWidget {
  const VirtualClassroomPage({super.key});

  @override
  ConsumerState<VirtualClassroomPage> createState() =>
      _VirtualClassroomPageState();
}

class _VirtualClassroomPageState extends ConsumerState<VirtualClassroomPage> {
  bool _working = false;

  String get _role => ref.read(authProvider).user?.role.toUpperCase() ?? '';
  bool get _canSchedule =>
      const {'ADMIN', 'SUPER_ADMIN', 'TEACHER'}.contains(_role);

  Future<void> _refresh() async {
    ref.invalidate(virtualClassroomDashboardProvider);
    await ref.read(virtualClassroomDashboardProvider.future);
  }

  Future<void> _schedule(VirtualClassroomDashboard dashboard) async {
    final catalog = await ref.read(virtualClassroomCatalogProvider.future);
    if (!mounted) return;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ScheduleDialog(catalog: catalog, role: _role),
    );
    if (result == null) return;
    setState(() => _working = true);
    try {
      await ref.read(virtualClassroomRepositoryProvider).create(result);
      ref.invalidate(virtualClassroomDashboardProvider);
      if (mounted)
        _toast('Online class scheduled. Students and parents were notified.');
    } catch (error) {
      if (mounted) _toast(_message(error), error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _join(VirtualClassroomSession classroom) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final repository = ref.read(virtualClassroomRepositoryProvider);
      if (_role == 'TEACHER' && classroom.status == 'SCHEDULED') {
        await repository.start(classroom.id);
      }
      final credentials = await repository.join(classroom.id);
      if (!mounted) return;
      if (credentials['waiting'] == true) {
        context.push('/virtual-classroom/waiting/${classroom.id}', extra: {
          'title': classroom.title,
          'className': classroom.classLabel,
          'subjectName': classroom.subjectName,
        });
        return;
      }
      context.push('/virtual-classroom/live', extra: {
        ...credentials,
        'classroomId': classroom.id,
        'title': classroom.title,
        'className': classroom.classLabel,
        'subjectName': classroom.subjectName,
      });
    } catch (error) {
      if (mounted) _toast(_message(error), error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _waitingRoom(VirtualClassroomSession classroom) async {
    final repository = ref.read(virtualClassroomRepositoryProvider);
    List<Map<String, dynamic>> waiting = const [];
    try {
      waiting = await repository.waitingRoom(classroom.id);
    } catch (error) {
      if (mounted) _toast(_message(error), error: true);
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Container(
          height: MediaQuery.sizeOf(sheetContext).height * .55,
          decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(children: [
            const SizedBox(height: 16),
            const Text('Waiting room',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(height: 4),
            Text(
                '${waiting.length} student${waiting.length == 1 ? '' : 's'} waiting',
                style: const TextStyle(color: _muted)),
            const Divider(height: 24),
            Expanded(
              child: waiting.isEmpty
                  ? const Center(
                      child: Text('No students are waiting right now.',
                          style: TextStyle(color: _muted)))
                  : ListView.separated(
                      itemCount: waiting.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final row = waiting[index];
                        final user = row['user'] is Map
                            ? Map<String, dynamic>.from(row['user'] as Map)
                            : <String, dynamic>{};
                        final profile = user['studentProfile'] is Map
                            ? Map<String, dynamic>.from(
                                user['studentProfile'] as Map)
                            : <String, dynamic>{};
                        return ListTile(
                          leading: CircleAvatar(
                              backgroundColor: const Color(0xFFEAF1FF),
                              child: Text(
                                  (user['name']?.toString().isNotEmpty == true
                                          ? user['name'].toString()[0]
                                          : 'S')
                                      .toUpperCase(),
                                  style: const TextStyle(
                                      color: _navy,
                                      fontWeight: FontWeight.w800))),
                          title: Text(user['name']?.toString() ?? 'Student',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle:
                              Text('Roll no. ${profile['rollNo'] ?? '—'}'),
                          trailing: FilledButton(
                            onPressed: () async {
                              try {
                                await repository.admit(
                                    classroom.id, user['id'].toString());
                                if (sheetContext.mounted)
                                  Navigator.of(sheetContext).pop();
                                if (mounted)
                                  _toast('Student admitted to class.');
                              } catch (error) {
                                if (mounted)
                                  _toast(_message(error), error: true);
                              }
                            },
                            style: FilledButton.styleFrom(
                                backgroundColor: _navy,
                                foregroundColor: Colors.white),
                            child: const Text('Admit'),
                          ),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _reschedule(VirtualClassroomSession classroom) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: classroom.startsAt.isAfter(now)
          ? classroom.startsAt
          : now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(classroom.startsAt),
    );
    if (time == null || !mounted) return;
    try {
      await ref.read(virtualClassroomRepositoryProvider).reschedule(
            classroom.id,
            DateTime(date.year, date.month, date.day, time.hour, time.minute),
            classroom.durationMinutes,
          );
      ref.invalidate(virtualClassroomDashboardProvider);
      _toast('Class rescheduled and participants notified.');
    } catch (error) {
      _toast(_message(error), error: true);
    }
  }

  Future<void> _cancel(VirtualClassroomSession classroom) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this class?'),
        content: Text(
            '“${classroom.title}” will be cancelled and participants will be notified.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep class')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: _red),
              child: const Text('Cancel class')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(virtualClassroomRepositoryProvider).cancel(classroom.id);
      ref.invalidate(virtualClassroomDashboardProvider);
      _toast('Class cancelled and participants notified.');
    } catch (error) {
      _toast(_message(error), error: true);
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? _red : _navy,
      behavior: SnackBarBehavior.floating,
    ));
  }

  String _message(Object error) {
    try {
      final dynamic value = error;
      final data = value.response?.data;
      if (data is Map && data['message'] != null)
        return data['message'].toString();
    } catch (_) {}
    return 'Could not complete this action. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(virtualClassroomDashboardProvider);
    return Scaffold(
      backgroundColor: _canvas,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Virtual Classroom',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        leading: Builder(
            builder: (context) => IconButton(
                  tooltip: 'Open navigation menu',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded, color: Colors.white),
                )),
        actions: [
          const NotificationBell(iconColor: Colors.white, buttonColor: _navy),
          IconButton(
              tooltip: 'Refresh classes',
              onPressed: _working ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      body: state.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: _navy)),
        error: (error, _) =>
            _ErrorState(message: _message(error), onRetry: _refresh),
        data: (dashboard) => RefreshIndicator(
          onRefresh: _refresh,
          color: _navy,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            children: [
              _IntroCard(role: _role),
              const SizedBox(height: 16),
              _StatsGrid(counts: dashboard.counts),
              const SizedBox(height: 24),
              _SectionHeader(
                title: _role == 'PARENT'
                    ? "Child's online classes"
                    : _role == 'STUDENT'
                        ? "Today's online classes"
                        : 'Classroom schedule',
                action: _canSchedule
                    ? TextButton.icon(
                        onPressed: _working ? null : () => _schedule(dashboard),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Schedule'))
                    : null,
              ),
              if (_working)
                const LinearProgressIndicator(minHeight: 2, color: _navy),
              if (dashboard.classes.isEmpty)
                const _EmptyClasses()
              else
                ...dashboard.classes.map((classroom) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ClassCard(
                        classroom: classroom,
                        role: _role,
                        onJoin: () => _join(classroom),
                        onWaitingRoom: () => _waitingRoom(classroom),
                        onReschedule: () => _reschedule(classroom),
                        onCancel: () => _cancel(classroom),
                      ),
                    )),
              const SizedBox(height: 8),
              const _CapabilityNote(),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.role});
  final String role;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF172A4D), _navy]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(children: [
          Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.12),
                  borderRadius: BorderRadius.circular(15)),
              child: const Icon(Icons.video_camera_front_rounded,
                  color: Colors.white, size: 25)),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                    role == 'PARENT'
                        ? 'Stay close to every class'
                        : 'Learn together, in real time',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17)),
                const SizedBox(height: 4),
                const Text(
                    'Live classes, schedules and learning resources in one place.',
                    style: TextStyle(
                        color: Color(0xFFCDD7E8), fontSize: 12, height: 1.35)),
              ])),
        ]),
      );
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.counts});
  final Map<String, int> counts;
  @override
  Widget build(BuildContext context) {
    final items = [
      ('Live now', counts['live'] ?? 0, Icons.sensors_rounded, _red),
      (
        'Scheduled',
        counts['scheduled'] ?? 0,
        Icons.calendar_month_rounded,
        const Color(0xFF2563EB)
      ),
      ('Completed', counts['completed'] ?? 0, Icons.task_alt_rounded, _green),
      ('Today', counts['today'] ?? 0, Icons.today_rounded, _amber),
    ];
    return LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 12) / 2;
      return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: items
              .map((item) => SizedBox(
                    width: width,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(color: _line)),
                      child: Row(children: [
                        Container(
                            width: 39,
                            height: 39,
                            decoration: BoxDecoration(
                                color: item.$4.withOpacity(.1),
                                shape: BoxShape.circle),
                            child: Icon(item.$3, color: item.$4, size: 20)),
                        const SizedBox(width: 11),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('${item.$2}',
                                  style: const TextStyle(
                                      color: _ink,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800)),
                              Text(item.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: _muted, fontSize: 12))
                            ])),
                      ]),
                    ),
                  ))
              .toList());
    });
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      color: _ink, fontSize: 18, fontWeight: FontWeight.w800))),
          if (action != null) action!
        ]),
      );
}

class _ClassCard extends StatelessWidget {
  const _ClassCard(
      {required this.classroom,
      required this.role,
      required this.onJoin,
      required this.onWaitingRoom,
      required this.onReschedule,
      required this.onCancel});
  final VirtualClassroomSession classroom;
  final String role;
  final VoidCallback onJoin;
  final VoidCallback onWaitingRoom;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;
  @override
  Widget build(BuildContext context) {
    final live = classroom.status == 'LIVE';
    final canceled = classroom.status == 'CANCELLED';
    final color = live
        ? _red
        : classroom.status == 'COMPLETED'
            ? _green
            : classroom.status == 'CANCELLED'
                ? _muted
                : const Color(0xFF2563EB);
    final canJoin = role != 'PARENT' &&
        (live || (role == 'TEACHER' && classroom.status == 'SCHEDULED'));
    final manager =
        role == 'ADMIN' || role == 'SUPER_ADMIN' || role == 'TEACHER';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _line),
          boxShadow: const [
            BoxShadow(
                color: Color(0x080F172A), blurRadius: 14, offset: Offset(0, 5))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(classroom.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text('${classroom.subjectName} • ${classroom.classLabel}',
                    style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ])),
          const SizedBox(width: 10),
          _StatusBadge(label: classroom.status, color: color),
          if (manager && classroom.status == 'SCHEDULED')
            PopupMenuButton<String>(
              tooltip: 'Class actions',
              onSelected: (action) =>
                  action == 'reschedule' ? onReschedule() : onCancel(),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
                PopupMenuItem(value: 'cancel', child: Text('Cancel class')),
              ],
            ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 14, runSpacing: 8, children: [
          _Meta(
              icon: Icons.person_outline_rounded, text: classroom.teacherName),
          _Meta(
              icon: Icons.schedule_rounded,
              text:
                  DateFormat('EEE, d MMM • h:mm a').format(classroom.startsAt)),
          _Meta(
              icon: Icons.timelapse_rounded,
              text: '${classroom.durationMinutes} min'),
        ]),
        if (classroom.description?.isNotEmpty == true) ...[
          const SizedBox(height: 10),
          Text(classroom.description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(color: _muted, fontSize: 13, height: 1.35)),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
              child: Text('${classroom.attendanceCount} participants',
                  style: const TextStyle(color: _muted, fontSize: 12))),
          if (manager && live && classroom.waitingRoomEnabled)
            TextButton.icon(
                onPressed: onWaitingRoom,
                icon: const Icon(Icons.meeting_room_outlined, size: 17),
                label: const Text('Waiting room')),
          if (canJoin)
            FilledButton.icon(
              onPressed: canceled ? null : onJoin,
              icon: Icon(
                  live ? Icons.video_call_rounded : Icons.play_arrow_rounded,
                  size: 18),
              label: Text(live
                  ? (role == 'ADMIN' ? 'Monitor' : 'Join class')
                  : 'Start class'),
              style: FilledButton.styleFrom(
                  backgroundColor: live ? const Color(0xFF2563EB) : _navy,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 11)),
            ),
        ]),
      ]),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: color.withOpacity(.1),
            borderRadius: BorderRadius.circular(30)),
        child: Text(label.replaceAll('_', ' '),
            style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: .25)),
      );
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: _muted),
        const SizedBox(width: 5),
        Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 12)))
      ]);
}

class _EmptyClasses extends StatelessWidget {
  const _EmptyClasses();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(18)),
        child: const Column(children: [
          Icon(Icons.video_library_outlined, size: 40, color: _muted),
          SizedBox(height: 10),
          Text('No online classes yet',
              style: TextStyle(color: _ink, fontWeight: FontWeight.w800)),
          SizedBox(height: 4),
          Text('Scheduled classes will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 12))
        ]),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) => Center(
          child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded, color: _muted, size: 42),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center, style: const TextStyle(color: _ink)),
          const SizedBox(height: 14),
          FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(backgroundColor: _navy),
              child: const Text('Retry'))
        ]),
      ));
}

class _CapabilityNote extends StatelessWidget {
  const _CapabilityNote();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFFEFF5FF),
            borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.shield_outlined, size: 18, color: Color(0xFF2563EB)),
          const SizedBox(width: 9),
          Expanded(
              child: Text(
                  'Live audio and video use secure classroom tokens. Recording will appear after the school enables a recording service.',
                  style:
                      const TextStyle(color: _ink, fontSize: 11, height: 1.4))),
        ]),
      );
}

class _ScheduleDialog extends StatefulWidget {
  const _ScheduleDialog({required this.catalog, required this.role});
  final VirtualClassroomCatalog catalog;
  final String role;
  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  String? _classRoomId;
  String? _subjectId;
  String? _teacherId;
  DateTime? _startsAt;
  int _duration = 45;
  bool _waiting = true;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
        context: context,
        initialDate: _startsAt ?? now.add(const Duration(days: 1)),
        firstDate: now,
        lastDate: now.add(const Duration(days: 365)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(
            _startsAt ?? now.add(const Duration(hours: 1))));
    if (time == null || !mounted) return;
    setState(() => _startsAt =
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final assignments = widget.catalog.assignments;
    final classRooms = <String, Map<String, dynamic>>{};
    for (final row in assignments) {
      final id = row['classRoomId']?.toString();
      if (id != null)
        classRooms[id] = {
          'id': id,
          'name': row['className'],
          'section': row['section']
        };
    }
    final classAssignments = assignments
        .where((row) => row['classRoomId']?.toString() == _classRoomId)
        .toList();
    final subjects = <String, Map<String, dynamic>>{};
    for (final row in classAssignments) {
      final id = row['subjectId']?.toString();
      if (id != null) subjects[id] = {'id': id, 'name': row['subjectName']};
    }
    final subjectAssignments = classAssignments
        .where((row) => row['subjectId']?.toString() == _subjectId)
        .toList();
    final teachers = <String, Map<String, dynamic>>{};
    for (final row in subjectAssignments) {
      final id = row['teacherId']?.toString();
      if (id != null) teachers[id] = {'id': id, 'name': row['teacherName']};
    }
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: 540, maxHeight: screen.height * .9),
        child: Form(
          key: _formKey,
          child: ListView(
              padding: const EdgeInsets.all(22),
              shrinkWrap: true,
              children: [
                Row(children: [
                  const Expanded(
                      child: Text('Schedule an online class',
                          style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 20))),
                  IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: _muted))
                ]),
                const SizedBox(height: 14),
                TextFormField(
                    controller: _title,
                    decoration:
                        _decoration('Meeting title', Icons.title_rounded),
                    validator: (value) => value?.trim().isEmpty == true
                        ? 'Enter a meeting title.'
                        : null),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _classRoomId,
                  decoration:
                      _decoration('Class and section', Icons.groups_rounded),
                  items: classRooms.values
                      .map((row) => DropdownMenuItem(
                          value: row['id']?.toString(),
                          child: Text(
                              '${row['name'] ?? 'Class'} - ${row['section'] ?? ''}')))
                      .toList(),
                  onChanged: (value) => setState(() {
                    _classRoomId = value;
                    _subjectId = null;
                    _teacherId = null;
                  }),
                  validator: (value) =>
                      value == null ? 'Select a class and section.' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _subjectId,
                  decoration: _decoration('Subject', Icons.menu_book_rounded),
                  items: subjects.values
                      .map((row) => DropdownMenuItem(
                          value: row['id']?.toString(),
                          child: Text(row['name']?.toString() ?? 'Subject')))
                      .toList(),
                  onChanged: (value) => setState(() {
                    _subjectId = value;
                    _teacherId = null;
                  }),
                  validator: (value) =>
                      value == null ? 'Select a subject.' : null,
                ),
                if (widget.role == 'ADMIN' || widget.role == 'SUPER_ADMIN') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _teacherId,
                    decoration: _decoration(
                        'Assigned teacher', Icons.person_outline_rounded),
                    items: teachers.values
                        .map((row) => DropdownMenuItem(
                            value: row['id']?.toString(),
                            child: Text(row['name']?.toString() ?? 'Teacher')))
                        .toList(),
                    onChanged: (value) => setState(() => _teacherId = value),
                    validator: (value) =>
                        value == null ? 'Select a teacher.' : null,
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                    controller: _description,
                    minLines: 2,
                    maxLines: 4,
                    decoration: _decoration(
                        'Description (optional)', Icons.notes_rounded)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDateTime,
                  icon: const Icon(Icons.event_rounded),
                  label: Text(_startsAt == null
                      ? 'Choose date and time'
                      : DateFormat('EEE, d MMM y • h:mm a').format(_startsAt!)),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: _ink,
                      side: const BorderSide(color: _line),
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
                if (_startsAt == null)
                  const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Text('Choose when this class begins.',
                          style: TextStyle(color: _red, fontSize: 11))),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _duration,
                  decoration: _decoration('Duration', Icons.timelapse_rounded),
                  items: const [30, 45, 60, 90, 120]
                      .map((minutes) => DropdownMenuItem(
                          value: minutes, child: Text('$minutes minutes')))
                      .toList(),
                  onChanged: (value) => setState(() => _duration = value ?? 45),
                ),
                SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Waiting room',
                        style: TextStyle(
                            color: _ink, fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Teacher admits students before they join.',
                        style: TextStyle(color: _muted, fontSize: 12)),
                    value: _waiting,
                    activeColor: const Color(0xFF2563EB),
                    onChanged: (value) => setState(() => _waiting = value)),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    if (!_formKey.currentState!.validate() || _startsAt == null)
                      return;
                    Navigator.pop(context, {
                      'title': _title.text.trim(),
                      'description': _description.text.trim(),
                      'classRoomId': _classRoomId,
                      'subjectId': _subjectId,
                      if (widget.role == 'ADMIN' || widget.role == 'SUPER_ADMIN')
                        'teacherId': _teacherId,
                      'startsAt': _startsAt!.toUtc().toIso8601String(),
                      'durationMinutes': _duration,
                      'waitingRoomEnabled': _waiting,
                      'recordingEnabled': false,
                    });
                  },
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: const Text('Schedule class'),
                  style: FilledButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15)),
                ),
              ]),
        ),
      ),
    );
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 19),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
      );
}
