import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';

// ============================================================
// PROVIDER
// ============================================================

final allEventsProvider =
    FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final response = await DioClient.instance.client.get('/events');

  return response.data is List ? response.data as List : [];
});

// ============================================================
// MAIN PAGE
// ============================================================

class SuperAdminEventsPage extends ConsumerStatefulWidget {
  const SuperAdminEventsPage({super.key});

  @override
  ConsumerState<SuperAdminEventsPage> createState() =>
      _SuperAdminEventsPageState();
}

class _SuperAdminEventsPageState extends ConsumerState<SuperAdminEventsPage> {
  final TextEditingController _searchController = TextEditingController();

  String selectedCategory = 'All';
  String selectedDate = 'All';
  String selectedStatus = 'All';
  String selectedSort = 'Newest';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================================
  // DATE HELPERS
  // ==========================================================

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    try {
      return DateTime.parse(value.toString());
    } catch (_) {
      return null;
    }
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();

    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool _isThisWeek(DateTime date) {
    final now = DateTime.now();

    final monday = now.subtract(Duration(days: now.weekday - 1));

    final start = DateTime(
      monday.year,
      monday.month,
      monday.day,
    );

    final end = start.add(
      const Duration(days: 7),
    );

    return !date.isBefore(start) && date.isBefore(end);
  }

  bool _isThisMonth(DateTime date) {
    final now = DateTime.now();

    return date.year == now.year && date.month == now.month;
  }

  // ==========================================================
  // EVENT HELPERS
  // ==========================================================

  String _title(dynamic event) {
    return event['title']?.toString() ?? 'Untitled Event';
  }

  String _school(dynamic event) {
    return event['schoolName']?.toString() ?? 'Unknown Institution';
  }

  String _category(dynamic event) {
    final category = event['category']?.toString();

    if (category == null || category.isEmpty) {
      return 'Other';
    }

    return category;
  }

  String _status(dynamic event) {
    final apiStatus = event['status']?.toString();

    if (apiStatus != null && apiStatus.isNotEmpty) {
      return apiStatus;
    }

    final date = _parseDate(event['startAt']);

    if (date == null) {
      return 'Unknown';
    }

    if (date.isBefore(DateTime.now())) {
      return 'Completed';
    }

    return 'Upcoming';
  }

  // ==========================================================
  // FILTER EVENTS
  // ==========================================================

  List<dynamic> _filteredEvents(List<dynamic> events) {
    final search = _searchController.text.trim().toLowerCase();

    final filtered = events.where((event) {
      final title = _title(event).toLowerCase();

      final school = _school(event).toLowerCase();

      final category = _category(event).toLowerCase();

      final matchesSearch = search.isEmpty ||
          title.contains(search) ||
          school.contains(search) ||
          category.contains(search);

      final matchesCategory = selectedCategory == 'All' ||
          category == selectedCategory.toLowerCase();

      final date = _parseDate(event['startAt']);

      bool matchesDate = true;

      if (selectedDate != 'All' && date != null) {
        switch (selectedDate) {
          case 'Today':
            matchesDate = _isToday(date);
            break;

          case 'This Week':
            matchesDate = _isThisWeek(date);
            break;

          case 'This Month':
            matchesDate = _isThisMonth(date);
            break;
        }
      }

      final eventStatus = _status(event).toLowerCase();

      final matchesStatus = selectedStatus == 'All' ||
          eventStatus == selectedStatus.toLowerCase();

      return matchesSearch && matchesCategory && matchesDate && matchesStatus;
    }).toList();

    // SORT
    filtered.sort((a, b) {
      if (selectedSort == 'A-Z') {
        return _title(a).toLowerCase().compareTo(
              _title(b).toLowerCase(),
            );
      }

      final dateA = _parseDate(a['startAt']);

      final dateB = _parseDate(b['startAt']);

      if (dateA == null || dateB == null) {
        return 0;
      }

      if (selectedSort == 'Oldest') {
        return dateA.compareTo(dateB);
      }

      return dateB.compareTo(dateA);
    });

    return filtered;
  }

