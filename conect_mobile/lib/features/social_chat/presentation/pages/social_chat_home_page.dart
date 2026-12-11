import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/social_chat_provider.dart';

/// Maximum width of the page content on tablets / desktop.
const double _maxContentWidth = 760;

/// Maroon is hard to read on dark surfaces, so icons / indicators that sit
/// on a surface use a lighter tint of the institution's brand color.
Color _accent(ThemeTokens t) {
  return t.surface.computeLuminance() < 0.35
      ? Color.alphaBlend(t.primary.withOpacity(0.45), Colors.white)
      : t.primary;
}

class SocialChatHomePage extends ConsumerStatefulWidget {
  const SocialChatHomePage({super.key});

  @override
  ConsumerState<SocialChatHomePage> createState() => _SocialChatHomePageState();
}

class _SocialChatHomePageState extends ConsumerState<SocialChatHomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(socialThreadsProvider.notifier).loadThreads();
      }
    });
  }

  void _openSearch() {
    HapticFeedback.selectionClick();
    context.push('/social-chat/search');
  }

  /// Back arrow when opened on top of another screen, drawer menu when
  /// this page is a root / drawer destination. Never both.
  bool _canGoBack(BuildContext context) => Navigator.of(context).canPop();

  void _goBack() {
    HapticFeedback.selectionClick();

    if (context.canPop()) {
      context.pop();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _openDrawer() {
    HapticFeedback.selectionClick();

    // Prefer the existing shell drawer; fall back to the AppDrawer attached
    // to this page's Scaffold so the menu icon always works.
    final shell = shellScaffoldKey.currentState;

    if (shell != null && shell.hasDrawer) {
      shell.openDrawer();
    } else {
      _scaffoldKey.currentState?.openDrawer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final threads = ref.watch(socialThreadsProvider);
    final canGoBack = _canGoBack(context);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: t.background,
      drawer: canGoBack ? null : const AppDrawer(),
      // Exactly ONE header: this AppBar.
      appBar: _buildAppBar(canGoBack, t),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              child: Column(
                children: [
                  _buildSearchBar(t),
                  Expanded(
                    child: RefreshIndicator(
                      color: _accent(t),
                      backgroundColor: t.surface,
                      onRefresh: () {
                        return ref
                            .read(socialThreadsProvider.notifier)
                            .refresh();
                      },
                      child: threads.when(
                        loading: () => _stateScroll(_buildLoadingState(t)),
                        error: (error, stackTrace) =>
                            _stateScroll(_buildErrorState(t, error)),
                        data: (items) {
                          if (items.isEmpty) {
                            return _stateScroll(_buildEmptyState(t));
                          }

                          return _buildConversationList(t, items);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // SINGLE HEADER
  // --------------------------------------------------

  PreferredSizeWidget _buildAppBar(bool canGoBack, ThemeTokens t) {
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: t.primary,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: const Color(0x33000000),
      toolbarHeight: 68,
      leadingWidth: 64,
      titleSpacing: 4,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      shape: const RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          bottom: const Radius.circular(20),
        ),
      ),
      leading: Padding(
        padding: const EdgeInsets.only(left: 14),
        child: _HeaderButton(
          icon: canGoBack ? Icons.arrow_back_rounded : Icons.menu_rounded,
          tooltip: canGoBack ? 'Back' : 'Open menu',
          onTap: canGoBack ? _goBack : _openDrawer,
        ),
      ),
      title: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CONECT',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Social Chat',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: _HeaderButton(
            icon: Icons.edit_square,
            tooltip: 'New message',
            onTap: _openSearch,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // SEARCH BAR
  // --------------------------------------------------

  Widget _buildSearchBar(ThemeTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openSearch,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 14,
            ),
            decoration: BoxDecoration(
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
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: _accent(t),
                  size: 21,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Search people by username',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: t.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // STATES (all scrollable so pull-to-refresh works everywhere)
  // --------------------------------------------------

  Widget _stateScroll(Widget child) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: child),
        ),
      ],
    );
  }

  Widget _buildLoadingState(ThemeTokens t) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: CircularProgressIndicator(
        color: _accent(t),
        strokeWidth: 2.5,
      ),
    );
  }

  Widget _buildErrorState(ThemeTokens t, Object error) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(21),
            decoration: BoxDecoration(
              color: _accent(t).withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.cloud_off_outlined,
              size: 42,
              color: _accent(t),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Unable to load conversations',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            error.toString(),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 23,
                vertical: 13,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(socialThreadsProvider.notifier).loadThreads();
            },
            icon: const Icon(
              Icons.refresh_rounded,
              size: 18,
              color: Colors.white,
            ),
            label: const Text(
              'Try again',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeTokens t) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: _accent(t).withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.forum_outlined,
              size: 46,
              color: _accent(t),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Your conversations start here',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            'Find people, follow each other, and start chatting.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 23),
          FilledButton.icon(
            onPressed: _openSearch,
            style: FilledButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 23,
                vertical: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            icon: const Icon(
              Icons.person_search_rounded,
              size: 19,
              color: Colors.white,
            ),
            label: const Text(
              'Find people',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // CONVERSATION LIST
  // --------------------------------------------------

  Widget _buildConversationList(ThemeTokens t, List<dynamic> items) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(14, 4, 14, 30 + bottomInset),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final thread = items[index];
        final partner = thread.partner;
        final lastMessage = thread.lastMessage;

        return _ConversationTile(
          theme: t,
          name: partner.name,
          avatarUrl: partner.avatarUrl,
          lastMessage: lastMessage?.content ?? 'Start a conversation',
          unreadCount: thread.unreadCount,
          onTap: () {
            HapticFeedback.selectionClick();
            context.push('/social-chat/${partner.id}');
          },
        );
      },
    );
  }
}

// --------------------------------------------------
// HEADER BUTTON
// --------------------------------------------------

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.35),
                ),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 21,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// CONVERSATION TILE
// --------------------------------------------------

class _ConversationTile extends StatelessWidget {
  final ThemeTokens theme;
  final String name;
  final String? avatarUrl;
  final String lastMessage;
  final int unreadCount;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.theme,
    required this.name,
    required this.avatarUrl,
    required this.lastMessage,
    required this.unreadCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnread = unreadCount > 0;

    return Material(
      color: theme.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 13,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: theme.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              _buildAvatar(),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: theme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: hasUnread ? theme.textPrimary : theme.textMuted,
                        fontWeight:
                            hasUnread ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _buildTrailing(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    final hasAvatar = avatarUrl != null && avatarUrl!.isNotEmpty;

    return Container(
      width: 52,
      height: 52,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: _accent(theme).withOpacity(0.25),
          width: 1.5,
        ),
      ),
      child: ClipOval(
        child: hasAvatar
            ? Image.network(
                avatarUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallbackAvatar(),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;

                  return Container(color: theme.surfaceAlt);
                },
              )
            : _fallbackAvatar(),
      ),
    );
  }

  Widget _fallbackAvatar() {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [theme.primary, theme.secondary],
        ),
      ),
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildTrailing() {
    if (unreadCount > 0) {
      return Container(
        constraints: const BoxConstraints(
          minWidth: 24,
          minHeight: 24,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          color: theme.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          unreadCount > 99 ? '99+' : '$unreadCount',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return Icon(
      Icons.chevron_right_rounded,
      color: theme.textMuted,
      size: 22,
    );
  }
}
