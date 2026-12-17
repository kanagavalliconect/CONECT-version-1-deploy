import 'package:flutter/material.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../data/discipline_models.dart';
import '../../data/discipline_repository.dart';

class DisciplineCaseDetailPage extends StatefulWidget {
  final String caseId;
  final String? collegeId;
  final bool canApprove;
  final bool canAppeal;
  final bool canDelete;
  const DisciplineCaseDetailPage({
    super.key,
    required this.caseId,
    this.collegeId,
    this.canApprove = false,
    this.canAppeal = false,
    this.canDelete = false,
  });

  @override
  State<DisciplineCaseDetailPage> createState() =>
      _DisciplineCaseDetailPageState();
}

class _DisciplineCaseDetailPageState extends State<DisciplineCaseDetailPage> {
  DisciplineCase? _c;
  bool _loading = true;
  bool _busy = false;
  bool _replying = false;
  final _replyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final c = await disciplineRepositoryProvider
          .getOne(widget.caseId, overrideCollegeId: widget.collegeId);
      if (mounted) setState(() {
        _c = c;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _review() async {
    final c = _c!;
    final decision = await _choiceSheet('Review decision',
        ['APPROVE', 'REJECT', 'REQUEST_INFO']);
    if (decision == null) return;
    final remarks = await _prompt('Remarks (optional)');
    if (remarks == null) return;
    await _run(() => disciplineRepositoryProvider.review(
        c.id, decision, remarks.isEmpty ? null : remarks,
        overrideCollegeId: widget.collegeId));
  }

  Future<void> _action() async {
    final c = _c!;
    final type = await _choiceSheet('Action type',
        ['WARNING', 'SUSPENSION', 'FINE', 'EXPULSION', 'COUNSELING', 'OTHER']);
    if (type == null) return;
    final details = await _prompt('Details');
    if (details == null) return;
    int? days;
    double? fine;
    if (type == 'SUSPENSION') {
      final d = await _promptNumber('Duration (days)');
      if (d == null) return;
      days = int.tryParse(d);
    }
    if (type == 'FINE') {
      final f = await _promptNumber('Fine amount');
      if (f == null) return;
      fine = double.tryParse(f);
    }
    await _run(() => disciplineRepositoryProvider.addAction(c.id, {
          'type': type,
          if (details.isNotEmpty) 'details': details,
          if (days != null) 'durationDays': days,
          if (fine != null) 'fineAmount': fine,
        }, overrideCollegeId: widget.collegeId));
  }

  Future<void> _close() async {
    final c = _c!;
    await _run(() => disciplineRepositoryProvider
        .close(c.id, overrideCollegeId: widget.collegeId));
  }

  Future<void> _appeal() async {
    final c = _c!;
    final reason = await _prompt('Reason for appeal');
    if (reason == null || reason.isEmpty) return;
    await _run(() => disciplineRepositoryProvider
        .appeal(c.id, reason, overrideCollegeId: widget.collegeId));
  }

  Future<void> _submitReply() async {
    final message = _replyCtrl.text.trim();
    if (message.isEmpty) return;
    final c = _c!;
    setState(() => _replying = true);
    try {
      await disciplineRepositoryProvider.reply(
        c.id,
        message,
        overrideCollegeId: widget.collegeId,
      );
      _replyCtrl.clear();
      await _load();
      if (mounted) _snack('Reply sent');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _replying = false);
    }
  }

  Future<void> _delete() async {
    final c = _c!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Case'),
        content: const Text('Are you sure you want to delete this discipline case? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await disciplineRepositoryProvider.deleteCase(
        c.id,
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) _snack('Case deleted');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _choiceSheet(String title, List<String> opts) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
            ),
            ...opts.map((o) => ListTile(
                  title: Text(o,
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary)),
                  onTap: () => Navigator.pop(context, o),
                )),
          ],
        ),
      ),
    );
  }

  Future<String?> _prompt(String label) async {
    final ctrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(label,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Type here',
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.border)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return res;
  }

  Future<String?> _promptNumber(String label) async {
    final ctrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(label,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'Number',
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.border)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return res;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Case Detail',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : _c == null
              ? const Center(
                  child: Text('Case not found',
                      style: TextStyle(color: AppColors.textMuted)))
              : Column(
                  children: [
                    Expanded(child: _body(_c!)),
                    _replyInput(),
                  ],
                ),
      bottomNavigationBar: (_loading || _c == null) ? null : _actionBar(_c!),
    );
  }

  Widget _actionBar(DisciplineCase c) {
    final actions = <Widget>[];
    if (widget.canApprove) {
      if (c.isPending) {
        actions.add(_actionButton('Review', Icons.fact_check_rounded, _review));
      }
      if (c.status == 'APPROVED' || c.status == 'UNDER_REVIEW') {
        actions.add(
            _actionButton('Action', Icons.gavel_rounded, _action, color: AppColors.danger));
      }
      if (c.status == 'ACTIONED' || c.status == 'APPROVED') {
        actions.add(_actionButton('Close', Icons.done_all_rounded, _close,
            color: AppColors.success));
      }
    } else if (widget.canAppeal && c.canAppeal && c.appeals.isEmpty) {
      actions.add(_actionButton('Appeal', Icons.gpp_maybe_rounded, _appeal,
          color: AppColors.warning));
    }
    if (widget.canDelete) {
      actions.add(_actionButton('Delete', Icons.delete_rounded, _delete,
          color: AppColors.danger));
    }
    if (actions.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(children: actions),
      ),
    );
  }

  Widget _body(DisciplineCase c) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: AppColors.primary.withOpacity(0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(c.status.replaceAll('_', ' '),
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                    ),
                    const Spacer(),
                    Text(c.caseNo,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withOpacity(0.85))),
                  ],
                ),
                const SizedBox(height: 12),
                Text(c.title,
                    style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: Colors.white)),
                const SizedBox(height: 14),
                _heroRow(Icons.person_rounded, c.studentName),
                const SizedBox(height: 8),
                _heroRow(Icons.category_rounded, c.category),
                _heroRow(Icons.warning_amber_rounded, c.severity),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _card('Description', [
            Text(c.description,
                style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: 12),
          _card('Incident', [
            _kv('Place', c.place),
            _kv('When', _fmt(c.incidentDate)),
            if (c.departmentName != null) _kv('Department', c.departmentName!),
          ]),
          if (c.attachmentUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Photos', [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: c.attachmentUrls.map((u) {
                  final fullUrl = u.startsWith('http') ? u : '${DioClient.origin}$u';
                  return GestureDetector(
                    onTap: () => _showImagePopup(fullUrl),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedImage(
                        fullUrl,
                        width: 92,
                        height: 92,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                            width: 92,
                            height: 92,
                            color: AppColors.surfaceAlt,
                            child: const Icon(Icons.broken_image_rounded,
                                color: AppColors.textMuted))),
                    ),
                  );
                }).toList(),
              ),
            ]),
          ],
          if (c.reviews.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Reviews', [
              ...c.reviews.map((r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(r.decision,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary)),
                            const Spacer(),
                            Text(_fmt(r.createdAt),
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                        if ((r.remarks ?? '').isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(r.remarks!,
                              style: const TextStyle(
                                  fontSize: 13, color: AppColors.textPrimary)),
                        ],
                      ],
                    ),
                  )),
            ]),
          ],
          if (c.actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Actions', [
              ...c.actions.map((a) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(a.type,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.danger)),
                            const Spacer(),
                            Text(_fmt(a.decidedAt),
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                        if ((a.details ?? '').isNotEmpty)
                          Text(a.details!,
                              style: const TextStyle(
                                  fontSize: 13, color: AppColors.textPrimary)),
                        if (a.durationDays != null)
                          Text('Duration: ${a.durationDays} days',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted)),
                        if (a.fineAmount != null)
                          Text('Fine: ${a.fineAmount}',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted)),
                      ],
                    ),
                  )),
            ]),
          ],
          if (c.appeals.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Appeals', [
              ...c.appeals.map((ap) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(ap.status,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: ap.status == 'UPHELD'
                                        ? AppColors.danger
                                        : AppColors.success)),
                            const Spacer(),
                            Text(_fmt(ap.createdAt),
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                        Text(ap.reason,
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.textPrimary)),
                      ],
                    ),
                  )),
            ]),
          ],
          if (c.replies.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Replies', [
              ...c.replies.map((r) => _replyTile(r)),
            ]),
          ],
        ],
      ),
    );
  }

  void _showImagePopup(String url) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(0)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Expanded(
              child: InteractiveViewer(
                boundaryMargin: const EdgeInsets.all(0),
                minScale: 0.5,
                maxScale: 3.0,
                child: Center(
                  child: CachedImage(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image_rounded,
                            size: 64, color: Colors.white54),
                        SizedBox(height: 8),
                        Text('Failed to load image',
                            style: TextStyle(color: Colors.white54)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 12, bottom: 8),
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.close_rounded,
                        color: Colors.white, size: 24),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _replyTile(DisciplineReply r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_rounded, color: Colors.white, size: 14)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(r.userName.isNotEmpty ? r.userName : 'Unknown',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary)),
              ),
              const Spacer(),
              Text(_fmt(r.createdAt),
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text(r.message,
              style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  Widget _replyInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _replyCtrl,
                maxLines: 3,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: 'Write a reply...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.primary, width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  filled: true,
                  fillColor: AppColors.surfaceAlt,
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              height: 48,
              child: FilledButton(
                onPressed: _replying ? null : _submitReply,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _replying
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: Colors.white))
                    : const Icon(Icons.send_rounded, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(icon, size: 16, color: Colors.white.withOpacity(0.9)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withOpacity(0.95))),
            ),
          ],
        ),
      );

  Widget _card(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.6)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 90,
                child: Text(k,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted))),
            Expanded(
                child: Text(v,
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary))),
          ],
        ),
      );

  Widget _actionButton(String label, IconData icon, VoidCallback onTap,
          {Color? color}) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton.icon(
            onPressed: _busy ? null : onTap,
            style: FilledButton.styleFrom(
              backgroundColor: color ?? AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: Icon(icon, size: 18),
            label: Text(label,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ),
      );

  String _fmt(String iso) {
    if (iso.isEmpty) return '-';
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year} · $hh:$mm';
  }
}