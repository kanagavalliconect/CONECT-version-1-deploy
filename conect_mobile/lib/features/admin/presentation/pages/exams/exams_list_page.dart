
import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../providers/exams_provider.dart';
import '../../../data/models/exam_models.dart';

class ExamsListPage extends ConsumerStatefulWidget {
  const ExamsListPage({super.key});

  @override
  ConsumerState<ExamsListPage> createState() => _ExamsListPageState();
}

class _ExamsListPageState extends ConsumerState<ExamsListPage> {
  final TextEditingController _searchController = TextEditingController();

  String _selectedFilter = 'All';
  String _searchQuery = '';

  static Color get _primary => AppColors.primary;
  static Color get _background => AppColors.background;
  static const Color _border = Color(0xFFE5E7EB);
  static Color get _text => AppColors.textPrimary;
  static Color get _muted => AppColors.textMuted;
  static Color get _lightMaroon => AppColors.primary.withValues(alpha: 0.08);

  static const List<String> _filters = [
    'All',
    'Published',
    'Draft',
    'Upcoming',
    'Ongoing',
    'Completed',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(examsListProvider);
    await ref.read(examsListProvider.future);
  }

  String _examStatus(ExamModel exam) {
    final now = DateTime.now();

    if (!exam.published) return 'Draft';
    if (exam.endDate.isBefore(now)) return 'Completed';
    if (exam.startDate.isAfter(now)) return 'Upcoming';

    return 'Ongoing';
  }

