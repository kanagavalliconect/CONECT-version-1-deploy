import 'package:flutter/material.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../data/parent_repository.dart';

class ParentDisciplineDetailPage extends StatefulWidget {
  final String caseId;
  final String? childId;
  final String childName;

  const ParentDisciplineDetailPage({
    super.key,
    required this.caseId,
    this.childId,
    required this.childName,
  });

  @override
  State<ParentDisciplineDetailPage> createState() => _ParentDisciplineDetailPageState();
}

class _ParentDisciplineDetailPageState extends State<ParentDisciplineDetailPage> {
  Map<String, dynamic>? _case;
  List<Map<String, dynamic>> _replies = [];
  bool _loading = true;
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
      final caseData = await parentRepositoryProvider.disciplineDetail(
        widget.caseId,
        childId: widget.childId,
      );
      final replies = await parentRepositoryProvider.getDisciplineReplies(
        widget.caseId,
        childId: widget.childId,
      );
      if (mounted) setState(() {
        _case = caseData;
        _replies = replies;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _submitReply() async {
    final message = _replyCtrl.text.trim();
    if (message.isEmpty) return;

    setState(() => _replying = true);
    try {
      await parentRepositoryProvider.addDisciplineReply(
        widget.caseId,
        message,
        childId: widget.childId,
      );
      _replyCtrl.clear();
      await _load(); // Reload to show the new reply
      if (mounted) _snack('Reply sent successfully');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _replying = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Discipline Case',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _case == null
              ? const Center(
                  child: Text('Case not found',
                      style: TextStyle(color: AppColors.textMuted)))
              : SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                          child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _caseHeader(_case!),
                            const SizedBox(height: 16),
                            _card('Description', [
                              Text(_case!['description']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: AppColors.textPrimary)),
                            ]),
                            const SizedBox(height: 12),
                            _card('Incident Details', [
                              _kv('Place', _case!['place']?.toString() ?? '-'),
                              _kv('Date', _fmt(_case!['incidentDate']?.toString() ?? '')),
                              if (_case!['departmentName'] != null)
                                _kv('Department', _case!['departmentName']!.toString()),
                            ]),
                            if ((_case!['attachmentUrls'] as List?)?.isNotEmpty ?? false) ...[
                              const SizedBox(height: 12),
                              _card('Attachments', [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: (_case!['attachmentUrls'] as List)
                                      .map((u) => ClipRRect(
                                            borderRadius: BorderRadius.circular(10),
                                            child: CachedImage(
                                                u.toString().startsWith('http')
                                                    ? u.toString()
                                                    : '${DioClient.origin}$u',
                                                width: 92,
                                                height: 92,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => Container(
                                                    width: 92,
                                                    height: 92,
                                                    color: AppColors.surfaceAlt,
                                                    child: const Icon(Icons.broken_image_rounded,
                                                        color: AppColors.textMuted))),
                                          ))
                                      .toList(),
                                ),
                              ]),
                            ],
                            if ((_case!['reviews'] as List?)?.isNotEmpty ?? false) ...[
                              const SizedBox(height: 12),
                              _card('Teacher/Administrator Reviews', [
                                ...(_case!['reviews'] as List).map((r) => Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(r['decision']?.toString() ?? '',
                                                  style: const TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppColors.primary)),
                                              const Spacer(),
                                              Text(_fmt(r['createdAt']?.toString() ?? ''),
                                                  style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppColors.textMuted)),
                                            ],
                                          ),
                                          if ((r['remarks']?.toString() ?? '').isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(r['remarks']!.toString(),
                                                style: const TextStyle(
                                                    fontSize: 13, color: AppColors.textPrimary)),
                                          ],
                                        ],
                                      ),
                                    )),
                              ]),
                            ],
                            if ((_case!['actions'] as List?)?.isNotEmpty ?? false) ...[
                              const SizedBox(height: 12),
                              _card('Actions Taken', [
                                ...(_case!['actions'] as List).map((a) => Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(a['type']?.toString() ?? '',
                                                  style: const TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppColors.danger)),
                                              const Spacer(),
                                              Text(_fmt(a['decidedAt']?.toString() ?? ''),
                                                  style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppColors.textMuted)),
                                            ],
                                          ),
                                          if ((a['details']?.toString() ?? '').isNotEmpty)
                                            Text(a['details']!.toString(),
                                                style: const TextStyle(
                                                    fontSize: 13, color: AppColors.textPrimary)),
                                          if (a['durationDays'] != null)
                                            Text('Duration: ${a['durationDays']} days',
                                                style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.textMuted)),
                                          if (a['fineAmount'] != null)
                                            Text('Fine: ${a['fineAmount']}',
                                                style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.textMuted)),
                                        ],
                                      ),
                                    )),
                              ]),
                            ],
                            if ((_case!['appeals'] as List?)?.isNotEmpty ?? false) ...[
                              const SizedBox(height: 12),
                              _card('Appeals', [
                                ...(_case!['appeals'] as List).map((ap) => Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(ap['status']?.toString() ?? '',
                                                  style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: ap['status'] == 'UPHELD'
                                                          ? AppColors.danger
                                                          : AppColors.success)),
                                              const Spacer(),
                                              Text(_fmt(ap['createdAt']?.toString() ?? ''),
                                                  style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppColors.textMuted)),
                                            ],
                                          ),
                                          Text(ap['reason']?.toString() ?? '',
                                              style: const TextStyle(
                                                  fontSize: 13, color: AppColors.textPrimary)),
                                        ],
                                      ),
                                    )),
                              ]),
                            ],
                            if (_replies.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _card('Parent Replies', [
                                ..._replies.map((r) => _replyTile(r)),
                              ]),
                            ],
                          ],
                        ),
                      ),
                    ),
                    _replyInput(),
                  ],
                ),
          ),
    );
  }

  Widget _caseHeader(Map<String, dynamic> c) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.25),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_statusLabel(c['status']?.toString() ?? ''),
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ),
              const Spacer(),
              Text(c['caseNo']?.toString() ?? '',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85))),
            ],
          ),
          const SizedBox(height: 12),
          Text(c['title']?.toString() ?? '',
              style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: Colors.white)),
          const SizedBox(height: 14),
          _heroRow(Icons.person_rounded, widget.childName),
          const SizedBox(height: 8),
          _heroRow(Icons.category_rounded, c['category']?.toString() ?? 'GENERAL'),
          _heroRow(Icons.warning_amber_rounded, c['severity']?.toString() ?? 'LOW'),
        ],
      ),
    );
  }

  Widget _replyTile(Map<String, dynamic> r) {
    final isParent = r['userId']?.toString() != '';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isParent ? AppColors.primary.withValues(alpha: 0.06) : AppColors.success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isParent ? AppColors.primary.withValues(alpha: 0.2) : AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isParent ? AppColors.primary : AppColors.success,
                  shape: BoxShape.circle,
                ),
                child: Icon(isParent ? Icons.person_rounded : Icons.school_rounded,
                    color: Colors.white, size: 14),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(isParent ? 'Parent' : 'Teacher/Admin',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isParent ? AppColors.primary : AppColors.success)),
              ),
              const Spacer(),
              Text(_fmt(r['createdAt']?.toString() ?? ''),
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text(r['message']?.toString() ?? '',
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
                  hintText: 'Write your reply... (e.g., "I noted today my son will come in clean dress code tomorrow")',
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
            Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.9)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.95))),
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

  String _fmt(String iso) {
    if (iso.isEmpty) return '-';
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year} \u00b7 $hh:$mm';
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'SUBMITTED':
        return 'Submitted';
      case 'UNDER_REVIEW':
        return 'Under Review';
      case 'REQUEST_INFO':
        return 'Info Requested';
      case 'APPROVED':
        return 'Approved';
      case 'ACTIONED':
        return 'Action Taken';
      case 'REJECTED':
        return 'Rejected';
      case 'CLOSED':
        return 'Closed';
      case 'APPEALED':
        return 'Appealed';
      default:
        return s;
    }
  }
}