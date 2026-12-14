import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:conect_mobile/shared/widgets/app_drawer.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../events/presentation/providers/events_provider.dart';

class EventsPage extends ConsumerStatefulWidget {
  const EventsPage({super.key});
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
    'Workshop'
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _drawerItem(
      IconData icon, String title, String path, BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.white70, size: 20),
      title: Text(title,
          style: const TextStyle(color: Colors.white, fontSize: 14)),
      onTap: () {
        Navigator.pop(context);
        context.push(path);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final eventsAsync = ref.watch(eventsProvider);
    final isWide = MediaQuery.of(context).size.width > 800;
    final user = ref.watch(authProvider).user;
    final isSuperAdmin = user?.role == 'SUPER_ADMIN';

    return Scaffold(
      backgroundColor: isSuperAdmin ? SuperAdminTheme.background : t.background,
      drawer: isSuperAdmin
          ? Drawer(
              backgroundColor: SuperAdminTheme.maroonDark,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  DrawerHeader(
                    decoration: const BoxDecoration(
                        color: SuperAdminTheme.maroonPrimary),
                    child: const Row(
                      children: [
                        Icon(Icons.school, color: Colors.white, size: 32),
                        SizedBox(width: 12),
                        Text('CONECT',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                  _drawerItem(Icons.dashboard_rounded, 'Dashboard',
                      '/admin/dashboard', context),
                  _drawerItem(Icons.dynamic_feed_rounded, 'Campus Feed',
                      '/admin/super/feed', context),
                  _drawerItem(Icons.event_rounded, 'Events',
                      '/admin/super/events', context),
                  _drawerItem(Icons.work_rounded, 'Careers',
                      '/admin/super/careers', context),
                  _drawerItem(Icons.bookmark_rounded, 'Saved Posts',
                      '/admin/super/saved-posts', context),
                  _drawerItem(Icons.school_outlined, 'Institution Management',
                      '/admin/institutions', context),
                  _drawerItem(Icons.people_outline, 'User Management',
                      '/admin/users', context),
                  _drawerItem(Icons.insights_outlined, 'Reports & Analytics',
                      '/admin/reports', context),
                  _drawerItem(Icons.settings_outlined, 'Settings',
                      '/admin/settings', context),
                ],
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // â”€â”€â”€ HERO HEADER (Includes Search + Chips inside) â”€â”€â”€
              _buildHeroHeader(t, eventsAsync, user),

              // â”€â”€â”€ EVENT LIST â”€â”€â”€
              eventsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(children: [
                    _EventSkeleton(),
                    _EventSkeleton(),
                    _EventSkeleton()
                  ]),
                ),
                error: (e, _) => _buildErrorState(t),
                data: (events) {
                  var filtered = events;
                  if (_searchQuery.isNotEmpty) {
                    filtered = filtered
                        .where((e) =>
                            e.title.toLowerCase().contains(_searchQuery) ||
                            e.location.toLowerCase().contains(_searchQuery) ||
                            e.description.toLowerCase().contains(_searchQuery))
                        .toList();
                  }

                  if (filtered.isEmpty) return _buildEmptyState(t);

                  final upcoming = filtered.where((e) => !e.isPast).toList();
                  final past = filtered.where((e) => e.isPast).toList();

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        children: [
                          if (upcoming.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                  bottom: 12, top: 4, left: 16, right: 16),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: t.primary.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${upcoming.length} UPCOMING',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: t.primary,
                                        letterSpacing: 0.5),
                                  ),
                                ),
                              ),
                            ),
                            ...upcoming.map((e) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: _EventCard(event: e),
                                )),
                          ],
                          if (past.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Padding(
                              padding: const EdgeInsets.only(
                                  bottom: 12, left: 16, right: 16),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: t.textMuted.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${past.length} PAST',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: t.textMuted,
                                        letterSpacing: 0.5),
                                  ),
                                ),
                              ),
                            ),
                            ...past.map((e) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: _EventCard(event: e),
                                )),
                          ],
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader(
      ThemeTokens t,
      AsyncValue<List<EventModel>> eventsAsync,
      dynamic user) {
    final events = eventsAsync.valueOrNull ?? [];
    final now = DateTime.now();
    final weekFromNow = now.add(const Duration(days: 7));
    final upcoming = events.where((e) => !e.isPast).length;
    final thisWeek = events
        .where((e) =>
            !e.isPast &&
            e.startAt.isAfter(now) &&
            e.startAt.isBefore(weekFromNow))
        .length;
    final totalAttending = events.where((e) => e.rsvp).length;
    final isAdmin = user?.role == 'ADMIN' || user?.role == 'SUPER_ADMIN';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: t.header,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Row(
                children: [
                  Builder(
                    builder: (drawerContext) => Material(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Scaffold.of(drawerContext).openDrawer();
                        },
                        child: const SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(Icons.menu_rounded,
                              color: Colors.white, size: 21),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Campus Events',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Discover what is happening on campus.',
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
                  ),
                  if (isAdmin)
                    Material(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.push('/events/create'),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded,
                                  color: Colors.white, size: 18),
                              SizedBox(width: 5),
                              Text(
                                'Create',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  _eventStatCard(t, Icons.calendar_month_rounded,
                      '$upcoming', 'Upcoming'),
                  const SizedBox(width: 10),
                  _eventStatCard(t, Icons.event_available_rounded,
                      '$thisWeek', 'This week'),
                  const SizedBox(width: 10),
                  _eventStatCard(t, Icons.people_alt_rounded,
                      '$totalAttending', 'Attending'),
                ],
              ),
            ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (v) =>
                        setState(() => _searchQuery = v.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search events, locations...',
                      hintStyle:
                          TextStyle(fontSize: 14, color: t.textMuted),
                      prefixIcon: Icon(Icons.search_rounded,
                          color: t.textMuted, size: 22),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 13),
                      filled: true,
                      fillColor: t.surface,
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
                        borderSide: BorderSide(color: t.accent, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _filters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final filter = _filters[i];
                        final selected = _activeFilter == filter;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _activeFilter = filter);
                            ref.read(eventsProvider.notifier).load(
                                category: filter == 'All' ? null : filter);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: selected ? t.header : t.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: selected ? t.header : t.border),
                            ),
                            child: Text(
                              filter,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color:
                                    selected ? Colors.white : t.textPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _eventStatCard(
    ThemeTokens t,
    IconData icon,
    String value,
    String label,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: t.primary, size: 19),
            const SizedBox(height: 5),
            Text(value,
                style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.textMuted, fontSize: 10)),
          ],
        ),
      ),
    );
  }
  Widget _buildEmptyState(ThemeTokens t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: t.primary.withOpacity(0.08), shape: BoxShape.circle),
              child: Icon(Icons.event_busy_rounded, size: 48, color: t.primary),
            ),
            const SizedBox(height: 16),
            const Text('No events match',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Try adjusting your search or filters',
                style: TextStyle(fontSize: 13, color: t.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(ThemeTokens t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 42, color: t.danger),
            const SizedBox(height: 12),
            const Text('Failed to load events',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => ref.invalidate(eventsProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// â”€â”€â”€ EVENT CARD â”€â”€â”€
class _EventCard extends ConsumerWidget {
  final EventModel event;
  const _EventCard({required this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final now = DateTime.now();
    final daysUntil = event.startAt.difference(now).inDays;
    final isToday = daysUntil == 0 && event.startAt.isAfter(now);
    final isTomorrow = daysUntil == 1;
    final isPast = event.isPast;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Opacity(
        opacity: isPast ? 0.65 : 1.0,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            context.push('/events/${event.id}');
          },
          child: Container(
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 4,
                      height: 60,
                      decoration: BoxDecoration(
                        color: _categoryColor(t, event.category),
                        borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16)),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                        child: Row(
                          children: [
                            _categoryBadge(t, event.category),
                            const Spacer(),
                            if (!isPast && isToday)
                              _timeBadge('TODAY ðŸ”¥', t.danger)
                            else if (!isPast && isTomorrow)
                              _timeBadge('TOMORROW', t.warning)
                            else if (!isPast && daysUntil <= 7)
                              _timeBadge('IN $daysUntil DAYS', t.accent)
                            else if (isPast)
                              _timeBadge('PAST', t.textMuted),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Text(
                    event.title,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary),
                  ),
                ),
                if (event.schoolName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: t.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4)),
                      child: Text(event.schoolName,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: t.primary)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_rounded,
                          size: 13, color: t.primary),
                      const SizedBox(width: 5),
                      Text(DateFormat('EEE, dd MMM').format(event.startAt),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: t.primary)),
                      const SizedBox(width: 14),
                      Icon(Icons.access_time_rounded,
                          size: 13, color: t.primary),
                      const SizedBox(width: 5),
                      Text(DateFormat('hh:mm a').format(event.startAt),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: t.primary)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                  child: Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 13, color: t.textMuted),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          event.location,
                          style: TextStyle(fontSize: 12, color: t.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (event.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                    child: Text(
                      event.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, height: 1.4, color: t.textMuted),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Row(
                    children: [
                      Row(
                        children: [
                          _AvatarStack(t: t, count: event.attendees),
                          const SizedBox(width: 8),
                          Text(
                            event.attendees == 0
                                ? 'Be the first'
                                : '${event.attendees} attending',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: t.textMuted),
                          ),
                        ],
                      ),
                      const Spacer(),
                      if (!isPast) _rsvpButton(context, ref, event, t),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryBadge(ThemeTokens t, String cat) {
    final color = _categoryColor(t, cat);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(6)),
      child: Text(cat.toUpperCase(),
          style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.4)),
    );
  }

  Widget _timeBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(6)),
      child: Text(text,
          style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w900,
              color: color,
              letterSpacing: 0.3)),
    );
  }

  Widget _rsvpButton(
      BuildContext context, WidgetRef ref, EventModel event, ThemeTokens t) {
    final isGoing = event.rsvp;
    return GestureDetector(
      onTap: () async {
        HapticFeedback.mediumImpact();
        try {
          await ref.read(eventsProvider.notifier).toggleRsvp(event.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(isGoing
                      ? 'Removed from event'
                      : 'âœ… You\'re attending!'),
                  duration: const Duration(seconds: 2),
                ),
              );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Failed: $e'), backgroundColor: t.danger));
          }
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isGoing ? t.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isGoing ? t.primary : t.border, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isGoing ? Icons.check_circle_rounded : Icons.add_rounded,
                color: isGoing ? Colors.white : t.primary, size: 16),
            const SizedBox(width: 5),
            Text(
              isGoing ? 'Attending' : 'RSVP',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isGoing ? Colors.white : t.primary),
            ),
          ],
        ),
      ),
    );
  }

  Color _categoryColor(ThemeTokens t, String cat) =>
      switch (cat.toLowerCase()) {
        'sports' => t.orange,
        'cultural' => t.purple,
        'tech' => t.accent,
        'workshop' => t.success,
        'academic' => t.primary,
        _ => t.warning,
      };
}

