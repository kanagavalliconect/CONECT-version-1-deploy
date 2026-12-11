import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/records_models.dart';
import '../../data/records_repository.dart';
import '../providers/records_providers.dart';

/// College-admin screen to manage configurable Fee Heads and Scholarships.
/// Backed by `/api/fee-heads`. Pass [collegeId] only for SUPER_ADMIN override.
class FeeHeadsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const FeeHeadsPage({super.key, this.collegeId});

  @override
  ConsumerState<FeeHeadsPage> createState() => _FeeHeadsPageState();
}

class _FeeHeadsPageState extends ConsumerState<FeeHeadsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  String? get _cid => (widget.collegeId != null && widget.collegeId!.isNotEmpty)
      ? widget.collegeId
      : null;

  @override
  void initState() {
    super.initState();
    _tab.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(feeHeadsProvider(_cid));
    await ref.read(feeHeadsProvider(_cid).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(feeHeadsProvider(_cid));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Fee Heads & Scholarships',
            style: TextStyle(fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: const [
            Tab(text: 'Fee Heads'),
            Tab(text: 'Scholarships'),
          ],
        ),
      ),
      body: Stack(
        children: [
          async.when(
            loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
            error: (e, _) =>
                _ErrorRetry(onRetry: _refresh, message: e.toString()),
            data: (data) => TabBarView(
              controller: _tab,
              children: [
                _HeadsTab(
                  heads: data.heads,
                  onChanged: _refresh,
                  collegeId: _cid,
                ),
                _ScholarshipsTab(
                  scholarships: data.scholarships,
                  onChanged: _refresh,
                  collegeId: _cid,
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab.index == 0 ? 'Fee Head' : 'Scholarship',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => _tab.index == 0
                      ? const _HeadDialog()
                      : const _ScholarshipDialog(),
                );
                if (ok == true) await _refresh();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HeadsTab extends StatelessWidget {
  final List<FeeHead> heads;
  final Future<void> Function() onChanged;
  final String? collegeId;
  const _HeadsTab({
    required this.heads,
    required this.onChanged,
    required this.collegeId,
  });

  @override
  Widget build(BuildContext context) {
    if (heads.isEmpty) {
      return const _EmptyState(
        icon: Icons.receipt_long_rounded,
        title: 'No fee heads yet',
        subtitle: 'Add a fee head to start structuring fees.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: heads.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final h = heads[i];
        return _RecordCard(
          child: Row(
            children: [
              _LeadingIcon(icon: Icons.label_rounded, active: h.isActive),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(h.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        _Pill(text: h.code, color: AppColors.accent),
                        const SizedBox(width: 6),
                        _Pill(
                          text: h.recurring ? 'Recurring' : 'One-time',
                          color: h.recurring
                              ? AppColors.success
                              : AppColors.textMuted,
                        ),
                        if (!h.isActive) ...[
                          const SizedBox(width: 6),
                          const _Pill(text: 'Inactive', color: AppColors.danger),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_rounded, size: 20),
                color: AppColors.textMuted,
                onPressed: () => _edit(context, h),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.danger,
                onPressed: () => _delete(context, h),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, FeeHead h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _HeadDialog(head: h),
    );
    if (ok == true) await onChanged();
  }

  Future<void> _delete(BuildContext context, FeeHead h) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete fee head?'),
        content: Text('“${h.name}” will be removed. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await recordsRepositoryProvider
          .deleteHead(h.id, overrideCollegeId: collegeId);
      await onChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fee head deleted')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }
}

class _ScholarshipsTab extends StatelessWidget {
  final List<Scholarship> scholarships;
  final Future<void> Function() onChanged;
  final String? collegeId;
  const _ScholarshipsTab({
    required this.scholarships,
    required this.onChanged,
    required this.collegeId,
  });

  @override
  Widget build(BuildContext context) {
    if (scholarships.isEmpty) {
      return const _EmptyState(
        icon: Icons.workspace_premium_rounded,
        title: 'No scholarships yet',
        subtitle: 'Create a scholarship to award eligible students.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: scholarships.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final s = scholarships[i];
        return _RecordCard(
          child: Row(
            children: [
              _LeadingIcon(
                  icon: Icons.workspace_premium_rounded, active: s.isActive),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        _Pill(text: s.type, color: AppColors.purple),
                        const SizedBox(width: 6),
                        _Pill(
                          text: '₹${s.amount.toStringAsFixed(0)}',
                          color: AppColors.success,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeadDialog extends StatefulWidget {
  final FeeHead? head;
  const _HeadDialog({this.head});

  @override
  State<_HeadDialog> createState() => _HeadDialogState();
}

class _HeadDialogState extends State<_HeadDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late bool _recurring;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.head?.name ?? '');
    _code = TextEditingController(text: widget.head?.code ?? '');
    _recurring = widget.head?.recurring ?? true;
    _active = widget.head?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'code': _code.text.trim().toUpperCase(),
      'recurring': _recurring,
      'isActive': _active,
    };
    try {
      if (widget.head == null) {
        await recordsRepositoryProvider.createHead(body);
      } else {
        await recordsRepositoryProvider.updateHead(widget.head!.id, body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.head != null;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(isEdit ? 'Edit Fee Head' : 'New Fee Head',
          style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                  labelText: 'Name', hintText: 'e.g. Tuition Fee'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _code,
              decoration: const InputDecoration(
                  labelText: 'Code', hintText: 'e.g. TUITION'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Code is required' : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _recurring,
              activeColor: AppColors.primary,
              title: const Text('Recurring'),
              subtitle: const Text('Charged every academic period'),
              onChanged: (v) => setState(() => _recurring = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              activeColor: AppColors.primary,
              title: const Text('Active'),
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : Text(isEdit ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}

class _ScholarshipDialog extends StatefulWidget {
  const _ScholarshipDialog();
  @override
  State<_ScholarshipDialog> createState() => _ScholarshipDialogState();
}

class _ScholarshipDialogState extends State<_ScholarshipDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  String _type = 'MERIT';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await recordsRepositoryProvider.createScholarship({
        'name': _name.text.trim(),
        'type': _type,
        'amount': double.tryParse(_amount.text.trim()) ?? 0,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('New Scholarship',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: 'MERIT', child: Text('Merit')),
                DropdownMenuItem(value: 'NEED', child: Text('Need-based')),
                DropdownMenuItem(value: 'SPORTS', child: Text('Sports')),
                DropdownMenuItem(value: 'OTHER', child: Text('Other')),
              ],
              onChanged: (v) => setState(() => _type = v ?? 'MERIT'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Amount (₹)', hintText: 'e.g. 25000'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Amount is required'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Create'),
        ),
      ],
    );
  }
}

// ── Shared small widgets ──────────────────────────────────────────────────
class _RecordCard extends StatelessWidget {
  final Widget child;
  const _RecordCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: child,
      );
}

class _LeadingIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  const _LeadingIcon({required this.icon, this.active = true});
  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: (active ? AppColors.primary : AppColors.textMuted)
              .withOpacity(0.10),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon,
            color: active ? AppColors.primary : AppColors.textMuted, size: 21),
      );
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill({required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2)),
      );
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _EmptyState(
      {required this.icon, required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary, size: 34),
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 13)),
            ],
          ),
        ),
      );
}

class _ErrorRetry extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _ErrorRetry({required this.onRetry, required this.message});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.danger, size: 40),
              const SizedBox(height: 12),
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary),
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
}