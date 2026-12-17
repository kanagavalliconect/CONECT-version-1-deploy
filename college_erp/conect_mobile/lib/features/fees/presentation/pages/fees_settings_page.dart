import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  FEES SETTINGS PAGE — real data via FeesRepository.
//  Finance preferences loaded from /fees/settings and saved via PUT.
// ═══════════════════════════════════════════════════════════════════════════

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class FeesSettingsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const FeesSettingsPage({super.key, this.collegeId});

  @override
  ConsumerState<FeesSettingsPage> createState() => _FeesSettingsPageState();
}

class _FeesSettingsPageState extends ConsumerState<FeesSettingsPage> {
  bool _loading = true;
  bool _saving = false;
  String? _error;

  late final TextEditingController _lateFee;
  late final TextEditingController _graceDays;
  late final TextEditingController _receiptPrefix;

  String _currency = 'INR';
  String _paymentMode = 'UPI';

  bool _requireReceiptNo = true;
  bool _smsOnDue = true;
  bool _emailOnDue = false;
  bool _waOnPayment = true;
  bool _allowPartial = true;
  bool _lockAfterDue = false;
  bool _refundApproval = true;

  @override
  void initState() {
    super.initState();
    _lateFee = TextEditingController(text: '500');
    _graceDays = TextEditingController(text: '15');
    _receiptPrefix = TextEditingController(text: 'RCP');
    _load();
  }

  @override
  void dispose() {
    _lateFee.dispose();
    _graceDays.dispose();
    _receiptPrefix.dispose();
    super.dispose();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(feesRepositoryProvider);
      final s = await repo.getSettings(_college);
      if (!mounted) return;
      setState(() {
        _apply(s);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _apply(FeeSettings s) {
    _lateFee.text = s.lateFeeAmount.toString();
    _graceDays.text = s.graceDays.toString();
    _receiptPrefix.text = s.receiptPrefix;
    _currency = s.currency;
    _paymentMode = s.defaultPaymentMode;
    _requireReceiptNo = s.requireReceiptNo;
    _smsOnDue = s.smsOnDue;
    _emailOnDue = s.emailOnDue;
    _waOnPayment = s.whatsappOnPayment;
    _allowPartial = s.allowPartial;
    _lockAfterDue = s.lockAfterDue;
    _refundApproval = s.refundApproval;
  }

  FeeSettings _collect() => FeeSettings(
        currency: _currency,
        receiptPrefix: _receiptPrefix.text.trim().isEmpty
            ? 'RCP'
            : _receiptPrefix.text.trim(),
        defaultPaymentMode: _paymentMode,
        lateFeeAmount: int.tryParse(_lateFee.text) ?? 0,
        graceDays: int.tryParse(_graceDays.text) ?? 0,
        requireReceiptNo: _requireReceiptNo,
        smsOnDue: _smsOnDue,
        emailOnDue: _emailOnDue,
        whatsappOnPayment: _waOnPayment,
        allowPartial: _allowPartial,
        lockAfterDue: _lockAfterDue,
        refundApproval: _refundApproval,
      );

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(feesRepositoryProvider);
      await repo.saveSettings(collegeId: _college, settings: _collect());
      ref.invalidate(feeSettingsProvider(_college));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fees settings saved successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    setState(() => _loading = true);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: _C.primary));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: _C.primary, size: 48),
              const SizedBox(height: 14),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _C.textPrimary)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _load,
                style: FilledButton.styleFrom(backgroundColor: _C.primary),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: EdgeInsets.only(
        bottom: 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _header(),
        _sectionCard(
          title: 'General',
          icon: Icons.tune_rounded,
          children: [
            _dropdownRow('Currency', _currency, const ['INR', 'USD', 'EUR', 'GBP'],
                (v) => setState(() => _currency = v)),
            _dropdownRow(
                'Default Payment Mode',
                _paymentMode,
                const ['UPI', 'CASH', 'CARD', 'BANK', 'OTHER'],
                (v) => setState(() => _paymentMode = v)),
            _textFieldRow('Receipt Prefix', _receiptPrefix),
            _switchRow('Require receipt number', _requireReceiptNo,
                (v) => setState(() => _requireReceiptNo = v)),
            _switchRow('Allow partial payments', _allowPartial,
                (v) => setState(() => _allowPartial = v)),
          ],
        ),
        const SizedBox(height: 14),
        _sectionCard(
          title: 'Late Fee Policy',
          icon: Icons.timer_rounded,
          children: [
            _textFieldRow('Late fee amount (₹)', _lateFee,
                keyboardType: TextInputType.number),
            _textFieldRow('Grace period (days)', _graceDays,
                keyboardType: TextInputType.number),
            _switchRow('Lock fees after due date', _lockAfterDue,
                (v) => setState(() => _lockAfterDue = v)),
            _switchRow('Require approval for refunds', _refundApproval,
                (v) => setState(() => _refundApproval = v)),
          ],
        ),
        const SizedBox(height: 14),
        _sectionCard(
          title: 'Receipts & Notifications',
          icon: Icons.notifications_active_rounded,
          children: [
            _switchRow('SMS on due date', _smsOnDue,
                (v) => setState(() => _smsOnDue = v)),
            _switchRow('Email on due date', _emailOnDue,
                (v) => setState(() => _emailOnDue = v)),
            _switchRow('WhatsApp on payment', _waOnPayment,
                (v) => setState(() => _waOnPayment = v)),
          ],
        ),
        const SizedBox(height: 22),
        _saveBar(),
      ],
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Settings',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Fees & Finance Preferences',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.settings_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _C.border),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _C.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: _C.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _C.textPrimary)),
            ],
          ),
          const SizedBox(height: 14),
          for (final c in children) c,
        ],
      ),
    );
  }

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _C.textPrimary)),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: _C.primary,
            activeTrackColor: _C.primary.withOpacity(0.3),
            inactiveThumbColor: _C.textMuted,
            inactiveTrackColor: _C.border,
          ),
        ],
      ),
    );
  }

  Widget _dropdownRow(
      String label, String value, List<String> options, ValueChanged<String> on) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _C.textPrimary)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: _C.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _C.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: options.contains(value) ? value : options.first,
                isDense: true,
                borderRadius: BorderRadius.circular(12),
                icon: const Icon(Icons.expand_more_rounded,
                    color: _C.primary, size: 18),
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _C.textPrimary),
                items: [
                  for (final o in options)
                    DropdownMenuItem<String>(value: o, child: Text(o)),
                ],
                onChanged: (v) {
                  if (v != null) on(v);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _textFieldRow(String label, TextEditingController ctrl,
      {TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _C.textPrimary)),
          ),
          SizedBox(
            width: 140,
            child: TextField(
              controller: ctrl,
              keyboardType: keyboardType,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _C.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                filled: true,
                fillColor: _C.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _C.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _C.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: _C.primary, width: 1.4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: _C.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save Changes',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _reset,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: _C.border),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Reload from Server',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _C.textMuted)),
            ),
          ),
        ],
      ),
    );
  }
}