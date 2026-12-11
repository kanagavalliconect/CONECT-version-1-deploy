import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/social_chat_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/social_message_model.dart';
import '../../data/services/social_chat_socket_service.dart';

// >>> REQUIRED: replace this line with the file that defines
// >>> `themeTokensProvider` (VS Code: Ctrl+Shift+F, search "themeTokensProvider").
// >>> Use the package form, e.g. 'package:conect_mobile/<real/path>.dart'.
import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/app_colors.dart';

// ------------------------------------------------------------
// THEME ADAPTER
// ------------------------------------------------------------
// The ONLY place that knows how ThemeTokens fields are named. If your
// ThemeTokens uses different field names, change the lambdas in
// `_Palette.from`. Every lookup is guarded, so a missing token falls back
// to the corporate default instead of crashing.

Color get _fallbackPrimary => AppColors.primary;
const Color _fallbackBackground = Color(0xFFF7F8FA);
const Color _fallbackSurface = Colors.white;
const Color _fallbackText = Color(0xFF202124);
const Color _fallbackSecondaryText = Color(0xFF747B87);
const Color _fallbackBorder = Color(0xFFE8E8EC);

Color _tok(dynamic Function() read, Color fallback) {
  try {
    final value = read();
    return value is Color ? value : fallback;
  } catch (_) {
    return fallback;
  }
}

class _Palette {
  final Color primary;
  final Color onPrimary;
  final Color background;
  final Color surface;
  final Color text;
  final Color secondaryText;
  final Color border;
  final Color softPrimary;
  final Color connected;
  final Color connecting;

  _Palette({
    required this.primary,
    required this.onPrimary,
    required this.background,
    required this.surface,
    required this.text,
    required this.secondaryText,
    required this.border,
    required this.softPrimary,
    required this.connected,
    required this.connecting,
  });

  factory _Palette.from(dynamic raw) {
    // themeTokensProvider may expose ThemeTokens directly or an AsyncValue.
    dynamic t = raw;
    if (raw is AsyncValue) t = raw.value;

    final primary = _tok(() => t.primary, _fallbackPrimary);

    return _Palette(
      primary: primary,
      onPrimary: _tok(() => t.onPrimary, Colors.white),
      background: _tok(() => t.background, _fallbackBackground),
      surface: _tok(() => t.surface, _fallbackSurface),
      text: _tok(() => t.textPrimary, _fallbackText),
      secondaryText: _tok(() => t.textSecondary, _fallbackSecondaryText),
      border: _tok(() => t.border, _fallbackBorder),
      softPrimary: primary.withOpacity(0.08),
      connected: const Color(0xFF36845B),
      connecting: const Color(0xFFE0A030),
    );
  }
}

// ------------------------------------------------------------
// PAGE
// ------------------------------------------------------------

class SocialConversationPage extends ConsumerStatefulWidget {
  final String partnerId;

  /// false (default): the parent shell already renders the AppBar/drawer, so
  /// this page renders NO Scaffold/AppBar/Drawer — only its body. This removes
  /// the duplicate header.
  ///
  /// true: use only if this route is mounted OUTSIDE the shell. The page then
  /// owns one AppBar and shows a hamburger (opens the shell drawer through
  /// the nearest Scaffold) or a back arrow (when the route can pop).
  final bool ownsHeader;

  const SocialConversationPage({
    super.key,
    required this.partnerId,
    this.ownsHeader = false,
  });

  @override
  ConsumerState<SocialConversationPage> createState() =>
      _SocialConversationPageState();
}

