import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../shared/widgets/app_drawer.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/events_provider.dart';

// ─────────────────────────────────────────────────────────────
// Page palette follows the centralized College theme.
// ─────────────────────────────────────────────────────────────
class _Palette {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.primary;
  static const Color background = AppColors.background;
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = AppColors.primary;
  static const Color muted = AppColors.textMuted;
  static const Color border = AppColors.border;
  static const Color gold = Color(0xFFE9B949);
  static const Color danger = Color(0xFFB71C1C);
  static const Color success = Color(0xFF1B8A5A);

  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark],
  );
}

// Category → gradient / solid / icon, used across cards and badges.
({LinearGradient gradient, Color solid, IconData icon}) _catStyle(String cat) {
  switch (cat.toLowerCase().trim()) {
    case 'sports':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B8A5A), Color(0xFF0E5E3C)],
        ),
        solid: const Color(0xFF1B8A5A),
        icon: Icons.sports_soccer_rounded,
      );
    case 'cultural':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9B2D6B), Color(0xFF6A1B4D)],
        ),
        solid: const Color(0xFF9B2D6B),
        icon: Icons.palette_rounded,
      );
    case 'tech':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2456A6), Color(0xFF15306B)],
        ),
        solid: const Color(0xFF2456A6),
        icon: Icons.memory_rounded,
      );
    case 'workshop':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC2591F), Color(0xFF8A3A12)],
        ),
        solid: const Color(0xFFC2591F),
        icon: Icons.handyman_rounded,
      );
    case 'academic':
      return (
        gradient: _Palette.gradient,
        solid: _Palette.primary,
        icon: Icons.menu_book_rounded,
      );
    default:
      return (
        gradient: _Palette.gradient,
        solid: _Palette.primary,
        icon: Icons.event_rounded,
      );
  }
}

bool _isOngoing(EventModel e, DateTime now) =>
    now.isAfter(e.startAt) && now.isBefore(e.endAt);
bool _isCompleted(EventModel e, DateTime now) =>
    e.isPast || now.isAfter(e.endAt);

class EventsPage extends ConsumerStatefulWidget {
  const EventsPage({super.key, this.collegeId});

  /// College whose events to show (null = resolve from the auth token).
  final String? collegeId;

  @override
  ConsumerState<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends ConsumerState<EventsPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _activeFilter = 'All';

