import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../careers/presentation/pages/careers_page.dart';
import '../../../events/presentation/pages/events_page.dart';
import '../../../feeds/presentation/providers/feeds_provider.dart';

// ============================================
// TAB CONFIG (role-based)
// ============================================
class _TabItem {
  final String label;
  final IconData icon;
  const _TabItem(this.label, this.icon);
}

List<_TabItem> _tabsForRole(String role) {
  if (role == 'STUDENT') {
    return const [
      _TabItem('Feeds', Icons.dynamic_feed_outlined),
      _TabItem('My Campus', Icons.school_outlined),
      _TabItem('Events', Icons.calendar_month_outlined),
      _TabItem('Games', Icons.sports_esports_outlined),
    ];
  }
  if (role == 'PUBLIC') {
    return const [
      _TabItem('Feeds', Icons.dynamic_feed_outlined),
      _TabItem('Events', Icons.calendar_month_outlined),
      _TabItem('Games', Icons.sports_esports_outlined),
    ];
  }
  // TEACHER, ADMIN, SUPER_ADMIN
  return const [
    _TabItem('Feeds', Icons.dynamic_feed_outlined),
    _TabItem('Careers', Icons.work_outline_rounded),
    _TabItem('My Campus', Icons.school_outlined),
    _TabItem('Events', Icons.calendar_month_outlined),
    _TabItem('Games', Icons.sports_esports_outlined),
  ];
}

// ============================================
// MAIN HOME SCREEN
// ============================================
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(feedsProvider.notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final tabs = _tabsForRole(user.role);
    final selectedTab = tabs[_tabIndex.clamp(0, tabs.length - 1)];

    final searchHint = switch (selectedTab.label) {
      'Events' => 'Search campus events...',
      'Careers' => 'Search teacher, driver & admin jobs...',
      _ => 'Search educational feeds, projects...',
    };

    final page = switch (selectedTab.label) {
      'Events' => const EventsPage(),
      'Careers' => const CareersPage(),
      'Feeds' => _FeedPage(
        onClap: (id) => ref.read(feedsProvider.notifier).react(id, 'CLAP'),
      ),
      'My Campus' => _CampusOverview(role: user.role),
      _ => _ModulePage(title: selectedTab.label, role: user.role),
    };

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(searchHint: searchHint, userName: user.displayName),
            Expanded(child: page),
          ],
        ),
      ),
      bottomNavigationBar: _BottomBar(
        tabs: tabs,
        selectedIndex: _tabIndex,
        onSelected: (value) => setState(() => _tabIndex = value),
      ),
    );
  }
}

// ============================================
// TOP BAR
// ============================================
class _TopBar extends StatelessWidget {
  const _TopBar({required this.searchHint, required this.userName});
  final String searchHint;
  final String userName;