class _SocialConversationPageState
    extends ConsumerState<SocialConversationPage> {
  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  final FocusNode _messageFocusNode = FocusNode();

  late final SocialChatSocketService _socketService;

  bool _sending = false;
  bool _socketReady = false;
  bool _messageFocused = false;

  @override
  void initState() {
    super.initState();

    _socketService = SocialChatSocketService();

    _messageFocusNode.addListener(_handleFocusChange);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      await ref
          .read(socialMessagesProvider(widget.partnerId).notifier)
          .loadMessages();

      if (!mounted) return;

      await ref
          .read(socialMessagesProvider(widget.partnerId).notifier)
          .markRead();

      if (!mounted) return;

      await _connectSocket();
      _scrollToBottom();
    });
  }

  void _handleFocusChange() {
    if (!mounted) return;

    setState(() {
      _messageFocused = _messageFocusNode.hasFocus;
    });
  }

  Future<void> _connectSocket() async {
    try {
      await _socketService.connect();

      if (!mounted) return;

      _socketService.onNewMessage(_handleNewMessage);
      _socketService.onMessageRead(_handleMessageRead);

      setState(() => _socketReady = true);
    } catch (error) {
      debugPrint('Social chat socket setup failed: $error');
    }
  }

  void _handleNewMessage(dynamic data) {
    if (!mounted || data is! Map) return;

    final json = Map<String, dynamic>.from(data);
    final senderId = json['senderId']?.toString();
    final receiverId = json['receiverId']?.toString();

    final isCurrentConversation =
        (senderId == widget.partnerId) || (receiverId == widget.partnerId);

    if (!isCurrentConversation) return;

    final message = SocialMessageModel.fromJson(json);

    ref
        .read(socialMessagesProvider(widget.partnerId).notifier)
        .addMessage(message);

    if (senderId == widget.partnerId) {
      ref
          .read(socialMessagesProvider(widget.partnerId).notifier)
          .markRead()
          .then((_) {
        if (mounted) {
          _scrollToBottom();
        }
      }).catchError((error) {
        debugPrint('Unable to mark incoming message read: $error');
      });
    } else {
      _scrollToBottom();
    }
  }

  void _handleMessageRead(dynamic data) {
    if (!mounted || data is! Map) return;

    final json = Map<String, dynamic>.from(data);
    final readerId = json['readerId']?.toString();

    if (readerId != widget.partnerId) return;

    final readAt = DateTime.tryParse(
      json['readAt']?.toString() ?? '',
    );

    if (readAt == null) return;

    ref
        .read(socialMessagesProvider(widget.partnerId).notifier)
        .markOutgoingMessagesRead(readAt);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();

    if (content.isEmpty || _sending) return;

    setState(() => _sending = true);

    try {
      await ref
          .read(socialMessagesProvider(widget.partnerId).notifier)
          .sendMessage(content);

      _messageController.clear();
      _scrollToBottom();
    } catch (error) {
      if (mounted) {
        final palette = _Palette.from(ref.read(themeTokensProvider));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to send message: $error',
              style: TextStyle(color: palette.onPrimary),
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: palette.primary,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  void dispose() {
    _socketService.removeNewMessageListener();
    _socketService.removeMessageReadListener();
    _socketService.dispose();

    _messageFocusNode.removeListener(_handleFocusChange);
    _messageFocusNode.dispose();

    _messageController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _Palette.from(ref.watch(themeTokensProvider));

    final messagesState = ref.watch(socialMessagesProvider(widget.partnerId));

    final currentUserId = ref.watch(authProvider).user?.id;

    final content = Column(
      children: [
        // When the shell owns the header, show connection state in a slim
        // status row (not a second header).
        if (!widget.ownsHeader)
          _StatusRow(palette: palette, connected: _socketReady),
        Expanded(
          child: messagesState.when(
            loading: () => _LoadingState(palette: palette),
            error: (error, stackTrace) => _ErrorState(
              palette: palette,
              error: error,
              onRetry: () => ref
                  .read(socialMessagesProvider(widget.partnerId).notifier)
                  .loadMessages(),
            ),
            data: (messages) {
              if (messages.isEmpty) {
                return _EmptyConversationState(palette: palette);
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final horizontalPadding = width > 700 ? 24.0 : 14.0;
                  final contentWidth = math.min(width, 900.0);
                  final maxBubbleWidth = math.min(
                      520.0, (contentWidth - horizontalPadding * 2) * 0.82);

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: ListView.builder(
                        controller: _scrollController,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                          vertical: 18,
                        ),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[index];

                          final isMine = currentUserId != null &&
                              message.senderId == currentUserId;

                          return _MessageBubble(
                            key: ValueKey(
                              '${message.senderId}_${message.createdAt.microsecondsSinceEpoch}_$index',
                            ),
                            palette: palette,
                            message: message,
                            isMine: isMine,
                            maxWidth: maxBubbleWidth,
                          );
                        },
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        _buildMessageComposer(palette),
      ],
    );

    if (!widget.ownsHeader) {
      // Parent shell provides Scaffold, AppBar and drawer. No nested Scaffold.
      return Material(color: palette.background, child: content);
    }

    return Scaffold(
      backgroundColor: palette.background,
      resizeToAvoidBottomInset: true,
      appBar: _buildOwnedAppBar(palette),
      body: content,
    );
  }

  // Only used when `ownsHeader` is true. Exactly one leading button is shown.
  PreferredSizeWidget _buildOwnedAppBar(_Palette palette) {
    final canGoBack = Navigator.of(context).canPop();

    return AppBar(
      backgroundColor: palette.primary,
      foregroundColor: palette.onPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.black.withOpacity(0.15),
      centerTitle: false,
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
      ),
      leading: canGoBack
          ? IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.arrow_back_rounded, color: palette.onPrimary),
            )
          : IconButton(
              tooltip: 'Open menu',
              onPressed: () => Scaffold.maybeOf(context)?.openDrawer(),
              icon: Icon(Icons.menu_rounded, color: palette.onPrimary),
            ),
      title: Text(
        'CONECT  ·  Social Chat',
        style: TextStyle(
          color: palette.onPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Center(
            child: _ConnectionBadge(
              palette: palette,
              connected: _socketReady,
              onDark: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMessageComposer(_Palette palette) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: palette.background,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _messageFocused
                              ? palette.primary
                              : palette.border,
                          width: _messageFocused ? 1.5 : 1,
                        ),
                      ),
                      child: TextField(
                        controller: _messageController,
                        focusNode: _messageFocusNode,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        cursorColor: palette.primary,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 14,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Write a message...',
                          hintStyle: TextStyle(
                            color: palette.secondaryText,
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 17,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        onTap: _sending ? null : _sendMessage,
                        borderRadius: BorderRadius.circular(15),
                        splashColor: palette.onPrimary.withOpacity(0.2),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: _sending
                                ? SizedBox(
                                    key: const ValueKey('sending'),
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: palette.onPrimary,
                                    ),
                                  )
                                : Icon(
                                    Icons.send_rounded,
                                    key: const ValueKey('send'),
                                    color: palette.onPrimary,
                                    size: 21,
                                  ),
                          ),
                        ),
                      ),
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
}

// ------------------------------------------------------------
// CONNECTION STATUS
// ------------------------------------------------------------

class _ConnectionBadge extends StatelessWidget {
  final _Palette palette;
  final bool connected;
  final bool onDark;

  const _ConnectionBadge({
    required this.palette,
    required this.connected,
    required this.onDark,
  });

  @override
  Widget build(BuildContext context) {
    final dotColor = connected ? palette.connected : palette.connecting;
    final label = connected ? 'Connected' : 'Connecting...';
    final textColor = onDark ? palette.onPrimary : palette.secondaryText;

    return Tooltip(
      message: connected ? 'Socket connected' : 'Socket not connected',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: onDark
                    ? palette.onPrimary.withOpacity(0.6)
                    : palette.surface,
                width: 1,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final _Palette palette;
  final bool connected;

  const _StatusRow({required this.palette, required this.connected});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          Icon(Icons.forum_outlined, size: 18, color: palette.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Conversation',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _ConnectionBadge(
            palette: palette,
            connected: connected,
            onDark: false,
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// MESSAGE BUBBLE
// ------------------------------------------------------------

class _MessageBubble extends StatelessWidget {
  final _Palette palette;
  final SocialMessageModel message;
  final bool isMine;
  final double maxWidth;

  const _MessageBubble({
    super.key,
    required this.palette,
    required this.message,
    required this.isMine,
    required this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final time = '${message.createdAt.hour.toString().padLeft(2, '0')}:'
        '${message.createdAt.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isMine ? palette.primary : palette.surface,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(17),
              topRight: const Radius.circular(17),
              bottomLeft: Radius.circular(isMine ? 17 : 5),
              bottomRight: Radius.circular(isMine ? 5 : 17),
            ),
            border: isMine
                ? null
                : Border.all(
                    color: Color.lerp(
                          palette.border,
                          palette.surface,
                          0.35,
                        ) ??
                        palette.border,
                  ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.035),
                blurRadius: 7,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.content,
                style: TextStyle(
                  color: isMine ? palette.onPrimary : palette.text,
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                time,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: isMine
                      ? palette.onPrimary.withOpacity(0.8)
                      : palette.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// EMPTY CONVERSATION STATE
// ------------------------------------------------------------

class _EmptyConversationState extends StatelessWidget {
  final _Palette palette;

  const _EmptyConversationState({required this.palette});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: palette.softPrimary,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 44,
                color: palette.primary,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Start a conversation',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.text,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Send your first message.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.secondaryText,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// LOADING STATE
// ------------------------------------------------------------

class _LoadingState extends StatelessWidget {
  final _Palette palette;

  const _LoadingState({required this.palette});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              color: palette.primary,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Loading conversation...',
            style: TextStyle(
              color: palette.secondaryText,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// ERROR STATE
// ------------------------------------------------------------

class _ErrorState extends StatelessWidget {
  final _Palette palette;
  final Object error;
  final VoidCallback onRetry;

  const _ErrorState({
    required this.palette,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: palette.softPrimary,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  color: palette.primary,
                  size: 41,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Unable to load messages',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                error.toString(),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.secondaryText,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 47,
                child: FilledButton.icon(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: palette.onPrimary,
                    size: 19,
                  ),
                  label: Text(
                    'Try again',
                    style: TextStyle(
                      color: palette.onPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
