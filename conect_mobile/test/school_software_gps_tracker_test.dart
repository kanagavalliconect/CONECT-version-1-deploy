import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:conect_mobile/features/campus/data/services/school_software_gps_tracker.dart';

SchoolSoftwareGpsFix fix(double latitude) => SchoolSoftwareGpsFix(
      latitude: latitude,
      longitude: 20,
      recordedAt: DateTime.utc(2026, 1, 1),
      speedKmh: 30,
    );

void main() {
  test('streams valid observations during a trip and stops on request',
      () async {
    final locations = StreamController<SchoolSoftwareGpsFix>();
    final sent = <String>[];
    final tracker = SchoolSoftwareGpsTracker(
        locations: () => locations.stream,
        send: (trip, location) async {
          sent.add('$trip:${location.latitude}');
        });
    await tracker.start('trip');
    expect(tracker.state, SchoolSoftwareGpsState.waiting);
    locations.add(fix(10));
    locations.add(fix(100));
    await Future<void>.delayed(Duration.zero);
    expect(sent, ['trip:10.0']);
    expect(tracker.state, SchoolSoftwareGpsState.tracking);
    await tracker.stop();
    expect(tracker.state, SchoolSoftwareGpsState.stopped);
    await tracker.dispose();
    await locations.close();
  });

  test('retries a failed observation without sending later fixes first',
      () async {
    final locations = StreamController<SchoolSoftwareGpsFix>();
    final attempts = <double>[];
    final tracker = SchoolSoftwareGpsTracker(
        locations: () => locations.stream,
        retryDelay: const Duration(milliseconds: 10),
        send: (trip, location) async {
          attempts.add(location.latitude);
          if (attempts.length == 1) throw StateError('offline');
        });
    await tracker.start('trip');
    locations.add(fix(10));
    locations.add(fix(11));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(attempts, [10, 10, 11]);
    await tracker.dispose();
    await locations.close();
  });
}
