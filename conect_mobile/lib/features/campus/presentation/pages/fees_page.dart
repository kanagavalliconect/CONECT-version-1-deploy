import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../providers/campus_providers.dart';

enum FeeFilter {
  all,
  pending,
  partial,
  overdue,
  paid,
}

class FeesPage extends ConsumerStatefulWidget {
  const FeesPage({super.key});

  @override
  ConsumerState<FeesPage> createState() => _FeesPageState();
}

class _FeesPageState extends ConsumerState<FeesPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  FeeFilter _filter = FeeFilter.all;
  String _searchQuery = '';

  String _currency(int amount) {
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    ).format(amount);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeTokensProvider);
    final feesAsync = ref.watch(feesProvider);
    final isParent =
        ref.watch(authProvider).user?.role.toUpperCase() == 'PARENT';

    return Scaffold(
      key: _scaffoldKey,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: theme.appBar,
        foregroundColor: theme.appBarText,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Text(
          isParent ? 'Child Fees' : 'My Fees',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(feesProvider),
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: feesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => _buildError(error),
        data: (data) => _buildContent(data),
      ),
    );
  }

  Widget _buildError(Object error) {
    var detail = error.toString().replaceFirst('Exception: ', '').trim();
    if (error is DioException && error.response?.data is Map) {
      final serverMessage =
          (error.response!.data as Map)['message'];
      if (serverMessage is List && serverMessage.isNotEmpty) {
        detail = serverMessage.join(', ');
      } else if (serverMessage is String && serverMessage.trim().isNotEmpty) {
        detail = serverMessage.trim();
      }
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 46,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load fee details',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            if (detail.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(feesProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(Map<String, dynamic> data) {
    final fees = data['fees'] as List<FeeModel>? ?? [];

    final summary = data['summary'] as StudentFeesSummary?;

    final totalFees = summary?.totalFees ??
        (data['totalFees'] as num?)?.toInt() ??
        fees.fold<int>(0, (sum, fee) => sum + fee.amount);

    final totalPaid = summary?.totalPaid ??
        (data['paid'] as num?)?.toInt() ??
        fees.fold<int>(0, (sum, fee) => sum + fee.paidAmount);

    final outstanding = summary?.totalOutstanding ??
        (data['totalOutstanding'] as num?)?.toInt() ??
        fees.fold<int>(0, (sum, fee) => sum + fee.remainingAmount);

    final pending =
        summary?.totalPending ?? (data['pending'] as num?)?.toInt() ?? 0;

    final overdue =
        summary?.totalOverdue ?? (data['overdue'] as num?)?.toInt() ?? 0;

    final partialCount = summary?.partialCount ??
        (data['partialCount'] as num?)?.toInt() ??
        fees.where((fee) => fee.isPartial).length;

    final pendingCount =
        summary?.pendingCount ?? (data['pendingCount'] as num?)?.toInt() ?? 0;

    final overdueCount =
        summary?.overdueCount ?? (data['overdueCount'] as num?)?.toInt() ?? 0;

    final paidCount =
        summary?.paidCount ?? (data['paidCount'] as num?)?.toInt() ?? 0;

    final filteredFees = fees.where((fee) {
      final query = _searchQuery.trim().toLowerCase();
      final matchesSearch = query.isEmpty ||
          fee.title.toLowerCase().contains(query) ||
          fee.status.toLowerCase().contains(query) ||
          DateFormat('dd MMM yyyy')
              .format(fee.dueDate)
              .toLowerCase()
              .contains(query);
      return matchesSearch && _matchesFilter(fee);
    }).toList();

    final student = data['student'] is Map
        ? Map<String, dynamic>.from(data['student'] as Map)
        : <String, dynamic>{};

    final studentName =
        student['name']?.toString() ?? student['studentName']?.toString();

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(feesProvider);
        await ref.read(feesProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Fee Overview',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Track your academic fees, payments and outstanding balance.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          if (studentName != null && studentName.isNotEmpty) ...[
            const SizedBox(height: 14),
            _studentInfoCard(student),
          ],
          const SizedBox(height: 18),
          _outstandingCard(
            outstanding: outstanding,
            totalFees: totalFees,
            totalPaid: totalPaid,
            feeCount: fees.length,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _summaryCard(
                label: 'Total Paid',
                amount: _currency(totalPaid),
                count: '$paidCount paid',
                color: AppColors.success,
                icon: Icons.check_circle_outline,
              ),
              const SizedBox(width: 10),
              _summaryCard(
                label: 'Pending',
                amount: _currency(pending),
                count: '$pendingCount items',
                color: AppColors.warning,
                icon: Icons.schedule,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _summaryCard(
                label: 'Overdue',
                amount: _currency(overdue),
                count: '$overdueCount items',
                color: AppColors.danger,
                icon: Icons.error_outline,
              ),
              const SizedBox(width: 10),
              _summaryCard(
                label: 'Total Fees',
                amount: _currency(totalFees),
                count: '${fees.length} records',
                color: AppColors.primary,
                icon: Icons.receipt_long,
              ),
            ],
          ),
          if (partialCount > 0) ...[
            const SizedBox(height: 10),
            _partialSummary(partialCount, fees),
          ],
          const SizedBox(height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Fee Details',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${filteredFees.length} records',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildFilters(),
          const SizedBox(height: 10),
          TextField(
            onChanged: (value) => setState(() => _searchQuery = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search fee title, status or due date',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(() => _searchQuery = ''),
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (filteredFees.isEmpty)
            _emptyFees()
          else
            ...filteredFees.map(
              (fee) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _feeCard(fee),
              ),
            ),
        ],
      ),
    );
  }

  bool _matchesFilter(FeeModel fee) {
    switch (_filter) {
      case FeeFilter.all:
        return true;
      case FeeFilter.pending:
        return fee.status.toUpperCase() == 'PENDING' &&
            !fee.isOverdue &&
            !fee.isPartial;
      case FeeFilter.partial:
        return fee.isPartial;
      case FeeFilter.overdue:
        return fee.isOverdue || fee.status.toUpperCase() == 'OVERDUE';
      case FeeFilter.paid:
        return fee.isPaid;
    }
  }

  Widget _studentInfoCard(Map<String, dynamic> student) {
    final name = student['name']?.toString() ??
        student['studentName']?.toString() ??
        'Student';

    final admissionNo = student['admissionNo']?.toString();
    final className =
        student['className']?.toString() ?? student['classLabel']?.toString();

    return ConectCard(
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary.withValues(alpha: 0.08),
            child: Icon(
              Icons.person_outline,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                if (className != null || admissionNo != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (className != null && className.isNotEmpty) className,
                      if (admissionNo != null && admissionNo.isNotEmpty)
                        'Admission: $admissionNo',
                    ].join(' • '),
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _outstandingCard({
    required int outstanding,
    required int totalFees,
    required int totalPaid,
    required int feeCount,
  }) {
    final progress =
        totalFees > 0 ? (totalPaid / totalFees).clamp(0.0, 1.0) : 0.0;

    return ConectCard(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
                SizedBox(width: 8),
                Text(
                  'Outstanding Balance',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _currency(outstanding),
              style: TextStyle(
                fontSize: 29,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$feeCount fee records • ${_currency(totalPaid)} paid out of ${_currency(totalFees)}',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: AppColors.primary.withOpacity(0.10),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.success,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${(progress * 100).toStringAsFixed(0)}% paid',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _partialSummary(int count, List<FeeModel> fees) {
    final partialAmount = fees
        .where((fee) => fee.isPartial)
        .fold<int>(0, (sum, fee) => sum + fee.remainingAmount);

    return ConectCard(
      child: Row(
        children: [
          Icon(
            Icons.pie_chart_outline,
            color: AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Partially Paid Fees',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$count records with partial payments',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            _currency(partialAmount),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    final filters = [
      (FeeFilter.all, 'All'),
      (FeeFilter.pending, 'Pending'),
      (FeeFilter.partial, 'Partial'),
      (FeeFilter.overdue, 'Overdue'),
      (FeeFilter.paid, 'Paid'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((item) {
          final selected = _filter == item.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(item.$2),
              selected: selected,
              onSelected: (_) {
                setState(() {
                  _filter = item.$1;
                });
              },
              selectedColor: AppColors.primary.withOpacity(0.12),
              labelStyle: TextStyle(
                color: selected ? AppColors.primary : AppColors.textMuted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              side: BorderSide(
                color: selected
                    ? AppColors.primary
                    : Colors.grey.withOpacity(0.25),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _feeCard(FeeModel fee) {
    final status = fee.isPaid
        ? 'PAID'
        : fee.isPartial
            ? 'PARTIAL'
            : fee.isOverdue
                ? 'OVERDUE'
                : fee.status.toUpperCase();

    final color = _statusColor(status);

    final icon = status == 'PAID'
        ? Icons.check_circle
        : status == 'PARTIAL'
            ? Icons.pie_chart
            : status == 'OVERDUE'
                ? Icons.error_outline
                : Icons.pending_actions;

    final statusLabel = status == 'PAID'
        ? 'Paid'
        : status == 'PARTIAL'
            ? 'Partially Paid'
            : status == 'OVERDUE'
                ? 'Overdue'
                : status == 'PENDING'
                    ? 'Pending'
                    : status.replaceAll('_', ' ');

    return ConectCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fee.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Due ${DateFormat('dd MMM yyyy').format(fee.dueDate)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _currency(fee.amount),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Divider(
            height: 1,
            color: Colors.grey.withOpacity(0.15),
          ),
          const SizedBox(height: 13),
          _amountRow('Total Amount', fee.amount),
          const SizedBox(height: 8),
          _amountRow(
            'Amount Paid',
            fee.paidAmount,
            valueColor: AppColors.success,
          ),
          const SizedBox(height: 8),
          _amountRow(
            'Remaining Balance',
            fee.remainingAmount,
            valueColor:
                fee.remainingAmount > 0 ? AppColors.danger : AppColors.success,
            bold: true,
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              _statusBadge(statusLabel, color),
              const Spacer(),
              if (fee.paidAt != null && fee.isPaid)
                Text(
                  'Paid ${DateFormat('dd MMM yyyy').format(fee.paidAt!)}',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
          if (fee.isPartial || fee.remainingAmount > 0) ...[
            const SizedBox(height: 12),
            _feeProgress(fee),
          ],
          if (fee.installments.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildInstallments(fee.installments),
          ],
          if (fee.payments.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildPaymentHistory(fee.id, fee.payments),
          ],
        ],
      ),
    );
  }

  Widget _amountRow(
    String label,
    int amount, {
    Color? valueColor,
    bool bold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textMuted,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Text(
          _currency(amount),
          style: TextStyle(
            fontSize: 12,
            color: valueColor ?? AppColors.textPrimary,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _feeProgress(FeeModel fee) {
    final progress =
        fee.amount > 0 ? (fee.paidAmount / fee.amount).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: AppColors.primary.withOpacity(0.10),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.success,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${(progress * 100).toStringAsFixed(0)}% paid',
          style: TextStyle(
            fontSize: 10,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildInstallments(List<FeeInstallmentModel> installments) {
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
      ),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        leading: Icon(
          Icons.calendar_month_outlined,
          color: AppColors.primary,
          size: 20,
        ),
        title: Text(
          'Installments (${installments.length})',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        children: installments.map((installment) {
          final color = installment.isPaid
              ? AppColors.success
              : installment.isOverdue
                  ? AppColors.danger
                  : AppColors.warning;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Due ${DateFormat('dd MMM yyyy').format(installment.dueDate)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _statusBadge(
                      installment.isPaid
                          ? 'Paid'
                          : installment.isOverdue
                              ? 'Overdue'
                              : installment.status,
                      color,
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                _amountRow('Installment Amount', installment.amount),
                const SizedBox(height: 5),
                _amountRow(
                  'Paid',
                  installment.paidAmount,
                  valueColor: AppColors.success,
                ),
                const SizedBox(height: 5),
                _amountRow(
                  'Balance',
                  installment.remainingAmount,
                  valueColor: installment.remainingAmount > 0
                      ? AppColors.danger
                      : AppColors.success,
                  bold: true,
                ),
                if (installment.remarks != null &&
                    installment.remarks!.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      installment.remarks!,
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ------------------------------------------------------------
  // PAYMENT HISTORY WITH INDIVIDUAL RECEIPT ACTION
  // ------------------------------------------------------------

  Widget _buildPaymentHistory(
    String feeId,
    List<FeePaymentModel> payments,
  ) {
    final successfulPayments =
        payments.where((payment) => payment.isSuccessful).toList()
          ..sort((a, b) {
            final dateA = a.paidAt ?? a.createdAt ?? DateTime(2000);
            final dateB = b.paidAt ?? b.createdAt ?? DateTime(2000);
            return dateB.compareTo(dateA);
          });

    if (successfulPayments.isEmpty) {
      return const SizedBox.shrink();
    }

    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
      ),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        leading: Icon(
          Icons.receipt_long_outlined,
          color: AppColors.primary,
          size: 20,
        ),
        title: Text(
          'Payment History (${successfulPayments.length})',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        children: successfulPayments.map((payment) {
          final paymentDate = payment.paidAt ?? payment.createdAt;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.success.withOpacity(0.12),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: AppColors.success,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _currency(payment.amount),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (payment.method != null &&
                                  payment.method!.isNotEmpty)
                                payment.method!,
                              if (paymentDate != null)
                                DateFormat('dd MMM yyyy').format(paymentDate),
                            ].join(' • '),
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (payment.reference != null &&
                              payment.reference!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Receipt: ${payment.reference}',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Text(
                      'SUCCESS',
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: payment.id.isEmpty
                        ? null
                        : () {
                            _showFeeReceipt(
                              feeId: feeId,
                              paymentId: payment.id,
                            );
                          },
                    icon: const Icon(
                      Icons.visibility_outlined,
                      size: 17,
                    ),
                    label: const Text('View Receipt'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(
                        color: AppColors.primary.withOpacity(0.35),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showFeeReceipt({
    required String feeId,
    required String paymentId,
  }) {
    final request = FeeReceiptRequest(
      feeId: feeId,
      paymentId: paymentId,
    );

    showDialog(
      context: context,
      builder: (dialogContext) {
        return Consumer(
          builder: (context, receiptRef, child) {
            final receiptAsync = receiptRef.watch(
              feeReceiptProvider(request),
            );

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 480,
                  maxHeight: 680,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        20,
                        18,
                        12,
                        12,
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Payment Receipt',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                            },
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Flexible(
                      child: receiptAsync.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 14),
                                Text(
                                  'Loading payment receipt...',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                        error: (error, stack) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: AppColors.danger,
                                  size: 42,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Unable to load receipt',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  error.toString(),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    receiptRef.invalidate(
                                      feeReceiptProvider(request),
                                    );
                                  },
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Try Again'),
                                ),
                              ],
                            ),
                          );
                        },
                        data: (receipt) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: _buildReceiptPreview(receipt),
                          );
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    receiptAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(14),
                        child: LinearProgressIndicator(),
                      ),
                      error: (_, __) => Padding(
                        padding: const EdgeInsets.all(14),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                            },
                            child: const Text('Close'),
                          ),
                        ),
                      ),
                      data: (receipt) {
                        return Padding(
                          padding: const EdgeInsets.all(14),
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () {
                                  _downloadReceiptPdf(receipt);
                                },
                                icon: const Icon(
                                  Icons.download_outlined,
                                  size: 18,
                                ),
                                label: const Text('Download PDF'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  _printReceiptPdf(receipt);
                                },
                                icon: const Icon(
                                  Icons.print_outlined,
                                  size: 18,
                                ),
                                label: const Text('Print'),
                              ),
                              ElevatedButton.icon(
                                onPressed: () {
                                  _shareReceiptPdf(receipt);
                                },
                                icon: const Icon(
                                  Icons.share_outlined,
                                  size: 18,
                                ),
                                label: const Text('Share'),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.of(dialogContext).pop();
                                },
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ------------------------------------------------------------
  // RECEIPT PREVIEW
  // ------------------------------------------------------------

  Widget _buildReceiptPreview(FeeReceiptModel receipt) {
    final paymentDate = receipt.paidAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(receipt.paidAt!)
        : 'Not available';

    final admissionNo = receipt.student['admissionNo']?.toString();
    final rollNo = receipt.student['rollNo']?.toString();

    final institutionAddress = receipt.institution['address']?.toString();

    final institutionPhone = receipt.institution['phone']?.toString();

    final institutionEmail = receipt.institution['email']?.toString();

    final paymentMode = receipt.paymentMode;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey.withOpacity(0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.account_balance_outlined,
                  size: 34,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  receipt.institutionName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (institutionAddress != null &&
                    institutionAddress.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    institutionAddress,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
                if (institutionPhone != null && institutionPhone.isNotEmpty)
                  Text(
                    institutionPhone,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                if (institutionEmail != null && institutionEmail.isNotEmpty)
                  Text(
                    institutionEmail,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  'PAYMENT RECEIPT',
                  style: TextStyle(
                    fontSize: 15,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'PAYMENT SUCCESSFUL',
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Divider(),
          _receiptRow(
            'Receipt Number',
            receipt.receiptNumber.isNotEmpty
                ? receipt.receiptNumber
                : 'Not available',
          ),
          _receiptRow(
            'Payment ID',
            receipt.paymentId,
          ),
          _receiptRow(
            'Payment Date',
            paymentDate,
          ),
          const Divider(height: 22),
          Text(
            'STUDENT DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          _receiptRow(
            'Student Name',
            receipt.studentName,
          ),
          if (admissionNo != null && admissionNo.isNotEmpty)
            _receiptRow('Admission Number', admissionNo),
          if (rollNo != null && rollNo.isNotEmpty)
            _receiptRow('Roll Number', rollNo),
          const Divider(height: 22),
          Text(
            'PAYMENT DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          _receiptRow(
            'Fee Description',
            receipt.feeTitle,
          ),
          _receiptRow(
            'Payment Mode',
            paymentMode != null && paymentMode.isNotEmpty
                ? paymentMode
                : 'Not available',
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  'AMOUNT PAID',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _currency(receipt.amountPaid),
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          Center(
            child: Text(
              'This is a payment receipt generated by the institution.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Center(
            child: Text(
              'Thank you.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
// PDF RECEIPT GENERATION
// ------------------------------------------------------------

  String _pdfCurrency(int amount) {
    return 'INR ${NumberFormat('#,##,###', 'en_IN').format(amount)}';
  }

  String _receiptFileName(FeeReceiptModel receipt) {
    final rawName = receipt.receiptNumber.isNotEmpty
        ? receipt.receiptNumber
        : receipt.paymentId;

    final safeName = rawName.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    return 'Conect_Receipt_$safeName.pdf';
  }

  Future<Uint8List> _buildReceiptPdf(
    FeeReceiptModel receipt,
  ) async {
    final document = pw.Document();

    final paymentDate = receipt.paidAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(receipt.paidAt!)
        : 'Not available';

    final admissionNo = receipt.student['admissionNo']?.toString() ?? '';

    final rollNo = receipt.student['rollNo']?.toString() ?? '';

    final institutionAddress = receipt.institution['address']?.toString() ?? '';

    final institutionPhone = receipt.institution['phone']?.toString() ?? '';

    final institutionEmail = receipt.institution['email']?.toString() ?? '';

    final paymentMode = receipt.paymentMode?.isNotEmpty == true
        ? receipt.paymentMode!
        : 'Not available';

    pw.Widget detailRow(String label, String value) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 9),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 4,
              child: pw.Text(
                label,
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              flex: 6,
              child: pw.Text(
                value.isEmpty ? 'Not available' : value,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(38),
        build: (pdfContext) {
          return [
            // INSTITUTION HEADER
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    receipt.institutionName,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (institutionAddress.isNotEmpty) ...[
                    pw.SizedBox(height: 5),
                    pw.Text(
                      institutionAddress,
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                  if (institutionPhone.isNotEmpty ||
                      institutionEmail.isNotEmpty) ...[
                    pw.SizedBox(height: 4),
                    pw.Text(
                      [
                        if (institutionPhone.isNotEmpty) institutionPhone,
                        if (institutionEmail.isNotEmpty) institutionEmail,
                      ].join(' | '),
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                  pw.SizedBox(height: 22),
                  pw.Text(
                    'PAYMENT RECEIPT',
                    style: pw.TextStyle(
                      fontSize: 17,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 9),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.green50,
                      border: pw.Border.all(
                        color: PdfColors.green,
                      ),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    child: pw.Text(
                      'PAYMENT SUCCESSFUL',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.green800,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 22),
            pw.Divider(),

            // RECEIPT INFORMATION
            detailRow(
              'Receipt Number',
              receipt.receiptNumber.isNotEmpty
                  ? receipt.receiptNumber
                  : 'Not available',
            ),

            detailRow(
              'Payment ID',
              receipt.paymentId,
            ),

            detailRow(
              'Payment Date',
              paymentDate,
            ),

            pw.SizedBox(height: 12),
            pw.Divider(),

            // STUDENT DETAILS
            pw.Text(
              'STUDENT DETAILS',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey800,
              ),
            ),

            pw.SizedBox(height: 12),

            detailRow(
              'Student Name',
              receipt.studentName,
            ),

            if (admissionNo.isNotEmpty)
              detailRow('Admission Number', admissionNo),

            if (rollNo.isNotEmpty) detailRow('Roll Number', rollNo),

            pw.SizedBox(height: 12),
            pw.Divider(),

            // PAYMENT DETAILS
            pw.Text(
              'PAYMENT DETAILS',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey800,
              ),
            ),

            pw.SizedBox(height: 12),

            detailRow(
              'Fee Description',
              receipt.feeTitle,
            ),

            detailRow(
              'Payment Mode',
              paymentMode,
            ),

            pw.SizedBox(height: 20),

            // INDIVIDUAL TRANSACTION AMOUNT
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                border: pw.Border.all(
                  color: PdfColors.grey300,
                ),
                borderRadius: pw.BorderRadius.circular(7),
              ),
              child: pw.Column(
                children: [
                  pw.Text(
                    'AMOUNT PAID',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.SizedBox(height: 9),
                  pw.Text(
                    // Individual payment amount, not aggregate fee paid.
                    _pdfCurrency(receipt.amountPaid),
                    style: pw.TextStyle(
                      fontSize: 25,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blueGrey900,
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 28),
            pw.Divider(),
            pw.SizedBox(height: 10),

            pw.Center(
              child: pw.Text(
                'This is a payment receipt generated by the institution.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            ),

            pw.SizedBox(height: 6),

            pw.Center(
              child: pw.Text(
                'Thank you.',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ];
        },
      ),
    );

    return document.save();
  }

// ------------------------------------------------------------
// DOWNLOAD PDF
// ------------------------------------------------------------

  Future<void> _downloadReceiptPdf(
    FeeReceiptModel receipt,
  ) async {
    try {
      final bytes = await _buildReceiptPdf(receipt);

      await Printing.sharePdf(
        bytes: bytes,
        filename: _receiptFileName(receipt),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to generate receipt PDF: $error',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

// ------------------------------------------------------------
// PRINT RECEIPT
// ------------------------------------------------------------

  Future<void> _printReceiptPdf(
    FeeReceiptModel receipt,
  ) async {
    try {
      final bytes = await _buildReceiptPdf(receipt);

      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: _receiptFileName(receipt),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to print receipt: $error'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

// ------------------------------------------------------------
// SHARE RECEIPT
// ------------------------------------------------------------

  Future<void> _shareReceiptPdf(
    FeeReceiptModel receipt,
  ) async {
    try {
      final bytes = await _buildReceiptPdf(receipt);

      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'application/pdf',
            name: _receiptFileName(receipt),
          ),
        ],
        subject: 'Payment Receipt - ${receipt.receiptNumber}',
        text: 'Payment receipt for ${receipt.studentName}',
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to share receipt: $error'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Widget _receiptRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PAID':
        return AppColors.success;
      case 'PARTIAL':
        return AppColors.primary;
      case 'OVERDUE':
        return AppColors.danger;
      case 'PENDING':
        return AppColors.warning;
      default:
        return AppColors.textMuted;
    }
  }

  Widget _emptyFees() {
    final hasFilters = _filter != FeeFilter.all || _searchQuery.isNotEmpty;
    return ConectCard(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 45,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No fee records found',
              style: TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              !hasFilters
                  ? 'Your fee details will appear here.'
                  : 'No fees match your current search and filters.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
            if (hasFilters) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _filter = FeeFilter.all;
                    _searchQuery = '';
                  });
                },
                icon: const Icon(Icons.filter_alt_off_outlined),
                label: const Text('Clear search and filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summaryCard({
    required String label,
    required String amount,
    required String count,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: ConectCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              count,
              style: TextStyle(
                fontSize: 10,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