  List<ExamModel> _filterExams(List<ExamModel> exams) {
    final query = _searchQuery.trim().toLowerCase();

    return exams.where((exam) {
      final matchesSearch =
          exam.name.toLowerCase().contains(query) ||
          exam.classLabel.toLowerCase().contains(query) ||
          exam.category.toLowerCase().contains(query);

      final matchesFilter = _selectedFilter == 'All' ||
          _examStatus(exam) == _selectedFilter;

      return matchesSearch && matchesFilter;
    }).toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Widget build(BuildContext context) {
    final examAsync = ref.watch(examsListProvider);

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: examAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: _primary),
          ),
          error: (error, stack) => _errorState(error.toString()),
          data: (exams) {
            final filteredExams = _filterExams(exams);

            final total = exams.length;
            final published = exams.where((e) => e.published).length;
            final drafts = exams.where((e) => !e.published).length;
            final completed =
                exams.where((e) => _examStatus(e) == 'Completed').length;
            final upcoming =
                exams.where((e) => _examStatus(e) == 'Upcoming').length;
            final ongoing =
                exams.where((e) => _examStatus(e) == 'Ongoing').length;

            return RefreshIndicator(
              color: _primary,
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                    sliver: SliverToBoxAdapter(
                      child: _buildHeader(),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverToBoxAdapter(
                      child: _buildOverview(total),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    sliver: SliverToBoxAdapter(
                      child: _buildStatistics(
                        total: total,
                        published: published,
                        drafts: drafts,
                        completed: completed,
                        upcoming: upcoming,
                        ongoing: ongoing,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                    sliver: SliverToBoxAdapter(
                      child: _buildSearchAndFilters(),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'All Examinations',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: _text,
                              ),
                            ),
                          ),
                          Text(
                            '${filteredExams.length} examinations',
                            style: TextStyle(
                              color: _muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (filteredExams.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _emptyState(),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 35),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _examCard(filteredExams[index]),
                            );
                          },
                          childCount: filteredExams.length,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await context.push('/admin/exams/create');
          if (result == true) {
            ref.invalidate(examsListProvider);
          }
        },
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Create Examination',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.school_outlined,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Examination Management',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Manage exams, marks and results',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(examsListProvider),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverview(int total) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Examination Overview',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _text,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'You have $total examinations registered in your institution.',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  'Plan  /  Conduct  /  Evaluate  /  Publish',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            height: 54,
            width: 54,
            decoration: BoxDecoration(
              color: _lightMaroon,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.assignment_outlined,
              size: 29,
              color: _primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistics({
    required int total,
    required int published,
    required int drafts,
    required int completed,
    required int upcoming,
    required int ongoing,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 950 ? 6 : width >= 580 ? 3 : 2;
        const spacing = 10.0;
        final cardWidth = (width - spacing * (columns - 1)) / columns;

        final items = [
          _StatData('Total Exams', total, Icons.assignment_outlined),
          _StatData('Published', published, Icons.verified_outlined),
          _StatData('Drafts', drafts, Icons.edit_note_outlined),
          _StatData('Completed', completed, Icons.task_alt_outlined),
          _StatData('Upcoming', upcoming, Icons.event_outlined),
          _StatData('Ongoing', ongoing, Icons.play_circle_outline),
        ];

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: cardWidth,
              child: _statCard(item),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _statCard(_StatData item) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: _lightMaroon,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(item.icon, color: _primary, size: 19),
          ),
          const SizedBox(height: 12),
          Text(
            '${item.value}',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: _text,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() => _searchQuery = value);
          },
          decoration: InputDecoration(
            hintText: 'Search examination, class or category',
            hintStyle: TextStyle(color: _muted, fontSize: 13),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: _primary,
              size: 21,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: Icon(Icons.close_rounded, color: _muted),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: _primary, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 13),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _filters.map((filter) {
              final selected = _selectedFilter == filter;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(filter),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) {
                    setState(() => _selectedFilter = filter);
                  },
                  backgroundColor: Colors.white,
                  selectedColor: _primary,
                  side: BorderSide(
                    color: selected ? _primary : _border,
                  ),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : _muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _examCard(ExamModel exam) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final status = _examStatus(exam);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/admin/exams/${exam.id}'),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    height: 40,
                    width: 40,
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.assignment_outlined,
                      color: _primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exam.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${exam.classLabel} • ${exam.category}',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _statusChip(status),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 15),
                child: Divider(height: 1, color: _border),
              ),
              Wrap(
                spacing: 20,
                runSpacing: 10,
                children: [
                  _infoItem(
                    Icons.calendar_today_outlined,
                    '${dateFormat.format(exam.startDate)} - ${dateFormat.format(exam.endDate)}',
                  ),
                  _infoItem(
                    Icons.grade_outlined,
                    'Maximum: ${exam.maxMarks}',
                  ),
                  _infoItem(
                    Icons.check_circle_outline,
                    'Pass: ${exam.passMarks}',
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'View examination details',
                      style: TextStyle(
                        color: _primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => context.push(
                      '/admin/exams/${exam.id}/analytics',
                    ),
                    icon: const Icon(Icons.analytics_outlined, size: 17),
                    label: const Text('Analytics'),
                    style: TextButton.styleFrom(
                      foregroundColor: _primary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: _muted,
                    size: 13,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    Color backgroundColor;
    Color foregroundColor;

    switch (status) {
      case 'Published':
        backgroundColor = const Color(0xFFEAF5ED);
        foregroundColor = const Color(0xFF267342);
        break;
      case 'Completed':
        backgroundColor = const Color(0xFFEAF0F8);
        foregroundColor = const Color(0xFF315B85);
        break;
      case 'Upcoming':
        backgroundColor = const Color(0xFFFFF4E5);
        foregroundColor = const Color(0xFF946000);
        break;
      case 'Ongoing':
        backgroundColor = _lightMaroon;
        foregroundColor = _primary;
        break;
      default:
        backgroundColor = const Color(0xFFF1F2F4);
        foregroundColor = _muted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: foregroundColor,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _infoItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: _muted),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: _muted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 65,
              width: 65,
              decoration: BoxDecoration(
                color: _lightMaroon,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.search_off_outlined,
                size: 34,
                color: _primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No examinations found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _text,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Try changing your search or selected filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _selectedFilter = 'All';
                });
              },
              child: Text(
                'Clear filters',
                style: TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 45,
              color: _muted,
            ),
            const SizedBox(height: 15),
            Text(
              'Unable to load examinations',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _muted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(examsListProvider),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatData {
  final String title;
  final int value;
  final IconData icon;

  const _StatData(this.title, this.value, this.icon);
}
