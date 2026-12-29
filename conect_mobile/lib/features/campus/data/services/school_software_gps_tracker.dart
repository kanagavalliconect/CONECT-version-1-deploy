import 'dart:async';

/// A location observation from the device's location provider.
class SchoolSoftwareGpsFix {
  const SchoolSoftwareGpsFix(
      {required this.latitude,
      required this.longitude,
      required this.recordedAt,
      this.speedKmh,
      this.heading,
      this.accuracyMeters});

  final double latitude;
  final double longitude;
  final DateTime recordedAt;
  final double? speedKmh;
  final double? heading;
  final double? accuracyMeters;

  bool get isValid =>
      latitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.isFinite &&
      longitude.abs() <= 180;

  Map<String, dynamic> toJson(String tripId) => {
        'tripId': tripId,
        'source': 'SOFTWARE',
        'latitude': latitude,
        'longitude': longitude,
        'updatedAt': recordedAt.toUtc().toIso8601String(),
        if (speedKmh != null) 'speedKmh': speedKmh,
        if (heading != null) 'heading': heading,
        if (accuracyMeters != null) 'accuracyMeters': accuracyMeters,
      };
}

enum SchoolSoftwareGpsState {
  stopped,
  waiting,
  tracking,
  retrying,
  unavailable
}

/// Owns the location stream only while a driver trip is active.
/// The caller supplies the platform location stream and the observation sender.
class SchoolSoftwareGpsTracker {
  SchoolSoftwareGpsTracker(
      {required this.locations,
      required this.send,
      this.retryDelay = const Duration(seconds: 15)});

  final Stream<SchoolSoftwareGpsFix> Function() locations;
  final Future<void> Function(String tripId, SchoolSoftwareGpsFix fix) send;
  final Duration retryDelay;
  final _states = StreamController<SchoolSoftwareGpsState>.broadcast();
  final _pending = <SchoolSoftwareGpsFix>[];
  StreamSubscription<SchoolSoftwareGpsFix>? _subscription;
  Timer? _retry;
  String? _tripId;
  int _generation = 0;
  bool _sending = false;
  bool _disposed = false;
  SchoolSoftwareGpsState state = SchoolSoftwareGpsState.stopped;
  Stream<SchoolSoftwareGpsState> get states => _states.stream;

  void _setState(SchoolSoftwareGpsState value) {
    if (state == value || _disposed) return;
    state = value;
    _states.add(value);
  }

  Future<void> start(String tripId) async {
    if (_disposed ||
        (_tripId == tripId && state != SchoolSoftwareGpsState.unavailable))
      return;
    final requestedGeneration = _generation + 1;
    await stop();
    if (_disposed || _generation != requestedGeneration) return;
    final generation = ++_generation;
    _tripId = tripId;
    _setState(SchoolSoftwareGpsState.waiting);
    try {
      _subscription = locations().listen((fix) {
        if (generation != _generation || !fix.isValid) return;
        _pending.add(fix);
        if (_pending.length > 100) _pending.removeAt(0);
        _flush(generation);
      }, onError: (Object _) {
        if (generation == _generation)
          _setState(SchoolSoftwareGpsState.unavailable);
      }, onDone: () {
        if (generation == _generation)
          _setState(SchoolSoftwareGpsState.unavailable);
      });
    } catch (_) {
      _setState(SchoolSoftwareGpsState.unavailable);
    }
  }

  Future<void> _flush(int generation) async {
    if (_sending ||
        (_retry?.isActive ?? false) ||
        generation != _generation ||
        _tripId == null) return;
    _sending = true;
    try {
      while (_pending.isNotEmpty && generation == _generation) {
        final fix = _pending.first;
        try {
          await send(_tripId!, fix);
        } catch (_) {
          if (generation == _generation) {
            _setState(SchoolSoftwareGpsState.retrying);
            _retry?.cancel();
            _retry = Timer(retryDelay, () {
              _retry = null;
              _flush(generation);
            });
          }
          return;
        }
        if (generation != _generation) return;
        if (_pending.isNotEmpty && identical(_pending.first, fix))
          _pending.removeAt(0);
        _setState(SchoolSoftwareGpsState.tracking);
      }
    } finally {
      _sending = false;
      if (generation != _generation && _pending.isNotEmpty && _tripId != null) {
        _flush(_generation);
      }
    }
  }

  Future<void> stop() async {
    ++_generation;
    _tripId = null;
    _retry?.cancel();
    _retry = null;
    _pending.clear();
    final subscription = _subscription;
    _subscription = null;
    _setState(SchoolSoftwareGpsState.stopped);
    await subscription?.cancel();
  }

  Future<void> dispose() async {
    _disposed = true;
    await stop();
    await _states.close();
  }
}
