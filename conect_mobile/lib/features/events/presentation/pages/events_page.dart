import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../shell/presentation/shell_page.dart';
import '../../../admin/presentation/layouts/super_admin_shell.dart';
import '../providers/events_provider.dart';

// Existing Super Admin palette (unchanged behaviour). Every other role
// uses the institution-assigned colour from ThemeTokens.
const Color _superAdminBurgundy = SuperAdminTheme.maroonPrimary;

/// Maximum content width on tablets / desktop.
const double _maxContentWidth = 900;

bool _isSuperAdminUser(String? role) =>
    (role ?? '').toUpperCase() == 'SUPER_ADMIN';

Color _resolvePrimary(ThemeTokens t, bool isSuperAdmin) =>
    isSuperAdmin ? _superAdminBurgundy : t.primary;

class EventsPage extends ConsumerStatefulWidget {
  const EventsPage({super.key});

  @override
  ConsumerState<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends ConsumerState<EventsPage> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _activeFilter = 'All';
  String _institutionFilter = 'ALL';
  String _dateFilter = 'All';
  Timer? _autoRefreshTimer;
  bool _autoRefreshing = false;

  static const List<String> _filters = [
    'All',
    'Academic',
    'Sports',
    'Cultural',
    'Tech',
    'Workshop',
  ];

  static const List<String> _dateFilters = [
    'All',
    'Today',
    'This Week',
    'This Month',
  ];

  @override
  void initState() {
    super.initState();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      final path = GoRouter.of(context).routeInformationProvider.value.uri.path;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          (path != '/events' && path != '/admin/super/events') ||
          _autoRefreshing) {
        return;
      }
      _autoRefreshing = true;
      unawaited(
        ref
            .read(eventsProvider.notifier)
            .load(
              category: _activeFilter == 'All' ? null : _activeFilter,
              source: _institutionFilter,
            )
            .whenComplete(() => _autoRefreshing = false),
      );
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final eventsAsync = ref.watch(eventsProvider);
    final user = ref.watch(authProvider).user;

    final isSuperAdmin = _isSuperAdminUser(user?.role);
    final isAdmin = isSuperAdmin || (user?.role ?? '').toUpperCase() == 'ADMIN';

    final primary = _resolvePrimary(t, isSuperAdmin);

    // Events is a shell root page and the shell hides its own AppBar for
    // this tab. This page therefore owns exactly ONE AppBar (SliverAppBar
    // below). There is no second header inside the body.
    final currentPath =
        GoRouter.of(context).routeInformationProvider.value.uri.path;
    // The Events tab is the root of its shell branch. GoRouter.canPop() can
    // still be true there because of the outer shell navigator, which made
    // the leading button pop the shell instead of opening its drawer.
    final canGoBack = !isSuperAdmin &&
        currentPath != '/events' &&
        GoRouter.of(context).canPop();

    return Container(
      color: isSuperAdmin ? SuperAdminTheme.background : t.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final hPad = width > _maxContentWidth + 32
              ? (width - _maxContentWidth) / 2
              : 16.0;
          final compact = width < 420;

          return RefreshIndicator(
            color: primary,
            backgroundColor: t.surface,
            onRefresh: () => ref.read(eventsProvider.notifier).refresh(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // ---------------- Single AppBar ----------------
                SliverAppBar(
                  pinned: true,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  automaticallyImplyLeading: false,
                  backgroundColor: primary,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  systemOverlayStyle: SystemUiOverlayStyle.light,
                  toolbarHeight: 64,
                  titleSpacing: 0,
                  leading: isSuperAdmin && width >= 1024
                      ? null
                      : IconButton(
                          tooltip: canGoBack ? 'Back' : 'Open navigation menu',
                          icon: Icon(
                            canGoBack
                                ? Icons.arrow_back_rounded
                                : Icons.menu_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            if (canGoBack) {
                              context.pop();
                            } else if (isSuperAdmin) {
                              SuperAdminShell.shellScaffoldKey.currentState
                                  ?.openDrawer();
                            } else {
                              ShellPage.shellScaffoldKey.currentState
                                  ?.openDrawer();
                            }
                          },
                        ),
                  title: const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Campus Events',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        "Discover what's happening on campus",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    if (isAdmin)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: compact
                            ? IconButton(
                                tooltip: 'Create event',
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  context.push('/events/create');
                                },
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withOpacity(0.16),
                                ),
                                icon: const Icon(
                                  Icons.add_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              )
                            : FilledButton.icon(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  context.push('/events/create');
                                },
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Create'),
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withOpacity(0.16),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: BorderSide(
                                      color: Colors.white.withOpacity(0.35),
                                    ),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                      ),
                  ],
                ),