  @override
  Widget build(BuildContext context) {
    final initials = userName.isNotEmpty
        ? userName.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : 'U';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: t.blue,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: t.line),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: t.muted, size: 20),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      searchHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: t.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: () {},
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: t.ink,
                  size: 22,
                ),
              ),
              Positioned(
                right: 1,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: t.blue,
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    '2',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================
// FEED PAGE
// ============================================
class _FeedPage extends ConsumerStatefulWidget {
  final void Function(String postId) onClap;
  const _FeedPage({required this.onClap});

  @override
  ConsumerState<_FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends ConsumerState<_FeedPage> {
  static const _categories = [
    ('all', 'All Schools'),
    ('achievement', 'Achievements'),
    ('inter-school', 'Inter-school'),
    ('competition', 'Competitions'),
    ('meeting', 'Meetings'),
    ('career', 'Career Guidance'),
    ('scholarship', 'Scholarships'),
    ('event', 'Events'),
    ('notice', 'Notices'),
    ('sports', 'Sports & Arts'),
    ('stem', 'STEM Projects'),
    ('arts', 'Music & Dance'),
  ];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(feedsProvider);
    final notifier = ref.read(feedsProvider.notifier);

    return RefreshIndicator(
      onRefresh: () => notifier.refresh(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 18),
        children: [
          // Category chips
          SizedBox(
            height: 54,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final active = state.category == cat.$1;
                return ChoiceChip(
                  label: Text(cat.$2),
                  selected: active,
                  onSelected: (_) => notifier.setCategory(cat.$1),
                  showCheckmark: false,
                  backgroundColor: Colors.white,
                  selectedColor: const Color(0xFFDDF3FC),
                  side: BorderSide(
                    color: active ? Colors.transparent : t.line,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelStyle: TextStyle(
                    color: active ? const Color(0xFF17608D) : t.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // AI Studio banner
          const _StudioBanner(),
          const SizedBox(height: 14),

          // Posts
          if (state.isLoading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.posts.isEmpty)
            Padding(
              padding: EdgeInsets.all(40),
              child: Center(
                child: Text(
                  'No posts in this category yet',
                  style: TextStyle(color: t.muted),
                ),
              ),
            )
          else
            ...state.posts.map(
              (post) => _FeedPost(post: post, onClap: () => widget.onClap(post.id)),
            ),

          const SizedBox(height: 14),

          // Coming up card
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.line),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Color(0xFFEAF2FF),
                  child: Icon(Icons.event_rounded, color: t.blue),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Coming up on campus',
                        style: TextStyle(
                          color: t.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        'Explore new announcements and school events.',
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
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

// ============================================
// AI STUDIO BANNER
// ============================================
class _StudioBanner extends StatelessWidget {
  const _StudioBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFC9DDFB)),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [t.blue, Color(0xFF8B5CF6)]),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI INNOVATION STUDIO  ●',
                  style: TextStyle(
                    color: t.blue,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Campus Digital Twin & 3D Concept Lab',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {},
            child: const Text(
              'Launch →',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================
// FEED POST CARD
// ============================================
class _FeedPost extends StatelessWidget {
  final dynamic post;
  final VoidCallback onClap;
  const _FeedPost({required this.post, required this.onClap});

  @override
  Widget build(BuildContext context) {
    final isNetwork = post.category == 'all' || post.category == 'inter-school';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.fromLTRB(16, 17, 16, 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: t.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A172033),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author header
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: t.blue,
                child: Text(
                  isNetwork ? 'CC' : 'SX',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isNetwork
                                ? 'Participating Schools Network'
                                : "St. Xavier's International Academy",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.verified_rounded,
                            color: t.blue, size: 15),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isNetwork
                          ? 'Campus Connect · Multi-school updates'
                          : 'Institutional Communications Hub',
                      style: TextStyle(
                        color: t.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {},
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.bookmark_border_rounded, size: 21),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isNetwork
                ? '📍 Across participating schools  ·  ${_timeAgo(post.createdAt)}'
                : '📍 Central Campus Arena  ·  ${_timeAgo(post.createdAt)}',
            style: TextStyle(
              color: t.muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 13),

          // Category badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              _categoryLabel(post.category),
              style: const TextStyle(
                color: t.blue,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 11),

          // Content
          Text(
            post.content,
            style: const TextStyle(
              color: t.ink,
              fontSize: 15,
              height: 1.46,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),

          // Artwork placeholder
          Container(
            height: 190,
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF253E85), Color(0xFF101A3C), Color(0xFF17234D)],
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(_categoryIcon(post.category),
                    color: const Color(0xFFFFC928), size: 46),
                const SizedBox(height: 12),
                Text(
                  _categoryTitle(post.category),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),

          // Hashtags
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F6FE),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Text(
              '#CampusConnect  #SchoolCommunity  #SharedLearning',
              style: TextStyle(
                color: t.blue,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 12),

          const Divider(color: Color(0xFFF0F2F5)),

          // Actions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _FeedAction(
                icon: Icons.waving_hand_rounded,
                text: 'Clap (${post.claps})',
                color: const Color(0xFFE4A000),
                onTap: onClap,
              ),
              _FeedAction(
                icon: Icons.chat_bubble_outline_rounded,
                text: 'Comment (${post.commentsCount})',
                onTap: () {},
              ),
              _FeedAction(
                icon: Icons.sync_rounded,
                text: 'Circulate (194)',
                onTap: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
    if (diff.inHours < 24) return '${diff.inHours} hrs ago';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return DateFormat('dd MMM').format(dt);
  }

  static String _categoryLabel(String cat) {
    final map = {
      'all': 'ALL SCHOOLS',
      'achievement': 'ACHIEVEMENTS',
      'inter-school': 'INTER-SCHOOL',
      'competition': 'COMPETITIONS',
      'meeting': 'MEETINGS',
      'career': 'CAREER GUIDANCE',
      'scholarship': 'SCHOLARSHIPS',
      'event': 'EVENTS',
      'notice': 'NOTICES',
      'sports': 'SPORTS & ARTS',
      'stem': 'STEM PROJECTS',
      'arts': 'MUSIC & DANCE',
    };
    return map[cat] ?? cat.toUpperCase();
  }

  static IconData _categoryIcon(String cat) {
    final map = {
      'achievement': Icons.emoji_events_rounded,
      'inter-school': Icons.handshake_rounded,
      'competition': Icons.military_tech_rounded,
      'meeting': Icons.groups_rounded,
      'career': Icons.school_rounded,
      'scholarship': Icons.card_giftcard_rounded,
      'event': Icons.celebration_rounded,
      'notice': Icons.campaign_rounded,
      'sports': Icons.sports_soccer_rounded,
      'stem': Icons.science_rounded,
      'arts': Icons.music_note_rounded,
    };
    return map[cat] ?? Icons.emoji_events_rounded;
  }

  static String _categoryTitle(String cat) {
    final map = {
      'achievement': 'Campus Highlights & Student Achievements',
      'inter-school': 'Inter-school Collaboration & Exchange Programs',
      'competition': 'National Competitions & Challenges',
      'meeting': 'Parent-Teacher Meetings & Consultations',
      'career': 'Career Guidance & University Pathways',
      'scholarship': 'Scholarship Opportunities & Merit Awards',
      'event': 'Campus Events & Cultural Festivals',
      'notice': 'Important Notices & Announcements',
      'sports': 'Sports Meets & Athletic Championships',
      'stem': 'STEM Innovation & Student Projects',
      'arts': 'Music, Dance & Creative Arts Showcase',
    };
    return map[cat] ?? 'Campus Highlights & Student Opportunities';
  }
}

// ============================================
// FEED ACTION
// ============================================
class _FeedAction extends StatelessWidget {
  _FeedAction({
    required this.icon,
    required this.text,
    this.color = t.muted,
    required this.onTap,
  });
  final IconData icon;
  final String text;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: t.ink.withValues(alpha: 0.8),
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================
// CAMPUS OVERVIEW
// ============================================
class _CampusOverview extends ConsumerWidget {
  final String role;
  const _CampusOverview({required this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    if (user == null) return const Center(child: CircularProgressIndicator());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [t.navy, t.blue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back 👋',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  user.displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _badge('📍 Central Campus'),
                    const SizedBox(width: 8),
                    _badge('🎓 Grade 10-A'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Campus Modules',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.15,
            children: [
              _ModuleCard(
                icon: Icons.receipt_long_outlined,
                title: 'Online Fees',
                subtitle: 'Tuition & Wallet',
                color: t.success,
                onTap: () {},
              ),
              _ModuleCard(
                icon: Icons.fact_check_outlined,
                title: 'Attendance',
                subtitle: 'RFID & Alerts',
                color: t.blue,
                onTap: () {},
              ),
              _ModuleCard(
                icon: Icons.menu_book_outlined,
                title: 'Home Work',
                subtitle: 'AI Scanner & Hints',
                color: const Color(0xFF8B5CF6),
                onTap: () {},
              ),
              _ModuleCard(
                icon: Icons.directions_bus_outlined,
                title: 'Bus Tracking',
                subtitle: 'Live GPS & ETA',
                color: const Color(0xFFF59E0B),
                onTap: () {},
              ),
                onTap: () => _comingSoon(context, 'Report Card'),
              _ModuleCard(
                icon: Icons.chat_bubble_outline,
                title: 'PTM Messages',
                subtitle: 'Faculty Chat',
                color: const Color(0xFFEC4899),
                  onTap: () => _comingSoon(context, 'PTM Messages'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _ModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const Spacer(),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10, color: t.muted),
                ),
              ],
            ),
          ),
        ),
      );
}

// ============================================
// MODULE PLACEHOLDER
// ============================================
class _ModulePage extends StatelessWidget {
  final String title;
  final String role;
  const _ModulePage({required this.title, required this.role});

  @override
  Widget build(BuildContext context) {
    final icon = title == 'Games' ? Icons.sports_esports_outlined : Icons.school_outlined;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: const Color(0xFFE7F0FF),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, color: t.blue, size: 38),
            ),
            const SizedBox(height: 17),
            Text(
              title,
              style: const TextStyle(
                color: t.ink,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              role == 'PUBLIC'
                  ? 'Sign in with a school account to open this section.'
                  : 'Your $title tools and updates will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================
// BOTTOM NAV
// ============================================
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });
  final List<_TabItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF0F5FF),
        border: Border(top: BorderSide(color: Color(0xFFE1E9F5))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 67,
          child: Row(
            children: List.generate(tabs.length, (index) {
              final tab = tabs[index];
              final active = selectedIndex == index;

              // Floating "My Campus" center pill
              if (tab.label == 'My Campus') {
                return Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: () => onSelected(index),
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          gradient: active
                              ? const LinearGradient(
                                  colors: [t.blue, Color(0xFF44B3EF)],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tab.icon,
                              color: active ? Colors.white : t.muted,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tab.label,
                              style: TextStyle(
                                color: active ? Colors.white : t.muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
  void _comingSoon(BuildContext context, String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label coming soon')),
    );
  }
}

              return Expanded(
                child: InkWell(
                  onTap: () => onSelected(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        tab.icon,
                        color: active ? t.blue : t.ink.withValues(alpha: 0.75),
                        size: 21,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active ? t.blue : t.ink.withValues(alpha: 0.8),
                          fontSize: 10,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}