  static const _filters = [
    'All',
    'Academic',
    'Sports',
    'Cultural',
    'Tech',
    'Workshop',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(eventsProvider(widget.collegeId));
    final isWide = MediaQuery.of(context).size.width > 800;
    final user = ref.watch(authProvider).user;
    final canCreate =
        user?.role == 'SUPER_ADMIN' || user?.role == 'COLLEGE_ADMIN';

    return Scaffold(
      backgroundColor: _Palette.background,
      drawer: const AppDrawer(),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticFeedback.mediumImpact();
                final cid = widget.collegeId;
                context.push(cid != null && cid.isNotEmpty
                    ? '/events/create?collegeId=$cid'
                    : '/events/create');
              },
              backgroundColor: _Palette.primary,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Event',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(eventsAsync),
            _buildSearchBar(),
            _buildFilterChips(),
            Expanded(
              child: eventsAsync.when(
                loading: () => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  children: const [
                    _EventSkeleton(),
                    _EventSkeleton(),
                    _EventSkeleton(),
                  ],
                ),
                error: (e, _) => _buildErrorState(),
                data: (events) {
                  var filtered = events;
                  if (_searchQuery.isNotEmpty) {
                    filtered = filtered
                        .where((e) =>
                            e.title.toLowerCase().contains(_searchQuery) ||
                            e.location.toLowerCase().contains(_searchQuery) ||
                            e.description
                                .toLowerCase()
                                .contains(_searchQuery))
                        .toList();
                  }

                  if (filtered.isEmpty) {
                    return _buildEmptyState();
                  }

                  final now = DateTime.now();
                  final ongoing =
                      filtered.where((e) => _isOngoing(e, now)).toList();
                  final upcoming = filtered
                      .where((e) => !_isOngoing(e, now) && !_isCompleted(e, now))
                      .toList();
                  final completed =
                      filtered.where((e) => _isCompleted(e, now)).toList();

                  Widget card(EventModel e) => isWide
                      ? Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: _EventCard(
                                event: e, collegeId: widget.collegeId),
                          ),
                        )
                      : _EventCard(event: e, collegeId: widget.collegeId);

                  return RefreshIndicator(
                    color: _Palette.primary,
                    onRefresh: () => ref
                        .read(eventsProvider(widget.collegeId).notifier)
                        .refresh(),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                      children: [
                        if (ongoing.isNotEmpty) ...[
                          _sectionLabel('${ongoing.length} Ongoing'),
                          ...ongoing.map(card),
                        ],
                        if (upcoming.isNotEmpty) ...[
                          _sectionLabel('${upcoming.length} Upcoming'),
                          ...upcoming.map(card),
                        ],
                        if (completed.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _sectionLabel('${completed.length} Completed',
                              muted: true),
                          ...completed.map(card),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Premium Events header ─────────────────────────────────────
  Widget _buildHeader(AsyncValue<List<EventModel>> eventsAsync) {
    final events = eventsAsync.valueOrNull ?? [];
    final now = DateTime.now();
    final weekFromNow = now.add(const Duration(days: 7));

    final upcoming =
        events.where((e) => !_isOngoing(e, now) && !_isCompleted(e, now)).length;
    final thisWeek = events
        .where((e) =>
            !_isCompleted(e, now) &&
            e.startAt.isAfter(now) &&
            e.startAt.isBefore(weekFromNow))
        .length;
    final ongoing = events.where((e) => _isOngoing(e, now)).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      decoration: const BoxDecoration(
        gradient: _Palette.gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top app bar and hero banner removed as requested.
          // Keep the event summary statistics as the first header content.
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.13),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.20)),
            ),
            child: Row(
              children: [
                _headerStat(Icons.calendar_month_rounded, '$upcoming', 'Upcoming'),
                _headerStat(Icons.check_circle_outline_rounded, '$thisWeek', 'This Week'),
                _headerStat(Icons.star_rounded, '$ongoing', 'Ongoing'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerStat(IconData icon, String count, String label) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white.withOpacity(0.92), size: 21),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.82),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Search ────────────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: _Palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _Palette.border),
          boxShadow: [
            BoxShadow(
              color: _Palette.primary.withOpacity(0.07),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
          style: const TextStyle(fontSize: 14, color: _Palette.ink),
          decoration: InputDecoration(
            hintText: 'Search events, locations...',
            hintStyle: const TextStyle(fontSize: 14, color: _Palette.muted),
            prefixIcon: const Icon(Icons.search_rounded,
                color: _Palette.primary, size: 22),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: _Palette.muted),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          ),
        ),
      ),
    );
  }

  // ── Category chips ───────────────────────────────────────────
  Widget _buildFilterChips() {
    return SizedBox(
      height: 54,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final f = _filters[i];
          final isSelected = _activeFilter == f;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _activeFilter = f);
              ref
                  .read(eventsProvider(widget.collegeId).notifier)
                  .load(category: f == 'All' ? null : f);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: isSelected ? _Palette.primary : _Palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isSelected ? _Palette.primary : _Palette.border,
                  width: 1.2,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _Palette.primary.withOpacity(0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                f,
                style: TextStyle(
                  color: isSelected ? Colors.white : _Palette.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionLabel(String text, {bool muted = false}) {
    final color = muted ? _Palette.muted : _Palette.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 6, left: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: const BoxDecoration(
                gradient: _Palette.gradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.event_busy_rounded,
                  size: 46, color: Colors.white),
            ),
            const SizedBox(height: 20),
            const Text(
              'No events match',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _Palette.ink),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try adjusting your search or filters',
              style: TextStyle(fontSize: 13, color: _Palette.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 42, color: _Palette.danger),
            const SizedBox(height: 12),
            const Text('Failed to load events',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: _Palette.ink)),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _Palette.primary),
              onPressed: () =>
                  ref.invalidate(eventsProvider(widget.collegeId)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// EVENT CARD
// ─────────────────────────────────────────────────────────────
class _EventCard extends ConsumerWidget {
  final EventModel event;
  final String? collegeId;
  const _EventCard({required this.event, this.collegeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final ongoing = _isOngoing(event, now);
    final completed = _isCompleted(event, now);
    final daysUntil = event.startAt.difference(now).inDays;
    final isToday = !completed && daysUntil == 0 && event.startAt.isAfter(now);
    final isTomorrow = !completed && daysUntil == 1;
    final style = _catStyle(event.category);

    void openDetails() {
      HapticFeedback.selectionClick();
      final cid = collegeId;
      context.push(cid != null && cid.isNotEmpty
          ? '/events/${event.id}?collegeId=$cid'
          : '/events/${event.id}');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Opacity(
        opacity: completed ? 0.72 : 1,
        child: Material(
          color: _Palette.surface,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: openDetails,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _Palette.border),
                boxShadow: [
                  BoxShadow(
                    color: _Palette.primary.withOpacity(0.065),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category illustration and date badge.
                  Container(
                    width: 88,
                    height: 112,
                    decoration: BoxDecoration(
                      gradient: style.gradient,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -12,
                          bottom: -10,
                          child: Icon(
                            style.icon,
                            size: 76,
                            color: Colors.white.withOpacity(0.16),
                          ),
                        ),
                        Align(
                          alignment: Alignment.center,
                          child: Icon(style.icon, color: Colors.white, size: 37),
                        ),
                        Positioned(
                          left: 7,
                          top: 7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  DateFormat('MMM').format(event.startAt).toUpperCase(),
                                  style: const TextStyle(
                                    color: _Palette.primary,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  DateFormat('dd').format(event.startAt),
                                  style: const TextStyle(
                                    color: _Palette.ink,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 13),

                  // Event details.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                event.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _Palette.ink,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            _statusBadge(
                              ongoing,
                              completed,
                              isToday,
                              isTomorrow,
                              daysUntil,
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: style.solid.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            event.category.isEmpty
                                ? 'EVENT'
                                : event.category.toUpperCase(),
                            style: TextStyle(
                              color: style.solid,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        if (event.description.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Text(
                            event.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _Palette.muted,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                        const SizedBox(height: 9),
                        _compactInfo(Icons.schedule_rounded,
                            DateFormat('EEE, dd MMM • hh:mm a').format(event.startAt)),
                        const SizedBox(height: 5),
                        _compactInfo(Icons.location_on_rounded, event.location),
                        if (event.collegeName.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          _compactInfo(Icons.account_balance_rounded,
                              event.collegeName),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _AvatarStack(count: event.attendees),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                event.attendees == 0
                                    ? 'Be the first to attend'
                                    : '${event.attendees} attending',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _Palette.muted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!completed) _rsvpButton(context, ref),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: openDetails,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _Palette.primary,
                              side: const BorderSide(color: _Palette.primary, width: 1.1),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'View Details',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(width: 6),
                                Icon(Icons.arrow_forward_rounded, size: 15),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _compactInfo(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, color: _Palette.primary, size: 13),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _Palette.ink,
              fontSize: 10.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusBadge(bool ongoing, bool completed, bool isToday,
      bool isTomorrow, int daysUntil) {
    String label;
    Color color;
    if (completed) {
      label = 'COMPLETED';
      color = _Palette.muted;
    } else if (ongoing) {
      label = 'ONGOING';
      color = _Palette.success;
    } else if (isToday) {
      label = 'TODAY';
      color = _Palette.danger;
    } else if (isTomorrow) {
      label = 'TOMORROW';
      color = _Palette.primary;
    } else {
      label = daysUntil <= 7 ? 'IN $daysUntil DAYS' : 'UPCOMING';
      color = Colors.white;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color == Colors.white
            ? Colors.black.withOpacity(0.18)
            : color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _rsvpButton(BuildContext context, WidgetRef ref) {
    final isGoing = event.rsvp;
    return GestureDetector(
      onTap: () async {
        HapticFeedback.mediumImpact();
        try {
          await ref
              .read(eventsProvider(collegeId).notifier)
              .toggleRsvp(event.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    isGoing ? 'Removed from event' : "✅ You're attending!",
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed: $e'),
                backgroundColor: _Palette.danger,
              ),
            );
          }
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isGoing ? _Palette.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isGoing ? _Palette.primary : _Palette.border,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isGoing ? Icons.check_circle_rounded : Icons.add_rounded,
              color: isGoing ? Colors.white : _Palette.primary,
              size: 16,
            ),
            const SizedBox(width: 5),
            Text(
              isGoing ? 'Attending' : 'RSVP',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isGoing ? Colors.white : _Palette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// AVATAR STACK
// ─────────────────────────────────────────────────────────────
class _AvatarStack extends StatelessWidget {
  final int count;
  const _AvatarStack({required this.count});

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();

    final visibleCount = count > 3 ? 3 : count;
    const colors = [_Palette.primary, _Palette.gold, _Palette.success];
    return SizedBox(
      height: 24,
      width: 24.0 + (visibleCount * 12.0),
      child: Stack(
        children: [
          for (int i = 0; i < visibleCount; i++)
            Positioned(
              left: i * 12.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: colors[i % 3],
                  shape: BoxShape.circle,
                  border: Border.all(color: _Palette.surface, width: 1.5),
                ),
                child: Center(
                  child: Text(
                    String.fromCharCode(65 + i),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SKELETON
// ─────────────────────────────────────────────────────────────
class _EventSkeleton extends StatelessWidget {
  const _EventSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _Palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _shimmer(double.infinity, 118, radius: 0),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _shimmer(220, 16),
                const SizedBox(height: 10),
                _shimmer(double.infinity, 12),
                const SizedBox(height: 8),
                _shimmer(160, 12),
                const SizedBox(height: 16),
                _shimmer(double.infinity, 40, radius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shimmer(double w, double h, {double radius = 6}) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: _Palette.border.withOpacity(0.5),
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
