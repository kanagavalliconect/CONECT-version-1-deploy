import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';

class PostCard extends StatefulWidget {
  final String postId; // ✅ NEW — needed for report API
  final String author;
  final String? schoolName;
  final String time;
  final String title;
  final String content;
  final String hashtags;
  final int claps;
  final int comments;
  final bool isOwnPost; // ✅ NEW — hide report option for own posts

  const PostCard({
    super.key,
    required this.postId,
    required this.author,
    required this.time,
    required this.title,
    required this.content,
    this.schoolName,
    required this.hashtags,
    required this.claps,
    required this.comments,
    this.isOwnPost = false,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late int _claps = widget.claps;
  bool _clapped = false;
  bool _expanded = false;

  void _toggleClap() {
    setState(() {
      _clapped = !_clapped;
      _claps = _clapped ? widget.claps + 1 : widget.claps;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: ConectCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author row
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor:
                      Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  child: Text(
                    widget.author.substring(0, 1),
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(widget.author,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(width: 4),
                          Icon(Icons.verified,
                              color: Theme.of(context).colorScheme.primary,
                              size: 14),
                        ],
                      ),
                      Row(
                        children: [
                          if (widget.schoolName != null) ...[
                            Text(widget.schoolName!,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(width: 6),
                            Text('·',
                                style: TextStyle(
                                    color: AppColors.textMuted, fontSize: 11)),
                            const SizedBox(width: 6),
                          ],
                          Text(widget.time,
                              style: TextStyle(
                                  color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),

                // ✅ REPLACED IconButton with PopupMenuButton
                PopupMenuButton<String>(
                  icon:
                      Icon(Icons.more_horiz, color: AppColors.textMuted),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  onSelected: (value) {
                    HapticFeedback.selectionClick();
                    switch (value) {
                      case 'save':
                        _showSnack(context, 'Post saved');
                        break;
                      case 'copy':
                        Clipboard.setData(ClipboardData(
                            text: 'conect://post/${widget.postId}'));
                        _showSnack(context, 'Link copied');
                        break;
                      case 'share':
                        Share.share(
                            'Check out this post on Conect: conect://post/${widget.postId}');
                        break;
                      case 'report':
                        _showReportDialog(context);
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'save',
                      child: const Row(children: [
                        const Icon(Icons.bookmark_outline, size: 18),
                        const SizedBox(width: 10),
                        const Text('Save'),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: const Row(children: [
                        const Icon(Icons.link, size: 18),
                        const SizedBox(width: 10),
                        const Text('Copy link'),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'share',
                      child: const Row(children: [
                        const Icon(Icons.share_outlined, size: 18),
                        const SizedBox(width: 10),
                        const Text('Share'),
                      ]),
                    ),
                    if (!widget.isOwnPost)
                      const PopupMenuItem(
                        value: 'report',
                        child: const Row(children: [
                          const Icon(Icons.flag_outlined,
                              size: 18, color: Colors.red),
                          const SizedBox(width: 10),
                          const Text('Report',
                              style: const TextStyle(color: Colors.red)),
                        ]),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),

            // TITLE pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                widget.title,
                style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.content,
              maxLines: _expanded ? null : 3,
              overflow: _expanded ? null : TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Theme.of(context).colorScheme.onSurface),
            ),
            if (widget.content.length > 140)
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _expanded ? 'Read less' : 'Read more',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text(widget.hashtags,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13)),
            const SizedBox(height: 14),
            Divider(
                color: Theme.of(context).colorScheme.outlineVariant, height: 1),
            const SizedBox(height: 6),

            // Action row
            Row(
              children: [
                _action(
                  icon: _clapped ? Icons.pan_tool : Icons.pan_tool_outlined,
                  label: '$_claps',
                  color: _clapped ? AppColors.orange : AppColors.textMuted,
                  onTap: _toggleClap,
                  filled: _clapped,
                ),
                const SizedBox(width: 4),
                _action(
                  icon: Icons.mode_comment_outlined,
                  label: '${widget.comments}',
                  color: AppColors.textMuted,
                  onTap: () => _showComments(context),
                ),
                const SizedBox(width: 4),
                _action(
                  icon: Icons.share_outlined,
                  label: 'Circulate',
                  color: AppColors.textMuted,
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // REPORT DIALOG
  // ─────────────────────────────────────────────────────────────
  Future<void> _showReportDialog(BuildContext context) async {
    const reasons = <String, String>{
      'OFFENSIVE': 'Offensive or inappropriate content',
      'HARASSMENT': 'Harassment or bullying',
      'HATE_SPEECH': 'Hate speech or discrimination',
      'FAKE': 'Fake news or misleading information',
      'SPAM': 'Spam or repeated advertisements',
      'IMPERSONATION': 'Fake account or impersonation',
      'THREATS': 'Threats or abusive language',
      'EXPLICIT': 'Sexual or explicit content',
      'VIOLENCE': 'Violence or dangerous content',
      'PRIVACY': 'Personal info shared without consent',
      'COPYRIGHT': 'Copyright violation',
      'OTHER': 'Other',
    };

    String? selected;
    final detailsCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Report Post',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Help us understand what\'s wrong. Your report is confidential and the reported user will not know who reported them.',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  ...reasons.entries.map((entry) => RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: entry.key,
                        groupValue: selected,
                        onChanged: (v) => setDialogState(() => selected = v),
                        title: Text(entry.value,
                            style: const TextStyle(fontSize: 13)),
                      )),
                  const SizedBox(height: 12),
                  TextField(
                    controller: detailsCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Additional details (optional)',
                      hintText: 'Explain what happened…',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  selected == null ? null : () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true || selected == null) return;

    try {
      final res = await DioClient.instance.client.post(
        '/posts/${widget.postId}/report',
        data: {'reason': selected, 'details': detailsCtrl.text.trim()},
      );
      final ref = res.data['referenceId'] ?? '';
      final already = res.data['alreadyReported'] == true;

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              already
                  ? 'You already reported this post (Ref: $ref)'
                  : 'Report submitted successfully. Reference: $ref',
            ),
            backgroundColor: already ? AppColors.warning : AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit report: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  void _showSnack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.success),
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }

  void _showComments(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius:
              const BorderRadius.vertical(top: const Radius.circular(24))),
      builder: (_) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2))),
              const Padding(
                padding: const EdgeInsets.all(16),
                child: const Text('Comments (32)',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              Expanded(
                child: Center(
                    child: Text('No comments yet — be the first!',
                        style: TextStyle(color: AppColors.textMuted))),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Expanded(
                        child: const TextField(
                            decoration: const InputDecoration(
                                hintText: 'Add a comment...',
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14)))),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle),
                      child: IconButton(
                          icon: const Icon(Icons.send,
                              color: Colors.white, size: 18),
                          onPressed: () => Navigator.pop(context)),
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
}
