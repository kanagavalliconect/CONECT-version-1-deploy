import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';
import '../../../data/models/fee_models.dart';

class FeesListPage extends ConsumerStatefulWidget {
  const FeesListPage({super.key});

  @override
  ConsumerState<FeesListPage> createState() => _FeesListPageState();
}

class _FeesListPageState extends ConsumerState<FeesListPage> {
  final _searchCtrl = TextEditingController();
  String? _status;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    ref.read(feesFilterProvider.notifier).state = FeesFilter(
      status: _status,
      search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      page: 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feesListProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: Column(
        children: [
          Container(
            color: t.surface,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _apply(),
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search by title or student…',
                    hintStyle: TextStyle(color: t.textMuted, fontSize: 13),
                    prefixIcon: Icon(Icons.search, color: t.textMuted),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchCtrl.clear();
                              _apply();
                              setState(() {});
                            },
                            icon: Icon(Icons.close_rounded, color: t.textMuted),
                          ),
                    filled: true,
                    fillColor: t.background,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (_status != null || _searchCtrl.text.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _status = null);
                        _apply();
                      },
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                      label: const Text('Clear filters'),
                    ),
                  ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: _status,
                  dropdownColor: t.surface,
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Status',
                    labelStyle: TextStyle(color: t.textMuted, fontSize: 12),
                    filled: true,
                    fillColor: t.background,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All status')),
                    DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
                    DropdownMenuItem(value: 'OVERDUE', child: Text('Overdue')),
                    DropdownMenuItem(value: 'PAID', child: Text('Paid')),
                  ],
                  onChanged: (v) {
                    setState(() => _status = v);
                    _apply();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: t.primary,
              onRefresh: () async => ref.invalidate(feesListProvider),
              child: async.when(
                loading: () =>
                    Center(child: CircularProgressIndicator(color: t.primary)),
                error: (e, _) => Center(
                    child: Text('$e', style: TextStyle(color: t.danger))),
                data: (p) {
                  if (p.items.isEmpty) return _emptyState(t);
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: p.items.length + 1,
                    itemBuilder: (_, i) {
                      if (i == p.items.length) return _pagination(t, p);
                      return _feeCard(t, context, p.items[i]);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _feeCard(ThemeTokens t, BuildContext context, FeeModel f) {
    final color = f.status == 'PAID'
        ? t.success
        : f.status == 'OVERDUE'
            ? t.danger
            : t.warning;
    return Card(
      color: t.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: t.border, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final changed = await context.push<bool>('/admin/fees/${f.id}');
          if (changed == true) ref.invalidate(feesListProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(
                  f.status == 'PAID'
                      ? Icons.check_circle
                      : f.status == 'OVERDUE'
                          ? Icons.error_outline
                          : Icons.hourglass_bottom,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: t.textPrimary)),
                    Text(
                      '${f.studentName} · Due ${DateFormat.yMMMd().format(f.dueDate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: t.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                      '₹${NumberFormat.decimalPattern('en_IN').format(f.amount)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: t.textPrimary)),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(f.status,
                        style: TextStyle(
                            color: color,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pagination(ThemeTokens t, FeeListPageResult p) {
    final totalPages = (p.total / p.limit).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: p.page <= 1
                ? null
                : () => ref.read(feesFilterProvider.notifier).state =
                    ref.read(feesFilterProvider).copyWith(page: p.page - 1),
            icon: Icon(Icons.chevron_left, color: t.textPrimary),
          ),
          Text('Page ${p.page} of $totalPages · ${p.total} total',
              style: TextStyle(fontSize: 12, color: t.textMuted)),
          IconButton(
            onPressed: p.page >= totalPages
                ? null
                : () => ref.read(feesFilterProvider.notifier).state =
                    ref.read(feesFilterProvider).copyWith(page: p.page + 1),
            icon: Icon(Icons.chevron_right, color: t.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(ThemeTokens t) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          Icon(Icons.receipt_long_outlined, size: 56, color: t.textMuted),
          const SizedBox(height: 12),
          Center(
              child: Text('No fee records found',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: t.textPrimary))),
          const SizedBox(height: 6),
          Center(
              child: Text('Try changing filters',
                  style: TextStyle(color: t.textMuted, fontSize: 13))),
        ],
      );
}
