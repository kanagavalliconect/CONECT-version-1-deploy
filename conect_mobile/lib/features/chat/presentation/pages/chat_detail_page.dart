import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/chat_socket.dart';
import '../providers/chat_provider.dart';

class ChatDetailPage extends ConsumerStatefulWidget {
  final String partnerId;
  final String partnerName;
  final String partnerDetails;

  const ChatDetailPage({
    super.key,
    required this.partnerId,
    required this.partnerName,
    this.partnerDetails = '',
  });

  @override
  ConsumerState<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends ConsumerState<ChatDetailPage> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  bool _sending = false;
  bool _uploadingAttachment = false;
  bool _isTyping = false;

  Timer? _typingTimer;

  dynamic _socket;

  dynamic Function(dynamic)? _messageListener;
  dynamic Function(dynamic)? _typingStartListener;
  dynamic Function(dynamic)? _typingStopListener;
  dynamic Function(dynamic)? _readListener;

  @override
  void initState() {
    super.initState();

    _ctrl.addListener(_onTextChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupSocket();
    });
  }

  Future<void> _setupSocket() async {
    final user = ref.read(authProvider).user;

    if (user == null || !mounted) return;

    try {
      final socket = await ChatSocket.connect(user.id);

      if (!mounted) return;

      _socket = socket;

      _messageListener = (data) {
        if (!mounted || data is! Map) return;

        if (data['senderId'] == widget.partnerId) {
          ref.invalidate(messagesProvider(widget.partnerId));
          ref.invalidate(threadsProvider);
          ref.invalidate(unreadCountProvider);
          _scrollToBottom();
        }
      };

      _typingStartListener = (data) {
        if (!mounted || data is! Map) return;

        if (data['senderId'] == widget.partnerId) {
          ref
              .read(
                typingStateProvider(widget.partnerId).notifier,
              )
              .state = true;
        }
      };

      _typingStopListener = (data) {
        if (!mounted || data is! Map) return;

        if (data['senderId'] == widget.partnerId) {
          ref
              .read(
                typingStateProvider(widget.partnerId).notifier,
              )
              .state = false;
        }
      };

      _readListener = (data) {
        if (!mounted || data is! Map) return;

        if (data['readerId'] == widget.partnerId) {
          ref.invalidate(messagesProvider(widget.partnerId));
        }
      };

      if (_messageListener != null) {
        socket.on('message:new', _messageListener!);
      }
      if (_typingStartListener != null) {
        socket.on('typing:start', _typingStartListener!);
      }
      if (_typingStopListener != null) {
        socket.on('typing:stop', _typingStopListener!);
      }
      if (_readListener != null) {
        socket.on('message:read', _readListener!);
      }
    } catch (e) {
      debugPrint('Chat socket setup error: $e');
    }
  }

  void _onTextChanged() {
    final text = _ctrl.text.trim();

    if (text.isNotEmpty && !_isTyping) {
      _isTyping = true;

      _socket?.emit('typing:start', {
        'receiverId': widget.partnerId,
      });
    }

    _typingTimer?.cancel();

    _typingTimer = Timer(const Duration(seconds: 2), () {
      if (_isTyping) {
        _isTyping = false;

        _socket?.emit('typing:stop', {
          'receiverId': widget.partnerId,
        });
      }
    });
  }

  void _stopTyping() {
    _typingTimer?.cancel();

    if (_isTyping) {
      _isTyping = false;

      _socket?.emit('typing:stop', {
        'receiverId': widget.partnerId,
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;

      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send({List<ChatAttachment> attachments = const []}) async {
    final text = _ctrl.text.trim();

    if ((text.isEmpty && attachments.isEmpty) || _sending) return;

    setState(() => _sending = true);

    try {
      await ref.read(chatRepoProvider).sendMessage(
            widget.partnerId,
            text,
            attachments: attachments,
          );

      if (!mounted) return;

      _ctrl.clear();
      _stopTyping();

      // REST creates the message.
      // The backend must broadcast the saved message.
      // Do not emit message:send from Flutter.

      ref.invalidate(messagesProvider(widget.partnerId));
      ref.invalidate(threadsProvider);
      ref.invalidate(unreadCountProvider);

      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _pickAndSendAttachment() async {
    if (_sending || _uploadingAttachment) return;
    final result = await FilePicker.pickFiles(
      allowMultiple: true,
      withData: kIsWeb,
      type: FileType.any,
    );
    if (result == null || result.files.isEmpty || !mounted) return;
    final supportedFiles = result.files.where((file) {
      final extension = file.extension?.toLowerCase();
      return extension == 'pdf' ||
          const {'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'}
              .contains(extension) ||
          const {'mp4', 'mov', 'webm', 'avi', 'm4v', 'mkv'}.contains(extension);
    }).toList();
    if (supportedFiles.length != result.files.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a PDF, image, or video file.')),
      );
      return;
    }
    setState(() => _uploadingAttachment = true);
    try {
      final attachments = <ChatAttachment>[];
      for (final file in supportedFiles) {
        attachments.add(await ref
            .read(chatRepoProvider)
            .uploadAttachment(widget.partnerId, file));
      }
      if (!mounted) return;
      await _send(attachments: attachments);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not upload attachment: $error'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAttachment = false);
    }
  }

  @override
  void dispose() {
    _stopTyping();

    if (_socket != null) {
      if (_messageListener != null) {
        _socket.off('message:new', _messageListener);
      }

      if (_typingStartListener != null) {
        _socket.off('typing:start', _typingStartListener);
      }

      if (_typingStopListener != null) {
        _socket.off('typing:stop', _typingStopListener);
      }

      if (_readListener != null) {
        _socket.off('message:read', _readListener);
      }
    }

    _typingTimer?.cancel();
    _ctrl.removeListener(_onTextChanged);
    _ctrl.dispose();
    _scroll.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final messagesAsync = ref.watch(messagesProvider(widget.partnerId));
    final isTyping = ref.watch(typingStateProvider(widget.partnerId));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/chat');
            }
          },
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Text(
                widget.partnerName.isNotEmpty
                    ? widget.partnerName[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.partnerName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    isTyping
                        ? 'typing…'
                        : (widget.partnerDetails.isEmpty
                            ? 'Messages'
                            : widget.partnerDetails),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withOpacity(0.8),
                      fontStyle: isTyping ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: AppColors.danger,
                        size: 42,
                      ),
                      const SizedBox(height: 12),
                      Text('$e'),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => ref.invalidate(
                          messagesProvider(widget.partnerId),
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      'Say hello 👋\nStart the conversation',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.8,
                        color: AppColors.textMuted,
                      ),
                    ),
                  );
                }

                _scrollToBottom();

                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (_, i) {
                    final message = messages[i];
                    final isMine = message.senderId == user?.id;

                    return _buildMessageBubble(
                      message,
                      isMine,
                    );
                  },
                );
              },
            ),
          ),
          Container(
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 8,
              bottom: MediaQuery.of(context).viewInsets.bottom + 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLength: 2000,
                      maxLines: 4,
                      minLines: 1,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: 'Type a message...',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (!widget.partnerId.startsWith('SCHOOL:') &&
                      !widget.partnerId.startsWith('COLLEGE:'))
                    IconButton(
                      tooltip: 'Attach PDF, image, or video',
                      onPressed: _sending || _uploadingAttachment
                          ? null
                          : _pickAndSendAttachment,
                      icon: _uploadingAttachment
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.attach_file_rounded),
                    ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sending ? null : _send,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _sending
                            ? AppColors.textMuted
                            : Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: _sending
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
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

  Widget _buildMessageBubble(
    MessageModel message,
    bool isMine,
  ) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (message.content.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isMine
                      ? Theme.of(context).colorScheme.primary
                      : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isMine ? 16 : 4),
                    bottomRight: Radius.circular(isMine ? 4 : 16),
                  ),
                  border: isMine
                      ? null
                      : Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant),
                ),
                child: Text(
                  message.content,
                  style: TextStyle(
                    color: isMine
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            for (final attachment in message.attachments)
              _buildAttachment(attachment, isMine),
            Padding(
              padding: const EdgeInsets.only(
                top: 4,
                left: 4,
                right: 4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormat('hh:mm a').format(message.createdAt),
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.readAt != null
                          ? Icons.done_all_rounded
                          : Icons.done_rounded,
                      size: 14,
                      color: message.readAt != null
                          ? Theme.of(context).colorScheme.primary
                          : AppColors.textMuted,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachment(ChatAttachment attachment, bool isMine) {
    final isImage = attachment.mimeType.startsWith('image/');
    return InkWell(
      onTap: () => launchUrl(Uri.parse(attachment.url),
          mode: LaunchMode.externalApplication),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.62,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isMine ? Colors.white.withOpacity(0.14) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: isMine
              ? null
              : Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  attachment.url,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 80,
                    child: Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              )
            else
              Row(
                children: [
                  Icon(
                    attachment.mimeType.startsWith('video/')
                        ? Icons.play_circle_outline_rounded
                        : Icons.picture_as_pdf_outlined,
                    color: isMine
                        ? Colors.white
                        : Theme.of(context).colorScheme.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      attachment.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: isMine
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface),
                    ),
                  ),
                ],
              ),
            if (isImage) ...[
              const SizedBox(height: 5),
              Text(
                attachment.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: isMine
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