  // ==========================================================
  // RESET
  // ==========================================================

  void _clearFilters() {
    setState(() {
      selectedCategory = 'All';
      selectedDate = 'All';
      selectedStatus = 'All';
      selectedSort = 'Newest';
      _searchController.clear();
    });
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    final async = ref.watch(allEventsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F9),
      body: async.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) {
          return _ErrorView(
            onRetry: () {
              ref.invalidate(
                allEventsProvider,
              );
            },
          );
        },
        data: (events) {
          final filtered = _filteredEvents(events);

          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;

              if (width < 650) {
                return _buildMobile(
                  events,
                  filtered,
                );
              }

              if (width < 1050) {
                return _buildTablet(
                  events,
                  filtered,
                );
              }

              return _buildDesktop(
                events,
                filtered,
              );
            },
          );
        },
      ),
    );
  }

  // ==========================================================
  // MOBILE
  // ==========================================================

  Widget _buildMobile(
    List<dynamic> allEvents,
    List<dynamic> events,
  ) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              16,
              22,
              16,
              30,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMobileHeader(),
                  const SizedBox(height: 20),
                  _buildMobileStats(
                    allEvents,
                  ),
                  const SizedBox(height: 22),
                  _buildMobileSearch(),
                  const SizedBox(height: 24),
                  _buildSectionHeader(
                    events.length,
                  ),
                  const SizedBox(height: 12),
                  if (events.isEmpty)
                    _buildEmptyState()
                  else
                    ...events.map(
                      (event) => _buildMobileEventCard(
                        event,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // MOBILE HEADER
  // ==========================================================

  Widget _buildMobileHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Events',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF181818),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Manage events across institutions',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF777777),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 42,
          child: ElevatedButton(
            onPressed: () {
              context.push(
                '/admin/super/events/create',
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SuperAdminTheme.maroonPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.add_rounded,
                  size: 18,
                ),
                SizedBox(width: 4),
                Text(
                  'Create',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // MOBILE STATS
  // ==========================================================

  Widget _buildMobileStats(
    List<dynamic> events,
  ) {
    final now = DateTime.now();

    final upcoming = events.where((event) {
      final date = _parseDate(event['startAt']);

      return date != null && date.isAfter(now);
    }).length;

    final thisWeek = events.where((event) {
      final date = _parseDate(event['startAt']);

      return date != null && _isThisWeek(date);
    }).length;

    final institutions = events
        .map(
          (event) => _school(event),
        )
        .toSet()
        .length;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.65,
      children: [
        _MetricCard(
          value: events.length.toString(),
          label: 'Total Events',
          icon: Icons.event_note_rounded,
        ),
        _MetricCard(
          value: upcoming.toString(),
          label: 'Upcoming',
          icon: Icons.upcoming_rounded,
        ),
        _MetricCard(
          value: thisWeek.toString(),
          label: 'This Week',
          icon: Icons.date_range_rounded,
        ),
        _MetricCard(
          value: institutions.toString(),
          label: 'Institutions',
          icon: Icons.account_balance_rounded,
        ),
      ],
    );
  }

  // ==========================================================
  // MOBILE SEARCH
  // ==========================================================

  Widget _buildMobileSearch() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFE3E3E3),
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (_) {
                setState(() {});
              },
              decoration: const InputDecoration(
                border: InputBorder.none,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: Color(0xFF777777),
                ),
                hintText: 'Search events...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF999999),
                ),
                contentPadding: EdgeInsets.symmetric(
                  vertical: 15,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: SuperAdminTheme.maroonPrimary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            onPressed: _showFilterSheet,
            icon: const Icon(
              Icons.tune_rounded,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // SECTION HEADER
  // ==========================================================

  Widget _buildSectionHeader(
    int count,
  ) {
    return Row(
      children: [
        const Text(
          'Events',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF2E2E2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: SuperAdminTheme.maroonPrimary,
            ),
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: _showFilterSheet,
          child: const Text(
            'Filter',
            style: TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // MOBILE EVENT CARD
  // ==========================================================

  Widget _buildMobileEventCard(
    dynamic event,
  ) {
    final date = _parseDate(event['startAt']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE8E8E8),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            _showEventDetails(event);
          },
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _EventIcon(
                      category: _category(event),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title(event),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _school(event),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF777777),
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: Color(0xFF777777),
                      ),
                      onSelected: (value) {
                        if (value == 'view') {
                          _showEventDetails(
                            event,
                          );
                        }

                        if (value == 'delete') {
                          _showDeleteDialog(
                            event,
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'view',
                          child: Row(
                            children: [
                              Icon(
                                Icons.visibility_outlined,
                                size: 18,
                              ),
                              SizedBox(width: 10),
                              Text('View details'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 18,
                              ),
                              SizedBox(width: 10),
                              Text('Delete'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                const Divider(
                  height: 1,
                  color: Color(0xFFF0F0F0),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: SuperAdminTheme.maroonPrimary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        date == null
                            ? '--'
                            : DateFormat(
                                'dd MMM yyyy • hh:mm a',
                              ).format(date),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _CategoryBadge(
                      category: _category(event),
                    ),
                    const SizedBox(width: 6),
                    _StatusBadge(
                      status: _status(event),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // TABLET
  // ==========================================================

  Widget _buildTablet(
    List<dynamic> allEvents,
    List<dynamic> events,
  ) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDesktopHeader(),
                  const SizedBox(height: 24),
                  _buildTabletStats(
                    allEvents,
                  ),
                  const SizedBox(height: 24),
                  _buildDesktopSearch(),
                  const SizedBox(height: 20),
                  _buildDesktopFilters(),
                  const SizedBox(height: 24),
                  _buildSectionHeader(
                    events.length,
                  ),
                  const SizedBox(height: 12),
                  if (events.isEmpty)
                    _buildEmptyState()
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: events.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 1.75,
                      ),
                      itemBuilder: (_, index) {
                        return _buildTabletCard(
                          events[index],
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // TABLET CARD
  // ==========================================================

  Widget _buildTabletCard(
    dynamic event,
  ) {
    final date = _parseDate(event['startAt']);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          _showEventDetails(event);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: const Color(0xFFE7E7E7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _EventIcon(
                    category: _category(event),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      _title(event),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Color(0xFF999999),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                _school(event),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF777777),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    date == null
                        ? '--'
                        : DateFormat(
                            'dd MMM • hh:mm a',
                          ).format(date),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  _StatusBadge(
                    status: _status(event),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // DESKTOP
  // ==========================================================

  Widget _buildDesktop(
    List<dynamic> allEvents,
    List<dynamic> events,
  ) {
    return Row(
      children: [
        Expanded(
          child: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    34,
                    10,
                    34,
                    40,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDesktopHeader(),
                        const SizedBox(
                          height: 26,
                        ),
                        _buildDesktopStats(
                          allEvents,
                        ),
                        const SizedBox(
                          height: 26,
                        ),
                        _buildDesktopSearch(),
                        const SizedBox(
                          height: 16,
                        ),
                        _buildDesktopFilters(),
                        const SizedBox(
                          height: 26,
                        ),
                        _buildSectionHeader(
                          events.length,
                        ),
                        const SizedBox(
                          height: 12,
                        ),
                        if (events.isEmpty)
                          _buildEmptyState()
                        else
                          _buildDesktopTable(
                            events,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // DESKTOP HEADER
  // ==========================================================

  Widget _buildDesktopHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Events Management',
                style: TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Create, monitor and manage events across all institutions.',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF777777),
                ),
              ),
            ],
          ),
        ),
        ElevatedButton.icon(
          onPressed: () {
            context.push(
              '/admin/super/events/create',
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: SuperAdminTheme.maroonPrimary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 14,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(
            Icons.add_rounded,
          ),
          label: const Text(
            'Create Event',
            style: TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // DESKTOP STATS
  // ==========================================================

  Widget _buildDesktopStats(
    List<dynamic> events,
  ) {
    final now = DateTime.now();

    final upcoming = events.where((event) {
      final date = _parseDate(event['startAt']);

      return date != null && date.isAfter(now);
    }).length;

    final thisWeek = events.where((event) {
      final date = _parseDate(event['startAt']);

      return date != null && _isThisWeek(date);
    }).length;

    final institutions = events
        .map(
          (event) => _school(event),
        )
        .toSet()
        .length;

    final stats = [
      _MetricData(
        'Total Events',
        events.length.toString(),
        Icons.event_note_rounded,
      ),
      _MetricData(
        'Upcoming',
        upcoming.toString(),
        Icons.upcoming_rounded,
      ),
      _MetricData(
        'This Week',
        thisWeek.toString(),
        Icons.date_range_rounded,
      ),
      _MetricData(
        'Institutions',
        institutions.toString(),
        Icons.account_balance_rounded,
      ),
    ];

    return Row(
      children: stats.map((stat) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(
              right: 12,
            ),
            child: _DesktopMetricCard(
              data: stat,
            ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================================
  // TABLET STATS
  // ==========================================================

  Widget _buildTabletStats(
    List<dynamic> events,
  ) {
    final now = DateTime.now();

    final upcoming = events.where((event) {
      final date = _parseDate(event['startAt']);

      return date != null && date.isAfter(now);
    }).length;

    final thisWeek = events.where((event) {
      final date = _parseDate(event['startAt']);

      return date != null && _isThisWeek(date);
    }).length;

    final institutions = events
        .map(
          (event) => _school(event),
        )
        .toSet()
        .length;

    return GridView.count(
      crossAxisCount: 4,
      crossAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.9,
      children: [
        _DesktopMetricCard(
          data: _MetricData(
            'Total Events',
            events.length.toString(),
            Icons.event_note_rounded,
          ),
        ),
        _DesktopMetricCard(
          data: _MetricData(
            'Upcoming',
            upcoming.toString(),
            Icons.upcoming_rounded,
          ),
        ),
        _DesktopMetricCard(
          data: _MetricData(
            'This Week',
            thisWeek.toString(),
            Icons.date_range_rounded,
          ),
        ),
        _DesktopMetricCard(
          data: _MetricData(
            'Institutions',
            institutions.toString(),
            Icons.account_balance_rounded,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // SEARCH
  // ==========================================================

  Widget _buildDesktopSearch() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFE2E2E2),
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (_) {
                setState(() {});
              },
              decoration: const InputDecoration(
                border: InputBorder.none,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: Color(0xFF777777),
                ),
                hintText: 'Search events, institutions, categories...',
                contentPadding: EdgeInsets.symmetric(
                  vertical: 16,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFE2E2E2),
            ),
          ),
          child: PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                selectedSort = value;
              });
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'Newest',
                child: Text('Newest first'),
              ),
              PopupMenuItem(
                value: 'Oldest',
                child: Text('Oldest first'),
              ),
              PopupMenuItem(
                value: 'A-Z',
                child: Text('Name A-Z'),
              ),
            ],
            child: const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 18,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.swap_vert_rounded,
                    size: 20,
                  ),
                  SizedBox(width: 7),
                  Text(
                    'Sort',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // FILTERS
  // ==========================================================

  Widget _buildDesktopFilters() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE7E7E7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.tune_rounded,
                size: 19,
              ),
              const SizedBox(width: 8),
              const Text(
                'Filters',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _clearFilters,
                child: const Text(
                  'Clear all',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 22,
            runSpacing: 16,
            children: [
              _FilterGroup(
                label: 'Category',
                values: const [
                  'All',
                  'Academic',
                  'Sports',
                  'Cultural',
                  'Tech',
                  'Workshop',
                ],
                selected: selectedCategory,
                onChanged: (value) {
                  setState(() {
                    selectedCategory = value;
                  });
                },
              ),
              _FilterGroup(
                label: 'Date',
                values: const [
                  'All',
                  'Today',
                  'This Week',
                  'This Month',
                ],
                selected: selectedDate,
                onChanged: (value) {
                  setState(() {
                    selectedDate = value;
                  });
                },
              ),
              _FilterGroup(
                label: 'Status',
                values: const [
                  'All',
                  'Upcoming',
                  'Completed',
                  'Draft',
                ],
                selected: selectedStatus,
                onChanged: (value) {
                  setState(() {
                    selectedStatus = value;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // DESKTOP TABLE
  // ==========================================================

  Widget _buildDesktopTable(
    List<dynamic> events,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFFE5E5E5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 35,
          horizontalMargin: 22,
          headingRowHeight: 52,
          dataRowMinHeight: 70,
          dataRowMaxHeight: 78,
          headingTextStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Color(0xFF777777),
          ),
          columns: const [
            DataColumn(
              label: Text('EVENT'),
            ),
            DataColumn(
              label: Text('INSTITUTION'),
            ),
            DataColumn(
              label: Text('CATEGORY'),
            ),
            DataColumn(
              label: Text('DATE & TIME'),
            ),
            DataColumn(
              label: Text('STATUS'),
            ),
            DataColumn(
              label: Text('ACTION'),
            ),
          ],
          rows: events.map((event) {
            final date = _parseDate(
              event['startAt'],
            );

            return DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: 210,
                    child: Row(
                      children: [
                        _EventIcon(
                          category: _category(event),
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        Expanded(
                          child: Text(
                            _title(event),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: 170,
                    child: Text(
                      _school(event),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF555555),
                      ),
                    ),
                  ),
                ),
                DataCell(
                  _CategoryBadge(
                    category: _category(event),
                  ),
                ),
                DataCell(
                  date == null
                      ? const Text('--')
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat(
                                'dd MMM yyyy',
                              ).format(date),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(
                              height: 3,
                            ),
                            Text(
                              DateFormat(
                                'hh:mm a',
                              ).format(date),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF888888),
                              ),
                            ),
                          ],
                        ),
                ),
                DataCell(
                  _StatusBadge(
                    status: _status(event),
                  ),
                ),
                DataCell(
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      size: 20,
                    ),
                    onSelected: (value) {
                      if (value == 'view') {
                        _showEventDetails(
                          event,
                        );
                      }

                      if (value == 'delete') {
                        _showDeleteDialog(
                          event,
                        );
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'view',
                        child: Text('View details'),
                      ),
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit event'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete event'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================================
  // EMPTY STATE
  // ==========================================================

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 65,
        horizontal: 25,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE7E7E7),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: const Color(0xFFF7E9E9),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.event_busy_rounded,
              size: 34,
              color: SuperAdminTheme.maroonPrimary,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'No events found',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'There are no events matching your current filters.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF777777),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () {
              if (selectedCategory != 'All' ||
                  selectedDate != 'All' ||
                  selectedStatus != 'All' ||
                  _searchController.text.isNotEmpty) {
                _clearFilters();
              } else {
                context.push(
                  '/admin/super/events/create',
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SuperAdminTheme.maroonPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            icon: Icon(
              selectedCategory != 'All' ||
                      selectedDate != 'All' ||
                      selectedStatus != 'All' ||
                      _searchController.text.isNotEmpty
                  ? Icons.refresh_rounded
                  : Icons.add_rounded,
            ),
            label: Text(
              selectedCategory != 'All' ||
                      selectedDate != 'All' ||
                      selectedStatus != 'All' ||
                      _searchController.text.isNotEmpty
                  ? 'Clear Filters'
                  : 'Create Event',
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // FILTER BOTTOM SHEET
  // ==========================================================

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(
                20,
                12,
                20,
                25,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD5D5D5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Text(
                            'Filter Events',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              _clearFilters();

                              setSheetState(
                                () {},
                              );
                            },
                            child: const Text(
                              'Clear all',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _BottomFilterSection(
                        title: 'Category',
                        values: const [
                          'All',
                          'Academic',
                          'Sports',
                          'Cultural',
                          'Tech',
                          'Workshop',
                        ],
                        selected: selectedCategory,
                        onSelected: (value) {
                          setState(() {
                            selectedCategory = value;
                          });

                          setSheetState(
                            () {},
                          );
                        },
                      ),
                      const SizedBox(height: 22),
                      _BottomFilterSection(
                        title: 'Date',
                        values: const [
                          'All',
                          'Today',
                          'This Week',
                          'This Month',
                        ],
                        selected: selectedDate,
                        onSelected: (value) {
                          setState(() {
                            selectedDate = value;
                          });

                          setSheetState(
                            () {},
                          );
                        },
                      ),
                      const SizedBox(height: 22),
                      _BottomFilterSection(
                        title: 'Status',
                        values: const [
                          'All',
                          'Upcoming',
                          'Completed',
                          'Draft',
                        ],
                        selected: selectedStatus,
                        onSelected: (value) {
                          setState(() {
                            selectedStatus = value;
                          });

                          setSheetState(
                            () {},
                          );
                        },
                      ),
                      const SizedBox(height: 25),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(
                              sheetContext,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SuperAdminTheme.maroonPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                11,
                              ),
                            ),
                          ),
                          child: const Text(
                            'Apply Filters',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================================
  // EVENT DETAILS
  // ==========================================================

  void _showEventDetails(
    dynamic event,
  ) {
    final date = _parseDate(event['startAt']);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          padding: const EdgeInsets.fromLTRB(
            22,
            12,
            22,
            30,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5D5D5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    _EventIcon(
                      category: _category(event),
                      size: 52,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Text(
                        _title(event),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _DetailItem(
                  icon: Icons.account_balance_outlined,
                  title: 'Institution',
                  value: _school(event),
                ),
                _DetailItem(
                  icon: Icons.category_outlined,
                  title: 'Category',
                  value: _category(event),
                ),
                _DetailItem(
                  icon: Icons.calendar_today_outlined,
                  title: 'Date',
                  value: date == null
                      ? '--'
                      : DateFormat(
                          'dd MMMM yyyy',
                        ).format(date),
                ),
                _DetailItem(
                  icon: Icons.access_time_rounded,
                  title: 'Time',
                  value: date == null
                      ? '--'
                      : DateFormat(
                          'hh:mm a',
                        ).format(date),
                ),
                _DetailItem(
                  icon: Icons.info_outline_rounded,
                  title: 'Status',
                  value: _status(event),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // DELETE DIALOG
  // ==========================================================

  void _showDeleteDialog(
    dynamic event,
  ) {
    showDialog(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text(
            'Delete Event?',
          ),
          content: Text(
            'Are you sure you want to delete "${_title(event)}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);

                // Add your DELETE API here.
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }
}

// ============================================================
// METRIC DATA
// ============================================================

class _MetricData {
  final String title;
  final String value;
  final IconData icon;

  const _MetricData(
    this.title,
    this.value,
    this.icon,
  );
}

// ============================================================
// MOBILE METRIC CARD
// ============================================================

class _MetricCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _MetricCard({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE7E7E7),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFF7EAEA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 19,
              color: SuperAdminTheme.maroonPrimary,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF777777),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DESKTOP METRIC CARD
// ============================================================

class _DesktopMetricCard extends StatelessWidget {
  final _MetricData data;

  const _DesktopMetricCard({
    required this.data,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE6E6E6),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: const Color(0xFFF7E9E9),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              data.icon,
              color: SuperAdminTheme.maroonPrimary,
            ),
          ),
          const SizedBox(width: 13),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                data.value,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                data.title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF777777),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================
// EVENT ICON
// ============================================================

class _EventIcon extends StatelessWidget {
  final String category;
  final double size;

  const _EventIcon({
    required this.category,
    this.size = 44,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    IconData icon = Icons.event_rounded;

    final categoryLower = category.toLowerCase();

    if (categoryLower.contains('sport')) {
      icon = Icons.sports_soccer_rounded;
    } else if (categoryLower.contains('tech')) {
      icon = Icons.computer_rounded;
    } else if (categoryLower.contains('cultural')) {
      icon = Icons.music_note_rounded;
    } else if (categoryLower.contains('academic')) {
      icon = Icons.school_rounded;
    } else if (categoryLower.contains('workshop')) {
      icon = Icons.handyman_rounded;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF7E9E9),
        borderRadius: BorderRadius.circular(
          size * .25,
        ),
      ),
      child: Icon(
        icon,
        size: size * .45,
        color: SuperAdminTheme.maroonPrimary,
      ),
    );
  }
}

// ============================================================
// CATEGORY BADGE
// ============================================================

class _CategoryBadge extends StatelessWidget {
  final String category;

  const _CategoryBadge({
    required this.category,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F3F3),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        category,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Color(0xFF555555),
        ),
      ),
    );
  }
}

// ============================================================
// STATUS BADGE
// ============================================================

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({
    required this.status,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    final lower = status.toLowerCase();

    Color background;
    Color foreground;

    if (lower == 'upcoming') {
      background = const Color(0xFFE7F6ED);

      foreground = const Color(0xFF247A47);
    } else if (lower == 'completed') {
      background = const Color(0xFFF0F0F0);

      foreground = const Color(0xFF666666);
    } else {
      background = const Color(0xFFFFF1D7);

      foreground = const Color(0xFF996300);
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// FILTER GROUP
// ============================================================

class _FilterGroup extends StatelessWidget {
  final String label;
  final List<String> values;
  final String selected;
  final ValueChanged<String> onChanged;

  const _FilterGroup({
    required this.label,
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF666666),
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: values.map((value) {
            final active = value == selected;

            return InkWell(
              onTap: () => onChanged(value),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(
                  milliseconds: 150,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: active ? SuperAdminTheme.maroonPrimary : Colors.white,
                  borderRadius: BorderRadius.circular(
                    20,
                  ),
                  border: Border.all(
                    color: active
                        ? SuperAdminTheme.maroonPrimary
                        : const Color(
                            0xFFD8D8D8,
                          ),
                  ),
                ),
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active
                        ? Colors.white
                        : const Color(
                            0xFF444444,
                          ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ============================================================
// BOTTOM SHEET FILTER
// ============================================================

class _BottomFilterSection extends StatelessWidget {
  final String title;
  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelected;

  const _BottomFilterSection({
    required this.title,
    required this.values,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: values.map((value) {
            final active = selected == value;

            return InkWell(
              onTap: () => onSelected(value),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: active ? SuperAdminTheme.maroonPrimary : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active
                        ? SuperAdminTheme.maroonPrimary
                        : const Color(
                            0xFFD7D7D7,
                          ),
                  ),
                ),
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active
                        ? Colors.white
                        : const Color(
                            0xFF444444,
                          ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ============================================================
// DETAIL ITEM
// ============================================================

class _DetailItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _DetailItem({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 19,
            color: const Color(0xFF777777),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 85,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF888888),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ERROR VIEW
// ============================================================

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorView({
    required this.onRetry,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 50,
              color: Color(0xFF999999),
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to load events',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF777777),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: SuperAdminTheme.maroonPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