                // ---------------- Stats, search and filters ----------------
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 0),
                    child: _buildControls(
                      t,
                      eventsAsync,
                      isSuperAdmin,
                    ),
                  ),
                ),

                // ---------------- Event lists ----------------
                eventsAsync.when(
                  loading: () => SliverPadding(
                    padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 110),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, index) => const _EventSkeleton(),
                        childCount: 3,
                      ),
                    ),
                  ),
                  error: (error, stack) => SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildErrorState(t, isSuperAdmin, error),
                  ),
                  data: (events) {
                    final filtered = _filterEvents(events);

                    if (filtered.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(t, isSuperAdmin),
                      );
                    }

                    final upcoming =
                        filtered.where((event) => !event.isPast).toList();
                    final past =
                        filtered.where((event) => event.isPast).toList();

                    return SliverPadding(
                      padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 110),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          if (upcoming.isNotEmpty) ...[
                            _sectionHeader(
                              t,
                              'Upcoming Events',
                              '${upcoming.length} events',
                              Icons.upcoming_rounded,
                              isSuperAdmin,
                            ),
                            const SizedBox(height: 14),
                            ...upcoming.map(
                              (event) => _EventCard(event: event),
                            ),
                          ],
                          if (past.isNotEmpty) ...[
                            if (upcoming.isNotEmpty) const SizedBox(height: 18),
                            _sectionHeader(
                              t,
                              'Past Events',
                              '${past.length} completed',
                              Icons.history_rounded,
                              isSuperAdmin,
                            ),
                            const SizedBox(height: 14),
                            ...past.map(
                              (event) => _EventCard(event: event),
                            ),
                          ],
                        ]),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<EventModel> _filterEvents(List<EventModel> events) {
    var result = _institutionFilter == 'ALL'
        ? events
        : events.where((event) => event.source == _institutionFilter).toList();

    // Local category filtering keeps the selected category consistent
    // with the search and date filters.
    if (_activeFilter != 'All') {
      result = result
          .where(
            (event) =>
                event.category.toLowerCase() == _activeFilter.toLowerCase(),
          )
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();

      result = result.where((event) {
        return event.title.toLowerCase().contains(query) ||
            event.location.toLowerCase().contains(query) ||
            event.description.toLowerCase().contains(query) ||
            event.category.toLowerCase().contains(query);
      }).toList();
    }

    final now = DateTime.now();

    if (_dateFilter == 'Today') {
      result = result.where((event) {
        return event.startAt.year == now.year &&
            event.startAt.month == now.month &&
            event.startAt.day == now.day;
      }).toList();
    } else if (_dateFilter == 'This Week') {
      final weekEnd = now.add(const Duration(days: 7));

      result = result.where((event) {
        return !event.startAt.isBefore(now) && event.startAt.isBefore(weekEnd);
      }).toList();
    } else if (_dateFilter == 'This Month') {
      result = result.where((event) {
        return event.startAt.year == now.year &&
            event.startAt.month == now.month;
      }).toList();
    }

    return result;
  }

  // ------------------------------------------------------
  // STATS + SEARCH + FILTERS (body content, not a header)
  // ------------------------------------------------------

  Widget _buildControls(
    ThemeTokens t,
    AsyncValue<List<EventModel>> eventsAsync,
    bool isSuperAdmin,
  ) {
    final events = eventsAsync.valueOrNull ?? [];
    final now = DateTime.now();
    final weekEnd = now.add(const Duration(days: 7));
    final primary = _resolvePrimary(t, isSuperAdmin);

    final upcoming = events.where((event) => !event.isPast).length;

    final thisWeek = events.where((event) {
      return !event.isPast &&
          event.startAt.isAfter(now) &&
          event.startAt.isBefore(weekEnd);
    }).length;

    final attending = events.fold<int>(
      0,
      (total, event) => total + event.attendees,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 3,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              const sources = ['ALL', 'SCHOOL', 'COLLEGE'];
              final source = sources[index];
              final selected = _institutionFilter == source;
              return _filterChip(
                t: t,
                label: source == 'ALL'
                    ? 'All institutions'
                    : '${source[0]}${source.substring(1).toLowerCase()}',
                selected: selected,
                isSuperAdmin: isSuperAdmin,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _institutionFilter = source);
                  ref.read(eventsProvider.notifier).load(
                        category: _activeFilter == 'All' ? null : _activeFilter,
                        source: source,
                      );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        // Dashboard statistics.
        Row(
          children: [
            Expanded(
              child: _statCard(
                t,
                primary,
                Icons.calendar_month_rounded,
                '$upcoming',
                'Upcoming',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statCard(
                t,
                primary,
                Icons.date_range_rounded,
                '$thisWeek',
                'This week',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statCard(
                t,
                primary,
                Icons.people_alt_rounded,
                '$attending',
                'Attending',
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Search.
        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() => _searchQuery = value.trim());
          },
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Search events, categories, locations...',
            hintStyle: TextStyle(
              color: t.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: t.textMuted,
              size: 21,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: Icon(Icons.close_rounded, color: t.textMuted),
                  )
                : null,
            filled: true,
            fillColor: t.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: t.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: t.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primary, width: 1.5),
            ),
          ),
        ),

        const SizedBox(height: 18),

        _filterLabel(t, 'EVENT CATEGORY'),
        const SizedBox(height: 8),

        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final filter = _filters[index];

              return _filterChip(
                t: t,
                label: filter,
                selected: _activeFilter == filter,
                isSuperAdmin: isSuperAdmin,
                onTap: () {
                  HapticFeedback.selectionClick();

                  setState(() => _activeFilter = filter);

                  // Preserve the existing provider category loading.
                  ref.read(eventsProvider.notifier).load(
                        category: filter == 'All' ? null : filter,
                        source: _institutionFilter,
                      );
                },
              );
            },
          ),
        ),

        const SizedBox(height: 14),

        _filterLabel(t, 'DATE'),
        const SizedBox(height: 8),

        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _dateFilters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final filter = _dateFilters[index];

              return _filterChip(
                t: t,
                label: filter,
                selected: _dateFilter == filter,
                isSuperAdmin: isSuperAdmin,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _dateFilter = filter);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _statCard(
    ThemeTokens t,
    Color primary,
    IconData icon,
    String value,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: primary, size: 17),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterLabel(ThemeTokens t, String text) {
    return Text(
      text,
      style: TextStyle(
        color: t.textMuted,
        fontSize: 9.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.1,
      ),
    );
  }

  Widget _filterChip({
    required ThemeTokens t,
    required String label,
    required bool selected,
    required bool isSuperAdmin,
    required VoidCallback onTap,
  }) {
    final primary = _resolvePrimary(t, isSuperAdmin);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? primary : t.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? primary : t.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : t.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(
    ThemeTokens t,
    String title,
    String subtitle,
    IconData icon,
    bool isSuperAdmin,
  ) {
    final primary = _resolvePrimary(t, isSuperAdmin);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: primary.withOpacity(0.09),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: primary, size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(ThemeTokens t, bool isSuperAdmin) {
    final primary = _resolvePrimary(t, isSuperAdmin);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_busy_rounded,
                size: 46,
                color: primary,
              ),
            ),
            const SizedBox(height: 17),
            Text(
              'No events found',
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Try another search term or change your filters.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textMuted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                _searchController.clear();

                setState(() {
                  _searchQuery = '';
                  _activeFilter = 'All';
                  _dateFilter = 'All';
                });

                ref.read(eventsProvider.notifier).load();
              },
              icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
              label: const Text('Clear all filters'),
              style: FilledButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(
    ThemeTokens t,
    bool isSuperAdmin,
    Object error,
  ) {
    final primary = _resolvePrimary(t, isSuperAdmin);
    final details = _eventLoadError(error);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: t.danger.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cloud_off_rounded,
                color: t.danger,
                size: 42,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load events',
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            SelectableText(
              details,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.textMuted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 17),
            FilledButton.icon(
              onPressed: () => ref.invalidate(eventsProvider),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: FilledButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _eventLoadError(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      final data = error.response?.data;
      final rawMessage = data is Map ? data['message'] : null;
      final serverMessage = rawMessage is List
          ? rawMessage.map((item) => item.toString()).join(', ')
          : rawMessage?.toString();

      if (status != null) {
        final message = serverMessage?.trim();
        final detail = message == null || message.isEmpty
            ? 'HTTP $status'
            : 'HTTP $status: $message';
        final path = error.requestOptions.path;
        final complete = '$path · $detail';
        return complete.length > 240
            ? '${complete.substring(0, 237)}…'
            : complete;
      }

      if (error.type == DioExceptionType.connectionError) {
        final uri = error.requestOptions.uri;
        return 'Cannot reach the events API at ${uri.host}:${uri.port}.';
      }

      final message = error.message ?? 'The events request failed.';
      return message.length > 240 ? '${message.substring(0, 237)}…' : message;
    }

    final message = error.toString();
    return message.length > 240 ? '${message.substring(0, 237)}…' : message;
  }
}

// ------------------------------------------------------
// EVENT CARD
// ------------------------------------------------------

class _EventCard extends ConsumerWidget {
  final EventModel event;

  const _EventCard({required this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;

    final isSuperAdmin = _isSuperAdminUser(user?.role);
    final primary = _resolvePrimary(t, isSuperAdmin);

    final now = DateTime.now();
    final difference = event.startAt.difference(now);
    final daysUntil = difference.inDays;

    final isToday = event.startAt.year == now.year &&
        event.startAt.month == now.month &&
        event.startAt.day == now.day;

    final tomorrow = now.add(const Duration(days: 1));

    final isTomorrow = event.startAt.year == tomorrow.year &&
        event.startAt.month == tomorrow.month &&
        event.startAt.day == tomorrow.day;

    final isPast = event.isPast;
    final categoryColor = _categoryColor(t, event.category, isSuperAdmin);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.selectionClick();
            context.push('/events/${event.id}');
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Category and status.
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 15, 15, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: categoryColor.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            event.category.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: categoryColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isPast)
                      _statusBadge('COMPLETED', t.textMuted)
                    else if (event.rsvp)
                      _statusBadge('REGISTERED', t.success)
                    else if (isToday)
                      _statusBadge('TODAY', t.danger)
                    else if (isTomorrow)
                      _statusBadge('TOMORROW', t.warning)
                    else if (daysUntil >= 0 && daysUntil <= 7)
                      _statusBadge('IN $daysUntil DAYS', t.accent),
                  ],
                ),
              ),

              // Event title.
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 0),
                child: Text(
                  event.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    height: 1.3,
                  ),
                ),
              ),

              // Date and time.
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 0),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _infoItem(
                      Icons.calendar_month_rounded,
                      DateFormat('EEE, dd MMM yyyy').format(event.startAt),
                      primary,
                    ),
                    _infoItem(
                      Icons.access_time_rounded,
                      DateFormat('hh:mm a').format(event.startAt),
                      primary,
                    ),
                  ],
                ),
              ),

              // Location.
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 10, 15, 0),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: t.textMuted,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        event.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Description.
              if (event.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 10, 15, 0),
                  child: Text(
                    event.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),

              const SizedBox(height: 15),
              Divider(height: 1, color: t.border),

              // Footer.
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 12, 15, 13),
                child: Row(
                  children: [
                    Icon(
                      Icons.people_alt_outlined,
                      size: 17,
                      color: t.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${event.attendees} registered',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!isPast)
                      _attendButton(context, ref, event, t, primary)
                    else
                      Text(
                        'View details',
                        style: TextStyle(
                          color: primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _infoItem(IconData icon, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Future<bool> _confirmCancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text(
          'Cancel registration?',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        content: Text(
          'You will no longer be registered for "${event.title}".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Cancel registration',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    return confirmed ?? false;
  }

  Widget _attendButton(
    BuildContext context,
    WidgetRef ref,
    EventModel event,
    ThemeTokens t,
    Color primary,
  ) {
    final registered = event.rsvp;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        HapticFeedback.mediumImpact();

        if (registered) {
          final confirmed = await _confirmCancel(context);
          if (!confirmed || !context.mounted) return;

          try {
            await ref
                .read(eventsProvider.notifier)
                .cancelRegistration(event.id);

            if (!context.mounted) return;

            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text('Your registration has been cancelled.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
          } catch (error) {
            if (!context.mounted) return;

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Unable to cancel registration: $error'),
                backgroundColor: t.danger,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          return;
        }

        try {
          await ref.read(eventsProvider.notifier).registerForEvent(
                eventId: event.id,
              );

          if (!context.mounted) return;

          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('You are registered for this event!'),
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.green,
              ),
            );
        } catch (error) {
          if (!context.mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unable to register: $error'),
              backgroundColor: t.danger,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: registered ? t.success : primary,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              registered
                  ? Icons.check_circle_rounded
                  : Icons.event_available_rounded,
              color: Colors.white,
              size: 15,
            ),
            const SizedBox(width: 6),
            Text(
              registered ? 'Registered' : 'Attend Event',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------
// CATEGORY COLORS
// ------------------------------------------------------

Color _categoryColor(
  ThemeTokens t,
  String category,
  bool isSuperAdmin,
) {
  switch (category.toLowerCase()) {
    case 'sports':
      return t.orange;
    case 'cultural':
      return t.purple;
    case 'tech':
      return t.accent;
    case 'workshop':
      return t.success;
    case 'academic':
      return _resolvePrimary(t, isSuperAdmin);
    default:
      return t.warning;
  }
}

// ------------------------------------------------------
// EVENT REGISTRATION DIALOG
// ------------------------------------------------------

class _EventRegistrationDialog extends ConsumerStatefulWidget {
  final String eventTitle;

  const _EventRegistrationDialog({
    required this.eventTitle,
  });

  @override
  ConsumerState<_EventRegistrationDialog> createState() =>
      _EventRegistrationDialogState();
}

class _EventRegistrationDialogState
    extends ConsumerState<_EventRegistrationDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop({
      'fullName': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'phone': _phoneController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;
    final primary = _resolvePrimary(t, _isSuperAdminUser(user?.role));

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color, width: width),
        );

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      title: const Text(
        'Register for Event',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.eventTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Full Name *',
                    prefixIcon: const Icon(Icons.person_outline),
                    border: border(t.border),
                    enabledBorder: border(t.border),
                    focusedBorder: border(primary, 1.5),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter your full name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 13),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email Address *',
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: border(t.border),
                    enabledBorder: border(t.border),
                    focusedBorder: border(primary, 1.5),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';

                    if (email.isEmpty) {
                      return 'Enter your email';
                    }

                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(email)) {
                      return 'Enter a valid email';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 13),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 15,
                  decoration: InputDecoration(
                    labelText: 'Phone Number *',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    counterText: '',
                    border: border(t.border),
                    enabledBorder: border(t.border),
                    focusedBorder: border(primary, 1.5),
                  ),
                  validator: (value) {
                    final phone = value?.trim() ?? '';

                    if (phone.isEmpty) {
                      return 'Enter your phone number';
                    }

                    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) {
                      return 'Enter a valid phone number';
                    }

                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Register'),
          style: FilledButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------
// LOADING SKELETON
// ------------------------------------------------------

class _EventSkeleton extends ConsumerWidget {
  const _EventSkeleton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _placeholder(t, 85, 20),
              const Spacer(),
              _placeholder(t, 75, 18),
            ],
          ),
          const SizedBox(height: 17),
          _placeholder(t, double.infinity, 17),
          const SizedBox(height: 9),
          _placeholder(t, 180, 12),
          const SizedBox(height: 14),
          _placeholder(t, 220, 12),
          const SizedBox(height: 18),
          _placeholder(t, double.infinity, 38),
        ],
      ),
    );
  }

  Widget _placeholder(ThemeTokens t, double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(7),
      ),
    );
  }
}
