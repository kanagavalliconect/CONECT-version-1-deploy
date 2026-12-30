import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../models/lesson_plan_model.dart';
import '../providers/lesson_plan_provider.dart';

class ParentLessonPlanPage extends ConsumerWidget {
  const ParentLessonPlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final collegeId = user?.collegeId ?? '';
    final role = user?.role ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Child's Lesson Plans"),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textWhite,
        elevation: 0,
        centerTitle: true,
      ),
      body: _PlanList( collegeId: collegeId, role: role, parentOf: user?.parentOf ?? ''),
    );
  }
}

class _PlanList extends StatefulWidget {
  final String collegeId;
  final String role;
  final String parentOf;
  const _PlanList({required this.collegeId, required this.role, required this.parentOf});

  @override
  State<_PlanList> createState() => _PlanListState();
}

class _PlanListState extends State<_PlanList> {
  String _search = '';
  final _searchCtrl = TextEditingController();
  bool _filtersSet = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(builder: (context, ref, child) {
      if (!_filtersSet) {
        _filtersSet = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(lessonPlanListProvider(widget.role).notifier).setFilters(
              collegeId: widget.collegeId,
              search: null,
              approvalStatus: 'APPROVED',
              page: 1,
              take: 20,
            );
          }
        });
      }
      final notifier = ref.read(lessonPlanListProvider(widget.role).notifier);
      final state = ref.watch(lessonPlanListProvider(widget.role));
      final items = _dedupe(state.items);

      return Column(
        children: [
          if (widget.parentOf.isNotEmpty)
            Container(
              color: AppColors.primary.withOpacity(0.08),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Viewing plans for: ${widget.parentOf}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary))),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search topic, subject, staff...',
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.primary)),
              ),
              onSubmitted: (v) {
                notifier.setFilters(collegeId: widget.collegeId, search: v.isEmpty ? null : v, approvalStatus: 'APPROVED', page: 1);
              },
            ),
          ),
          Expanded(
            child: state.isLoading && items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.error != null && items.isEmpty
                    ? Center(child: Text('Error: ${state.error}', style: const TextStyle(color: AppColors.danger)))
                    : items.isEmpty
                        ? const Center(child: Text('No published lesson plans available for your child.', style: TextStyle(color: AppColors.textMuted)))
                        : RefreshIndicator(
                            onRefresh: () => notifier.refresh(),
                            child: ListView.builder(
                              itemCount: items.length,
                              itemBuilder: (_, i) => _PlanRow(plan: items[i]),
                            ),
                          ),
          ),
        ],
      );
    });
  }

  List<LessonPlanModel> _dedupe(List<LessonPlanModel> items) {
    final seen = <String>{};
    return items.where((p) => seen.add(p.id)).toList();
  }
}

class _PlanRow extends StatelessWidget {
  final LessonPlanModel plan;
  const _PlanRow({required this.plan});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), boxShadow: [
        BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2)),
      ]),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        title: Text(plan.topic, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                _Pill(text: plan.subject?.name ?? '-', color: AppColors.primary.withOpacity(0.15), textColor: AppColors.primary),
                const SizedBox(width: 8),
                _Pill(text: plan.staff?.name ?? '-', color: AppColors.secondary.withOpacity(0.15), textColor: AppColors.textSecondary),
                const SizedBox(width: 8),
                _Pill(text: plan.batchDivision ?? '-', color: AppColors.success.withOpacity(0.15), textColor: AppColors.success),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Text('${DateFormat('MMM d').format(plan.plannedStartDate)} - ${DateFormat('MMM d, yyyy').format(plan.plannedEndDate)}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
            const SizedBox(height: 6),
            _StatusBadge(status: plan.approvalStatus),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.visibility, size: 18, color: AppColors.primary),
          onPressed: () => context.push('/college/${plan.collegeId}/lesson-plans/${plan.id}/detail'),
          constraints: const BoxConstraints(),
          visualDensity: VisualDensity.compact,
        ),
        onTap: () => context.push('/college/${plan.collegeId}/lesson-plans/${plan.id}/detail'),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;
  const _Pill({required this.text, required this.color, required this.textColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textColor)),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final LessonPlanApprovalStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.green.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
      child: const Text('Published', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.green)),
    );
  }
}


