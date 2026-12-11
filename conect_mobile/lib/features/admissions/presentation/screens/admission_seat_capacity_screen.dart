import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_seat_model.dart';
import '../providers/admission_settings_provider.dart';

class AdmissionSeatCapacityScreen extends ConsumerStatefulWidget {
  const AdmissionSeatCapacityScreen({super.key});

  @override
  ConsumerState<AdmissionSeatCapacityScreen> createState() =>
      _AdmissionSeatCapacityScreenState();
}

class _AdmissionSeatCapacityScreenState
    extends ConsumerState<AdmissionSeatCapacityScreen> {
  final _yearController = TextEditingController(text: '2026-2027');

  @override
  void dispose() {
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _showSeatDialog({
    AdmissionSeatModel? seat,
  }) async {
    final classController = TextEditingController(
      text: seat?.className ?? '',
    );

    final sectionController = TextEditingController(
      text: seat?.section ?? '',
    );

    final capacityController = TextEditingController(
      text: seat?.capacity.toString() ?? '',
    );

    final reservedController = TextEditingController(
      text: seat?.reservedCount.toString() ?? '0',
    );

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            seat == null ? 'Add Seat Capacity' : 'Edit Seat Capacity',
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: classController,
                    decoration: const InputDecoration(
                      labelText: 'Class / Course',
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Enter class or course'
                            : null,
                  ),
                  TextFormField(
                    controller: sectionController,
                    decoration: const InputDecoration(
                      labelText: 'Section (optional)',
                    ),
                  ),
                  TextFormField(
                    controller: capacityController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Capacity',
                    ),
                    validator: (value) {
                      final number = int.tryParse(value ?? '');
                      if (number == null || number < 0) {
                        return 'Enter a valid capacity';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: reservedController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Reserved Seats',
                    ),
                    validator: (value) {
                      final number = int.tryParse(value ?? '');
                      final capacity = int.tryParse(
                        capacityController.text,
                      );

                      if (number == null ||
                          number < 0 ||
                          capacity == null ||
                          number > capacity) {
                        return 'Reserved seats cannot exceed capacity';
                      }

                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result != true) {
      classController.dispose();
      sectionController.dispose();
      capacityController.dispose();
      reservedController.dispose();
      return;
    }

    try {
      final api = ref.read(admissionSettingsApiProvider);
      final academicYear = _yearController.text.trim();

      final capacity = int.parse(capacityController.text.trim());
      final reserved = int.parse(reservedController.text.trim());

      if (seat == null) {
        await api.createSeat(
          academicYear: academicYear,
          className: classController.text.trim(),
          section: sectionController.text.trim().isEmpty
              ? null
              : sectionController.text.trim(),
          capacity: capacity,
          reservedCount: reserved,
        );
      } else {
        await api.updateSeat(
          seatId: seat.id,
          capacity: capacity,
          reservedCount: reserved,
        );
      }

      ref.invalidate(admissionSeatsProvider(academicYear));

      if (!mounted) return;

      _message('Seat capacity saved successfully');
    } catch (e) {
      if (!mounted) return;
      _message('Unable to save seat capacity: $e');
    } finally {
      classController.dispose();
      sectionController.dispose();
      capacityController.dispose();
      reservedController.dispose();
    }
  }

  Future<void> _deleteSeat(AdmissionSeatModel seat) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Seat Configuration'),
        content: Text(
          'Delete the capacity configuration for ${seat.className}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref
          .read(admissionSettingsApiProvider)
          .deleteSeat(seat.id);

      ref.invalidate(
        admissionSeatsProvider(_yearController.text.trim()),
      );

      if (!mounted) return;

      _message('Seat configuration deleted');
    } catch (e) {
      if (!mounted) return;
      _message('Unable to delete seat configuration: $e');
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final year = _yearController.text.trim();

    final seatsAsync = ref.watch(
      admissionSeatsProvider(year),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seat Capacity'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(admissionSeatsProvider(year));
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSeatDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Seats'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _yearController,
              decoration: InputDecoration(
                labelText: 'Academic Year',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    setState(() {});
                  },
                ),
              ),
              onSubmitted: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: seatsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stack) => Center(
                child: Text('Unable to load seat capacity: $error'),
              ),
              data: (seats) {
                if (seats.isEmpty) {
                  return const Center(
                    child: Text('No seat capacity configured'),
                  );
                }

                final totalCapacity = seats.fold<int>(
                  0,
                  (sum, seat) => sum + seat.capacity,
                );

                final totalReserved = seats.fold<int>(
                  0,
                  (sum, seat) => sum + seat.reservedCount,
                );

                final totalAvailable = seats.fold<int>(
                  0,
                  (sum, seat) => sum + seat.availableSeats,
                );

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _SummaryRow(
                              label: 'Total Capacity',
                              value: totalCapacity,
                            ),
                            _SummaryRow(
                              label: 'Reserved Seats',
                              value: totalReserved,
                            ),
                            _SummaryRow(
                              label: 'Available Seats',
                              value: totalAvailable,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...seats.map((seat) {
                      return Card(
                        child: ListTile(
                          title: Text(
                            seat.className +
                                (seat.section?.isNotEmpty == true
                                    ? ' - ${seat.section}'
                                    : ''),
                          ),
                          subtitle: Text(
                            'Capacity: ${seat.capacity}\n'
                            'Reserved: ${seat.reservedCount}\n'
                            'Available: ${seat.availableSeats}',
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                _showSeatDialog(seat: seat);
                              } else if (value == 'delete') {
                                _deleteSeat(seat);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final int value;

  const _SummaryRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value.toString(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}