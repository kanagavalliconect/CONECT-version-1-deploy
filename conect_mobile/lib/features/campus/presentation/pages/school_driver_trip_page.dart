import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models/school_transport_trip_view.dart';
import '../../data/models/school_transport_boarding.dart';
import '../../data/services/school_software_gps_tracker.dart';
import '../../data/services/school_device_location_source.dart';
import 'school_transport_boarding_page.dart';

/// Driver controls for an assigned trip. Actions return the refreshed trip view.
class SchoolDriverTripPage extends StatefulWidget {
  const SchoolDriverTripPage({
    super.key,
    required this.trip,
    required this.onStart,
    required this.onComplete,
    required this.onStopArrival,
    this.onReportIssue,
    this.onBoarding,
    this.onDropOff,
    this.onSos,
    this.roster,
    this.onRecordAttendance,
    this.softwareTracker,
    this.onSendLocation,
  });

  final SchoolTransportTripView trip;
  final Future<SchoolTransportTripView> Function() onStart;
  final Future<SchoolTransportTripView> Function() onComplete;
  final Future<SchoolTransportTripView> Function(String stopId) onStopArrival;
  final VoidCallback? onReportIssue;
  final VoidCallback? onBoarding;
  final VoidCallback? onDropOff;
  final VoidCallback? onSos;
  final List<SchoolTransportBoardingStudent>? roster;
  final Future<List<SchoolTransportBoardingStudent>> Function(
      String assignmentId, String event)? onRecordAttendance;
  final SchoolSoftwareGpsTracker? softwareTracker;
  final Future<void> Function(String tripId, SchoolSoftwareGpsFix fix)?
      onSendLocation;

  @override
  State<SchoolDriverTripPage> createState() => _SchoolDriverTripPageState();
}

class _SchoolDriverTripPageState extends State<SchoolDriverTripPage> {
  late SchoolTransportTripView _trip = widget.trip;
  late List<SchoolTransportBoardingStudent>? _roster = widget.roster;
  bool _busy = false;
  SchoolSoftwareGpsTracker? _ownedTracker;
  SchoolSoftwareGpsTracker? get _tracker =>
      widget.softwareTracker ?? _ownedTracker;

