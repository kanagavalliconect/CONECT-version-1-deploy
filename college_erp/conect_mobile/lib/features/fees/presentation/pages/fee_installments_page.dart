import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';

import '../../data/fees_repository.dart';

/// Create + view an installment plan for one fee record (by studentFeeId).
class FeeInstallmentsPage extends StatefulWidget {
  final String? collegeId;
  final String? studentFeeId;
  const FeeInstallmentsPage({super.key, this.collegeId, this.studentFeeId});

  @override
  State<FeeInstallmentsPage> createState() => _FeeInstallmentsPageState();
}

class _FeeInstallmentsPageState extends State<FeeInstallmentsPage> {
  final _repo = FeesRepository();
  final _feeId = TextEditingController();
  final _count = TextEditingController(text: '3');
  final _start = TextEditingController();
  final _interval = TextEditingController(text: '30');

  List<dynamic> _items = [];
  bool _loading = false;
  bool _busy = false;
  String? _error;

  static const _primary = AppColors.primary;
  static const _bg = Color(0xFFFAF9FC);
  static const _ink = Color(0xFF1F1420);
  static const _muted = Color(0xFF6B6472);
  static const _green = Color(0xFF16834A);
  static const _red = Color(0xFFD64545);

  @override
  void initState() {
    super.initState();
    _feeId.text = widget.studentFeeId ?? '';
    if (_feeId.text.isNotEmpty) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _repo.listInstallments(
        collegeId: widget.collegeId!,
        studentFeeId: _feeId.text.trim(),
      );
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _repo.createInstallments(
        collegeId: widget.collegeId!,
        studentFeeId: _feeId.text.trim(),
        count: int.tryParse(_count.text) ?? 3,
        startDate: _start.text.trim(),
        intervalDays: int.tryParse(_interval.text) ?? 30,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: _green,
          content: Text('Installment plan saved'),
        ));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Installments'),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
          ),
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _feeId,
                  decoration: const InputDecoration(
                    labelText: 'Student fee ID',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _primary),
                  onPressed: _loading ? null : _load,
                  child: const Text('Load'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Create plan',
              style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _count,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Count', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _start,
                  decoration: const InputDecoration(
                      labelText: 'Start (YYYY-MM-DD)',
                      border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _interval,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Interval (days)',
                border: OutlineInputBorder()),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: _red)),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: _primary,
                padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: _busy ? null : _create,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save),
            label: Text(_busy ? 'Saving...' : 'Save plan'),
          ),
          const SizedBox(height: 20),
          const Text('Current plan',
              style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty)
            const Text('No plan yet.', style: TextStyle(color: _muted))
          else
            ..._items.map((it) {
              final m = it as Map;
              final status = (m['status'] ?? '').toString();
              final paid = status == 'PAID';
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: Icon(
                    paid ? Icons.check_circle : Icons.schedule,
                    color: paid ? _green : _primary,
                  ),
                  title: Text('₹${m['amount'] ?? 0}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: _ink)),
                  subtitle: Text(
                      'Due ${(m['dueDate'] ?? '').toString().split('T').first}  •  Paid ₹${m['paidAmount'] ?? 0}'),
                  trailing: Chip(
                    label: Text(status,
                        style: TextStyle(
                            fontSize: 11,
                            color: paid ? _green : _primary)),
                    backgroundColor:
                        (paid ? _green : _primary).withOpacity(0.1),
                    side: BorderSide.none,
                  ),
                ),
              );
            }),
        ],
      ),
      ),
    );
  }

  @override
  void dispose() {
    _feeId.dispose();
    _count.dispose();
    _start.dispose();
    _interval.dispose();
    super.dispose();
  }
}
