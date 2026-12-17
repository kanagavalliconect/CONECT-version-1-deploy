import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/teacher_workspace.dart';
import '../providers/teacher_workspace_provider.dart';

/// Weekly timetable for the signed-in teacher, filtered to the classes they teach.
class TeacherTimetablePage extends ConsumerStatefulWidget {
  const TeacherTimetablePage({super.key});

  @override
  ConsumerState<TeacherTimetablePage> createState() =>
      _TeacherTimetablePageState();
}

class _TeacherTimetablePageState extends ConsumerState<TeacherTimetablePage> {
  late Future<List<TeacherClassSlot>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<TeacherClassSlot>> _load() async {
    final user = ref.read(authProvider).user;
    final staffId = user?.staffId;
    final collegeId = user?.collegeId;
    if (staffId == null || staffId.isEmpty || collegeId == null) {
      return [];
    }
    return ref
        .read(teacherWorkspaceProvider)
        .loadWeeklyClasses(staffId: staffId, collegeId: collegeId);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Timetable',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: FutureBuilder<List<TeacherClassSlot>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (snapshot.hasError) {
            return _emptyState('Could not load timetable', '${snapshot.error}');
          }
          final slots = snapshot.data ?? [];
          if (slots.isEmpty) {
            return _emptyState(
                'No classes scheduled',
                'Your timetable will appear here once classes are scheduled.');
          }

          final grouped = <String, List<TeacherClassSlot>>{};
          for (final s in slots) {
            grouped.putIfAbsent(s.entry.dayOfWeek, () => []).add(s);
          }
          final today = DayNames.todayShort();
          final orderedDays = [
            ...DayNames.short.where((d) => grouped.containsKey(d) && d != today),
            if (grouped.containsKey(today)) today,
          ];

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                for (final day in orderedDays)
                  _daySection(day, grouped[day]!, isToday: day == today),
              ],
            ),
          );
        },
        ),
      ),
    );
  }

  Widget _daySection(String day, List<TeacherClassSlot> slots,
      {required bool isToday}) {
    slots.sort((a, b) => a.entry.period.compareTo(b.entry.period));
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(DayNames.fullOf(day),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              const SizedBox(width: 8),
              if (isToday)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Today',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary)),
                ),
              const Spacer(),
              Text('${slots.length} period${slots.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          ...slots.map(_slotCard),
        ],
      ),
    );
  }

  Widget _slotCard(TeacherClassSlot slot) {
    final window = periodWindowLabel(slot.config, slot.entry.period);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: Text('P${slot.entry.period}',
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slot.entry.subjectName ??
                    slot.assignment.subjectName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(
                    '${slot.entry.subjectCode ?? slot.assignment.subjectCode} · ${slot.assignment.semesterName} · Year ${slot.assignment.yearOfStudy}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 13, color: AppColors.accent),
                    const SizedBox(width: 4),
                    Text(window,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent)),
                    if (slot.entry.room != null &&
                        slot.entry.room!.trim().isNotEmpty) ...[
                      const SizedBox(width: 12),
                      const Icon(Icons.room_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(slot.entry.room!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_month_rounded,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
              ],
            ),
          ),
        );
  }
}