  void _createTracker() {
    if (widget.softwareTracker == null && widget.onSendLocation != null) {
      _ownedTracker = createSchoolDeviceGpsTracker(
        send: (trip, fix) => widget.onSendLocation!(trip, fix),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _createTracker();
    _syncTracking();
  }

  void _syncTracking() {
    final tracker = _tracker;
    if (tracker == null) return;
    if (_trip.status == 'IN_PROGRESS') {
      unawaited(tracker.start(_trip.tripId));
    } else {
      unawaited(tracker.stop());
    }
  }

  @override
  void dispose() {
    if (_ownedTracker != null) {
      unawaited(_ownedTracker!.dispose());
    } else if (_tracker != null) {
      unawaited(_tracker!.stop());
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant SchoolDriverTripPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trip != widget.trip) _trip = widget.trip;
    if (oldWidget.roster != widget.roster) _roster = widget.roster;
    if (oldWidget.softwareTracker != widget.softwareTracker ||
        (oldWidget.onSendLocation == null) != (widget.onSendLocation == null)) {
      final owned = _ownedTracker;
      _ownedTracker = null;
      if (owned != null) {
        unawaited(owned.dispose());
      } else if (oldWidget.softwareTracker != null) {
        unawaited(oldWidget.softwareTracker!.stop());
      }
      _createTracker();
      _syncTracking();
    } else if (oldWidget.trip != widget.trip) {
      _syncTracking();
    }
  }

  void _attendance(String event) {
    final record = widget.onRecordAttendance;
    final roster = _roster;
    if (record == null || roster == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SchoolTransportBoardingPage(
              students: roster,
              event: event,
              onRecord: (id, kind) async {
                final result = await record(id, kind);
                if (mounted) setState(() => _roster = result);
                return result;
              },
            )));
  }

  Future<void> _run(Future<SchoolTransportTripView> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      if (mounted) {
        setState(() => _trip = result);
        _syncTracking();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not update the trip. Please retry.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheduled = _trip.status == 'SCHEDULED';
    final active = _trip.status == 'IN_PROGRESS';
    final next = _trip.stops.where((s) => !s.completed).firstOrNull;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: const Text('Driver app'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_trip.snapshot.busNumber,
                        style: Theme.of(context).textTheme.titleLarge),
                    Text(_trip.snapshot.routeName ?? 'Route'),
                    const SizedBox(height: 8),
                    Text(
                        '${_trip.direction.replaceAll('_', ' ')} · ${_trip.status.replaceAll('_', ' ')}'),
                    if (active && _tracker != null)
                      StreamBuilder<SchoolSoftwareGpsState>(
                        stream: _tracker!.states,
                        initialData: _tracker!.state,
                        builder: (context, state) => Text(switch (state.data) {
                          SchoolSoftwareGpsState.tracking =>
                            'Software GPS · tracking',
                          SchoolSoftwareGpsState.waiting =>
                            'Software GPS · waiting for location',
                          SchoolSoftwareGpsState.retrying =>
                            'Software GPS · retrying upload',
                          SchoolSoftwareGpsState.unavailable =>
                            'Software GPS · unavailable',
                          _ => 'Software GPS · stopped',
                        }),
                      ),
                    if (_busy)
                      const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: LinearProgressIndicator()),
                    if (scheduled || active) ...[
                      const SizedBox(height: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: active
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF0F172A)),
                        onPressed: _busy
                            ? null
                            : () => _run(
                                scheduled ? widget.onStart : widget.onComplete),
                        child: Text(scheduled ? 'Start trip' : 'End trip'),
                      ),
                    ],
                  ]),
            ),
          ),
          const SizedBox(height: 12),
          Text('Route stops', style: Theme.of(context).textTheme.titleLarge),
          for (final stop in _trip.stops)
            Card(
              child: ListTile(
                leading: Icon(stop.completed
                    ? Icons.check_circle
                    : Icons.location_on_outlined),
                title: Text(stop.name),
                subtitle: Text(stop.completed
                    ? 'Arrival confirmed'
                    : stop.id == next?.id
                        ? 'Next stop'
                        : 'Upcoming'),
                trailing: active && !stop.completed && stop.id == next?.id
                    ? TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(() => widget.onStopArrival(stop.id)),
                        child: const Text('Confirm'),
                      )
                    : null,
              ),
            ),
          if (active) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (_roster != null && widget.onRecordAttendance != null) ...[
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A)),
                  onPressed: () => _attendance('BOARDED'),
                  child: const Text('Boarding'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A)),
                  onPressed: () => _attendance(_trip.direction == 'RETURN'
                      ? 'DROPPED_OFF'
                      : 'REACHED_SCHOOL'),
                  child: Text(_trip.direction == 'RETURN'
                      ? 'Drop-off'
                      : 'School arrival'),
                ),
              ] else ...[
                if (widget.onBoarding != null)
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A)),
                    onPressed: widget.onBoarding,
                    child: const Text('Boarding'),
                  ),
                if (widget.onDropOff != null)
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A)),
                    onPressed: widget.onDropOff,
                    child: const Text('Drop-off'),
                  ),
              ],
            ]),
          ],
          if (widget.onSos != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626)),
              onPressed: widget.onSos,
              icon: const Icon(Icons.sos),
              label: const Text('SOS'),
            ),
          if (widget.onReportIssue != null)
            OutlinedButton.icon(
              onPressed: widget.onReportIssue,
              icon: const Icon(Icons.report_outlined),
              label: const Text('Report transport issue'),
            ),
        ],
      ),
    );
  }
}
