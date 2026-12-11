import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';

final allJobsProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  // Super Admin fetches all jobs platform-wide.
  final res = await DioClient.instance.client.get('/careers');
  return res.data as List;
});

class SuperAdminCareersPage extends ConsumerStatefulWidget {
  const SuperAdminCareersPage({super.key});

  @override
  ConsumerState<SuperAdminCareersPage> createState() =>
      _SuperAdminCareersPageState();
}

class _SuperAdminCareersPageState extends ConsumerState<SuperAdminCareersPage> {
  final TextEditingController _searchController = TextEditingController();

  String _selectedFilter = 'All';
  bool _urgentOnly = false;

  int get _activeFilterCount =>
      (_selectedFilter == 'All' ? 0 : 1) + (_urgentOnly ? 1 : 0);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    setState(() {
      _selectedFilter = 'All';
      _urgentOnly = false;
    });
  }

  void _clearFilters() {
    setState(() {
      _selectedFilter = 'All';
      _urgentOnly = false;
      _searchController.clear();
    });
  }

  List<dynamic> _filterJobs(List<dynamic> jobs) {
    final query = _searchController.text.trim().toLowerCase();

    return jobs.where((job) {
      if (job is! Map) return false;

      final title = (job['title'] ?? '').toString();
      final schoolName = (job['schoolName'] ?? '').toString();
      final type = (job['type'] ?? '').toString();

      final searchableText = '$title $schoolName $type'.toLowerCase();

      final matchesSearch = query.isEmpty || searchableText.contains(query);

      final normalizedType = type.trim().toLowerCase();
      final matchesType = switch (_selectedFilter) {
        'Full-time' =>
          normalizedType == 'full time' || normalizedType == 'full-time',
        'Part-time' =>
          normalizedType == 'part time' || normalizedType == 'part-time',
        'Remote' => normalizedType == 'remote',
        _ => true,
      };
      final matchesUrgency = !_urgentOnly || job['urgent'] == true;

      return matchesSearch && matchesType && matchesUrgency;
    }).toList();
  }

  Future<void> _retry() async {
    ref.invalidate(allJobsProvider);
    await ref.read(allJobsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final asyncJobs = ref.watch(allJobsProvider);
    final tokens = ref.watch(themeTokensProvider);
    final themeColor = tokens.primary;

    return Scaffold(
      backgroundColor: tokens.background,
      body: asyncJobs.when(
        loading: () => _LoadingState(themeColor: themeColor),
        error: (error, stackTrace) => _ErrorState(
          themeColor: themeColor,
          onRetry: _retry,
        ),
        data: (jobs) {
          final filteredJobs = _filterJobs(jobs);

          return RefreshIndicator(
            color: themeColor,
            onRefresh: _retry,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(
                    left: _responsiveHorizontalPadding(
                      constraints.maxWidth,
                    ),
                    right: _responsiveHorizontalPadding(
                      constraints.maxWidth,
                    ),
                    top: 24,
                    bottom: 100,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 1320,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildPageIntro(
                            context,
                            constraints.maxWidth,
                            themeColor,
                          ),
                          const SizedBox(height: 24),
                          _buildSearchToolbar(
                            context,
                            themeColor,
                            tokens,
                            constraints.maxWidth,
                          ),
                          const SizedBox(height: 28),
                          _buildAvailablePositionsHeader(
                            themeColor,
                            filteredJobs.length,
                          ),
                          const SizedBox(height: 14),
                          if (filteredJobs.isEmpty)
                            _EmptyState(
                              themeColor: themeColor,
                              hasFilters:
                                  _searchController.text.trim().isNotEmpty ||
                                      _activeFilterCount > 0,
                              onClear: _clearFilters,
                              surfaceColor: tokens.surface,
                            )
                          else
                            _buildJobGrid(
                              context,
                              filteredJobs,
                              themeColor,
                              tokens.surface,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildPageIntro(
    BuildContext context,
    double width,
    Color themeColor,
  ) {
    final isMobile = width < 600;

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildIntroText(),
          const SizedBox(height: 16),
          _buildPostJobButton(themeColor),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: _buildIntroText(),
        ),
        const SizedBox(width: 24),
        _buildPostJobButton(themeColor),
      ],
    );
  }

  Widget _buildIntroText() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          'Careers',
          style: TextStyle(
            fontSize: 26,
            height: 1.15,
            fontWeight: FontWeight.w700,
            color: Color(0xFF18181B),
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: 7),
        Text(
          'Find opportunities across the platform.',
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w400,
            color: Color(0xFF71717A),
          ),
        ),
      ],
    );
  }

  Widget _buildPostJobButton(Color themeColor) {
    return SizedBox(
      height: 46,
      child: ElevatedButton.icon(
        onPressed: () => context.push('/admin/super/jobs/create'),
        style: ElevatedButton.styleFrom(
          backgroundColor: themeColor,
          foregroundColor: Colors.white,
          elevation: 1,
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(
          Icons.add_rounded,
          color: Colors.white,
          size: 20,
        ),
        label: const Text(
          'Post a Job',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchToolbar(
    BuildContext context,
    Color themeColor,
    ThemeTokens tokens,
    double width,
  ) {
    final button = SizedBox(
      height: 50,
      child: _activeFilterCount > 0
          ? FilledButton.icon(
              onPressed: () => _showFilters(context, themeColor, tokens),
              style: FilledButton.styleFrom(
                backgroundColor: themeColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.tune_outlined, size: 18),
              label: _filterButtonLabel(),
            )
          : OutlinedButton.icon(
              onPressed: () => _showFilters(context, themeColor, tokens),
              style: OutlinedButton.styleFrom(
                backgroundColor: tokens.surface,
                foregroundColor: themeColor,
                side: BorderSide(color: tokens.border),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(Icons.tune_outlined, size: 18, color: themeColor),
              label: _filterButtonLabel(),
            ),
    );

    if (width < 560) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSearchField(themeColor, tokens),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: button),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: _buildSearchField(themeColor, tokens)),
        const SizedBox(width: 12),
        button,
      ],
    );
  }

  Widget _filterButtonLabel() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Filters'),
        if (_activeFilterCount > 0) ...[
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$_activeFilterCount',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }

  void _showFilters(
    BuildContext context,
    Color themeColor,
    ThemeTokens tokens,
  ) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final panel = _CareerFiltersPanel(
      initialType: _selectedFilter,
      initialUrgentOnly: _urgentOnly,
      themeColor: themeColor,
      surfaceColor: tokens.surface,
      borderColor: tokens.border,
      onReset: _resetFilters,
      onApply: (type, urgentOnly) {
        setState(() {
          _selectedFilter = type;
          _urgentOnly = urgentOnly;
        });
      },
    );

    if (isMobile) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: tokens.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.9,
          child: panel,
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: tokens.surface,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: panel,
        ),
      ),
    );
  }

  Widget _buildSearchField(Color themeColor, ThemeTokens tokens) {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search jobs, companies, departments...',
        hintStyle: const TextStyle(
          color: Color(0xFF9CA3AF),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: Color(0xFF52525B),
          size: 22,
        ),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: Color(0xFF71717A),
                ),
              )
            : null,
        filled: true,
        fillColor: tokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(
            color: themeColor,
            width: 1.5,
          ),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
    );
  }

  Widget _buildAvailablePositionsHeader(
    Color themeColor,
    int count,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: Text(
            'Available positions',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF27272A),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: themeColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count ${count == 1 ? 'position' : 'positions'}',
            style: TextStyle(
              color: themeColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildJobGrid(
    BuildContext context,
    List<dynamic> jobs,
    Color themeColor,
    Color surfaceColor,
  ) {
    return Column(
      children: jobs
          .map(
            (job) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SizedBox(
                width: double.infinity,
                child: _JobCard(
                  job: job,
                  themeColor: themeColor,
                  surfaceColor: surfaceColor,
                  onTap: () => _showJobDetails(
                    context,
                    job,
                    themeColor,
                    surfaceColor,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  void _showJobDetails(
    BuildContext context,
    dynamic job,
    Color themeColor,
    Color surfaceColor,
  ) {
    final details = _JobDetailsView(
      job: job,
      themeColor: themeColor,
      surfaceColor: surfaceColor,
    );
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    if (isMobile) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: surfaceColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.9,
          child: details,
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: surfaceColor,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: details,
        ),
      ),
    );
  }

  double _responsiveHorizontalPadding(double width) {
    if (width < 600) return 16;
    if (width < 900) return 24;
    return 32;
  }
}

class _CareerFiltersPanel extends StatefulWidget {
  final String initialType;
  final bool initialUrgentOnly;
  final Color themeColor;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onReset;
  final void Function(String type, bool urgentOnly) onApply;

  const _CareerFiltersPanel({
    required this.initialType,
    required this.initialUrgentOnly,
    required this.themeColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.onReset,
    required this.onApply,
  });

  @override
  State<_CareerFiltersPanel> createState() => _CareerFiltersPanelState();
}

class _CareerFiltersPanelState extends State<_CareerFiltersPanel> {
  late String _jobType = widget.initialType;
  late bool _urgentOnly = widget.initialUrgentOnly;

  void _reset() {
    setState(() {
      _jobType = 'All';
      _urgentOnly = false;
    });
    widget.onReset();
  }

  void _apply() {
    widget.onApply(_jobType, _urgentOnly);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final activeFilters = (_jobType == 'All' ? 0 : 1) + (_urgentOnly ? 1 : 0);

    return Material(
      color: widget.surfaceColor,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Filters',
                          style: TextStyle(
                            color: const Color(0xFF27272A),
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: activeFilters == 0 ? null : _reset,
                        child: const Text('Reset'),
                      ),
                      IconButton(
                        tooltip: 'Close filters',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Divider(height: 1, color: widget.borderColor),
                  const SizedBox(height: 20),
                  const _FilterSectionTitle('Job type / work mode'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['All', 'Full-time', 'Part-time', 'Remote']
                        .map(
                          (type) => _CareerChoiceChip(
                            label: type,
                            selected: _jobType == type,
                            themeColor: widget.themeColor,
                            surfaceColor: widget.surfaceColor,
                            borderColor: widget.borderColor,
                            onTap: () => setState(() => _jobType = type),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 22),
                  const _FilterSectionTitle('Priority'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _CareerChoiceChip(
                        label: 'All',
                        selected: !_urgentOnly,
                        themeColor: widget.themeColor,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        onTap: () => setState(() => _urgentOnly = false),
                      ),
                      _CareerChoiceChip(
                        label: 'Urgent',
                        icon: Icons.bolt_outlined,
                        selected: _urgentOnly,
                        themeColor: widget.themeColor,
                        surfaceColor: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        onTap: () => setState(() => _urgentOnly = true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _apply,
                style: FilledButton.styleFrom(
                  backgroundColor: widget.themeColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSectionTitle extends StatelessWidget {
  final String title;

  const _FilterSectionTitle(this.title);

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          color: Color(0xFF3F3F46),
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      );
}

class _CareerChoiceChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final Color themeColor;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  const _CareerChoiceChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.themeColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : const Color(0xFF3F3F46);
    return Material(
      color: selected ? themeColor : surfaceColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? themeColor : borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: foreground),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _careerText(dynamic value) => value?.toString().trim() ?? '';

String _availableJobLocation(dynamic job) {
  final direct = _careerText(job['location']).isNotEmpty
      ? _careerText(job['location'])
      : _careerText(job['place']);
  if (direct.isNotEmpty) return direct;

  final school = job['school'];
  if (school is Map) {
    final city = _careerText(school['city']);
    if (city.isNotEmpty) return city;
    return _careerText(school['address']);
  }
  return '';
}

class _JobCard extends StatelessWidget {
  final dynamic job;
  final Color themeColor;
  final Color surfaceColor;
  final VoidCallback onTap;

  const _JobCard({
    required this.job,
    required this.themeColor,
    required this.surfaceColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final title = _careerText(job['title']).isEmpty
        ? 'Untitled position'
        : _careerText(job['title']);
    final schoolName = _careerText(job['schoolName']).isEmpty
        ? 'Institution not listed'
        : _careerText(job['schoolName']);
    final schoolCode = _careerText(job['schoolCode']);
    final location = _availableJobLocation(job);
    final type = _careerText(job['type']);
    final urgent = job['urgent'] == true;

    return Material(
      color: surfaceColor,
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE4E4E7)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: themeColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.work_outline_rounded,
                        color: themeColor, size: 23),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF18181B),
                            fontSize: 16,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.business_outlined,
                                size: 15, color: themeColor),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                [
                                  schoolName,
                                  if (location.isNotEmpty) location,
                                  if (schoolCode.isNotEmpty) schoolCode,
                                ].join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF71717A),
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.chevron_right_rounded, color: themeColor),
                ],
              ),
              const SizedBox(height: 15),
              const Divider(height: 1, color: Color(0xFFF0F0F1)),
              const SizedBox(height: 13),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  if (type.isNotEmpty)
                    _JobInfoChip(
                      icon: Icons.work_outline_rounded,
                      label: type,
                      color: const Color(0xFF52525B),
                      backgroundColor: const Color(0xFFF4F4F5),
                    ),
                  if (urgent)
                    _JobInfoChip(
                      icon: Icons.priority_high_rounded,
                      label: 'URGENT',
                      color: const Color(0xFF991B1B),
                      backgroundColor: const Color(0xFFFEF2F2),
                    ),
                  _JobInfoChip(
                    icon: Icons.info_outline_rounded,
                    label: 'View details',
                    color: themeColor,
                    backgroundColor: themeColor.withValues(alpha: 0.07),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JobDetailsView extends StatelessWidget {
  final dynamic job;
  final Color themeColor;
  final Color surfaceColor;

  const _JobDetailsView({
    required this.job,
    required this.themeColor,
    required this.surfaceColor,
  });

  @override
  Widget build(BuildContext context) {
    final title = _careerText(job['title']).isEmpty
        ? 'Untitled position'
        : _careerText(job['title']);
    final institution = _careerText(job['schoolName']).isEmpty
        ? 'Institution not listed'
        : _careerText(job['schoolName']);
    final schoolCode = _careerText(job['schoolCode']);
    final location = _availableJobLocation(job);
    final description = _careerText(job['description']);
    final salary = _careerText(job['salaryRange']);
    final experience = _careerText(job['experience']);
    final type = _careerText(job['type']);
    final posted = _careerText(job['createdAt']);
    final requirements = job['requirements'] is List
        ? (job['requirements'] as List)
            .map(_careerText)
            .where((item) => item.isNotEmpty)
            .toList()
        : <String>[];

    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Color(0xFF18181B),
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close details',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  if (job['urgent'] == true) ...[
                    const SizedBox(height: 8),
                    _JobInfoChip(
                      icon: Icons.priority_high_rounded,
                      label: 'URGENT HIRING',
                      color: const Color(0xFF991B1B),
                      backgroundColor: const Color(0xFFFEF2F2),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _JobDetailRow(
                    icon: Icons.school_outlined,
                    label: 'Institution',
                    value: institution,
                    themeColor: themeColor,
                  ),
                  if (schoolCode.isNotEmpty)
                    _JobDetailRow(
                      icon: Icons.badge_outlined,
                      label: 'Institution code',
                      value: schoolCode,
                      themeColor: themeColor,
                    ),
                  _JobDetailRow(
                    icon: Icons.location_on_outlined,
                    label: 'Location',
                    value: location.isEmpty
                        ? 'Not provided in job data'
                        : location,
                    themeColor: themeColor,
                  ),
                  if (type.isNotEmpty)
                    _JobDetailRow(
                      icon: Icons.work_outline_rounded,
                      label: 'Job type',
                      value: type,
                      themeColor: themeColor,
                    ),
                  if (experience.isNotEmpty)
                    _JobDetailRow(
                      icon: Icons.timeline_outlined,
                      label: 'Experience',
                      value: experience,
                      themeColor: themeColor,
                    ),
                  if (salary.isNotEmpty)
                    _JobDetailRow(
                      icon: Icons.payments_outlined,
                      label: 'Salary range',
                      value: salary,
                      themeColor: themeColor,
                    ),
                  if (posted.isNotEmpty)
                    _JobDetailRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Posted',
                      value: posted,
                      themeColor: themeColor,
                    ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const _JobDetailsSectionTitle('Description'),
                    const SizedBox(height: 7),
                    Text(
                      description,
                      style: const TextStyle(
                        color: Color(0xFF52525B),
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (requirements.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const _JobDetailsSectionTitle('Requirements'),
                    const SizedBox(height: 7),
                    ...requirements.map(
                      (requirement) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.circle, size: 7, color: themeColor),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                requirement,
                                style: const TextStyle(
                                  color: Color(0xFF52525B),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JobDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color themeColor;

  const _JobDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: themeColor, size: 19),
            const SizedBox(width: 11),
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF71717A),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF27272A),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
}

class _JobDetailsSectionTitle extends StatelessWidget {
  final String title;

  const _JobDetailsSectionTitle(this.title);

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          color: Color(0xFF27272A),
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      );
}

class _JobInfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color backgroundColor;

  const _JobInfoChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  final Color themeColor;

  const _LoadingState({
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: themeColor,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Loading opportunities...',
            style: TextStyle(
              color: Color(0xFF71717A),
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final Color themeColor;
  final Future<void> Function() onRetry;

  const _ErrorState({
    required this.themeColor,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: themeColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cloud_off_outlined,
                color: themeColor,
                size: 29,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Unable to load opportunities',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF27272A),
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Please try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF71717A),
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 42,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                style: ElevatedButton.styleFrom(
                  backgroundColor: themeColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                label: const Text(
                  'Retry',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final Color themeColor;
  final Color surfaceColor;
  final bool hasFilters;
  final VoidCallback onClear;

  const _EmptyState({
    required this.themeColor,
    required this.surfaceColor,
    required this.hasFilters,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 48,
      ),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE4E4E7),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: themeColor.withOpacity(0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.search_off_rounded,
              color: themeColor,
              size: 27,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'No opportunities found',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF27272A),
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            hasFilters
                ? 'Try changing your search or filters.'
                : 'There are no opportunities available right now.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF71717A),
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
          if (hasFilters) ...[
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: onClear,
              style: OutlinedButton.styleFrom(
                foregroundColor: themeColor,
                side: BorderSide(
                  color: themeColor,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text(
                'Clear filters',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
