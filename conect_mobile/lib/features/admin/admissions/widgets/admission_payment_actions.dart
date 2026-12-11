import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_application_status_provider.dart';
import '../providers/admissions_payment_notifier.dart';
import '../providers/admissions_payment_provider.dart';
import 'admission_payment_history.dart';

class AdmissionPaymentActions extends ConsumerStatefulWidget {
  final String applicationId;
  final String applicationStatus;
  final String? feeId;

  const AdmissionPaymentActions({
    super.key,
    required this.applicationId,
    required this.applicationStatus,
    this.feeId,
  });

  @override
  ConsumerState<AdmissionPaymentActions> createState() =>
      _AdmissionPaymentActionsState();
}

class _AdmissionPaymentActionsState
    extends ConsumerState<AdmissionPaymentActions> {
  final amountController = TextEditingController();

  String paymentMode = 'CASH';
  String? currentFeeId;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    currentFeeId = widget.feeId;
  }

  @override
  void didUpdateWidget(covariant AdmissionPaymentActions oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.applicationId != widget.applicationId) {
      currentFeeId = widget.feeId;
      amountController.clear();
    } else if (oldWidget.feeId != widget.feeId && widget.feeId != null) {
      currentFeeId = widget.feeId;
    }
  }

  @override
  void dispose() {
    amountController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? getFeeRecord(dynamic result) {
    if (result is! Map) return null;

    if (result['fee'] is Map) {
      return Map<String, dynamic>.from(result['fee']);
    }

    if (result['data'] is Map) {
      final data = result['data'];

      if (data['fee'] is Map) {
        return Map<String, dynamic>.from(data['fee']);
      }

      return Map<String, dynamic>.from(data);
    }

    return Map<String, dynamic>.from(result);
  }

  String? extractFeeId(dynamic result) {
    final fee = getFeeRecord(result);
    return (fee?['id'] ?? fee?['feeId'])?.toString();
  }

  Future<void> runAction(
    Future<dynamic> Function() action,
    String successMessage, {
    VoidCallback? onSuccess,
  }) async {
    if (isLoading) return;

    setState(() => isLoading = true);

    try {
      await action();

      if (!mounted) return;

      onSuccess?.call();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> generateFee(int amount) async {
    if (isLoading) return;

    setState(() => isLoading = true);

    try {
      final result = await ref
          .read(admissionsPaymentNotifierProvider.notifier)
          .generateAdmissionFee(
            applicationId: widget.applicationId,
            amount: amount,
          );

      final generatedId = extractFeeId(result);

      if (!mounted) return;

      if (generatedId == null) {
        throw Exception(
          'Fee generated, but the response did not contain a fee ID.',
        );
      }

      setState(() => currentFeeId = generatedId);

      ref.invalidate(
        admissionFeeProvider(widget.applicationId),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Admission fee generated successfully'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final feeAsync = ref.watch(
      admissionFeeProvider(widget.applicationId),
    );

    final amount = int.tryParse(amountController.text.trim());
    final canSubmitAmount = amount != null && amount > 0;

    return feeAsync.when(
      loading: () => const Card(
        margin: EdgeInsets.all(12),
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (error, stack) => Card(
        margin: const EdgeInsets.all(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Admission Payment Management',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text('Unable to load admission fee: $error'),
              TextButton(
                onPressed: () {
                  ref.invalidate(
                    admissionFeeProvider(widget.applicationId),
                  );
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (feeResult) {
        final fee = getFeeRecord(feeResult);

        final existingFeeId = extractFeeId(feeResult);
        final effectiveFeeId = existingFeeId ?? currentFeeId;

        final feeAmount = fee?['amount'];
        final paidAmount = fee?['paidAmount'];
        final feeStatus = fee?['status'];

        final hasExistingFee = effectiveFeeId != null;
        final totalAmount =
            feeAmount is num ? feeAmount : num.tryParse('$feeAmount') ?? 0;
        final alreadyPaid =
            paidAmount is num ? paidAmount : num.tryParse('$paidAmount') ?? 0;
        final remainingAmount =
            totalAmount > alreadyPaid ? totalAmount - alreadyPaid : 0;
        final canEnroll = widget.applicationStatus == 'APPROVED';
        final canGenerateFee =
            widget.applicationStatus == 'FEE_PENDING' && !hasExistingFee;
        final canCollect = hasExistingFee &&
            widget.applicationStatus == 'FEE_PENDING' &&
            amount != null &&
            amount > 0 &&
            amount <= remainingAmount;
        final canVerifyPayment = hasExistingFee &&
            widget.applicationStatus == 'FEE_PENDING' &&
            remainingAmount == 0;

        return Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Admission Payment Management',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isLoading || !canEnroll
                        ? null
                        : () => runAction(
                              () => ref
                                  .read(
                                    admissionsPaymentNotifierProvider.notifier,
                                  )
                                  .enrollStudent(widget.applicationId),
                              'Student enrolled successfully',
                              onSuccess: () {
                                ref.invalidate(
                                  admissionApplicationStatusProvider(
                                    widget.applicationId,
                                  ),
                                );
                                ref.invalidate(
                                  admissionFeeProvider(
                                    widget.applicationId,
                                  ),
                                );
                              },
                            ),
                    child: const Text('Enroll Student'),
                  ),
                ),
                if (!canEnroll &&
                    widget.applicationStatus != 'FEE_PENDING' &&
                    widget.applicationStatus != 'ADMITTED')
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Enrollment is available after approval.'),
                  ),
                if (widget.applicationStatus == 'ADMITTED')
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Admission is complete.'),
                  ),
                const SizedBox(height: 16),
                if (hasExistingFee) ...[
                  const Text(
                    'Existing Admission Fee',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Fee ID: $effectiveFeeId'),
                  if (feeAmount != null) Text('Total Fee: ₹$feeAmount'),
                  if (paidAmount != null) Text('Paid Amount: ₹$paidAmount'),
                  if (feeStatus != null) Text('Payment Status: $feeStatus'),
                  const SizedBox(height: 12),
                ] else ...[
                  const Text(
                    'No admission fee generated yet.',
                    style: TextStyle(color: Colors.orange),
                  ),
                  if (widget.applicationStatus != 'FEE_PENDING')
                    const Text(
                        'Enroll the approved applicant before generating a fee.'),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: hasExistingFee
                        ? 'Collection Amount'
                        : 'Admission Fee Amount',
                    prefixText: '₹ ',
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                if (!hasExistingFee)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed:
                          isLoading || !canGenerateFee || !canSubmitAmount
                              ? null
                              : () => generateFee(amount),
                      child: const Text('Generate Admission Fee'),
                    ),
                  ),
                if (hasExistingFee) ...[
                  DropdownButtonFormField<String>(
                    initialValue: paymentMode,
                    decoration: const InputDecoration(
                      labelText: 'Payment Mode',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'CASH',
                        child: Text('Cash'),
                      ),
                      DropdownMenuItem(
                        value: 'UPI',
                        child: Text('UPI'),
                      ),
                      DropdownMenuItem(
                        value: 'BANK_TRANSFER',
                        child: Text('Bank Transfer'),
                      ),
                      DropdownMenuItem(
                        value: 'CHEQUE',
                        child: Text('Cheque'),
                      ),
                      DropdownMenuItem(
                        value: 'OTHER',
                        child: Text('Other'),
                      ),
                    ],
                    onChanged: isLoading
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => paymentMode = value);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading || !canCollect
                          ? null
                          : () => runAction(
                                () => ref
                                    .read(
                                      admissionsPaymentNotifierProvider
                                          .notifier,
                                    )
                                    .collectAdmissionFee(
                                      feeId: effectiveFeeId,
                                      amount: amount,
                                      paymentMode: paymentMode,
                                      note: 'Admission fee payment',
                                    ),
                                'Payment collected successfully',
                                onSuccess: () {
                                  ref.invalidate(
                                    admissionFeeProvider(
                                      widget.applicationId,
                                    ),
                                  );

                                  ref.invalidate(
                                    admissionPaymentHistoryProvider(
                                      effectiveFeeId,
                                    ),
                                  );

                                  ref.invalidate(
                                    admissionApplicationStatusProvider(
                                      widget.applicationId,
                                    ),
                                  );
                                },
                              ),
                      child: const Text('Collect Admission Fee'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AdmissionPaymentHistory(
                    key: ValueKey(effectiveFeeId),
                    feeId: effectiveFeeId,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: isLoading || !canVerifyPayment
                          ? null
                          : () => runAction(
                                () => ref
                                    .read(
                                      admissionsPaymentNotifierProvider
                                          .notifier,
                                    )
                                    .verifyAdmissionPayment(
                                      widget.applicationId,
                                    ),
                                'Admission payment verified successfully',
                                onSuccess: () {
                                  ref.invalidate(
                                    admissionApplicationStatusProvider(
                                      widget.applicationId,
                                    ),
                                  );

                                  ref.invalidate(
                                    admissionFeeProvider(
                                      widget.applicationId,
                                    ),
                                  );

                                  ref.invalidate(
                                    admissionPaymentHistoryProvider(
                                      effectiveFeeId,
                                    ),
                                  );
                                },
                              ),
                      child: const Text('Verify Payment'),
                    ),
                  ),
                ],
                if (isLoading) ...[
                  const SizedBox(height: 16),
                  const Center(
                    child: CircularProgressIndicator(),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