// â”€â”€â”€ AVATAR STACK â”€â”€â”€
class _AvatarStack extends StatelessWidget {
  final ThemeTokens t;
  final int count;
  const _AvatarStack({required this.t, required this.count});

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();

    final visibleCount = count > 3 ? 3 : count;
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
                  color:
                      [t.primary, t.accent, t.warning][i % 3].withOpacity(0.9),
                  shape: BoxShape.circle,
                  border: Border.all(color: t.surface, width: 1.5),
                ),
                child: Center(
                  child: Text(
                    String.fromCharCode(65 + i),
                    style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// â”€â”€â”€ SKELETON â”€â”€â”€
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
              _shimmer(t, 80, 20, radius: 6),
              const Spacer(),
              _shimmer(t, 60, 16, radius: 6),
            ],
          ),
          const SizedBox(height: 14),
          _shimmer(t, double.infinity, 16),
          const SizedBox(height: 8),
          _shimmer(t, 200, 12),
          const SizedBox(height: 12),
          _shimmer(t, 150, 12),
          const SizedBox(height: 16),
          _shimmer(t, double.infinity, 36, radius: 10),
        ],
      ),
    );
  }

  Widget _shimmer(ThemeTokens t, double w, double h, {double radius = 6}) =>
      Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
            color: t.surfaceAlt, borderRadius: BorderRadius.circular(radius)),
      );
}
