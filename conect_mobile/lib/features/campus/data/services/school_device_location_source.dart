import 'package:geolocator/geolocator.dart';

import 'school_software_gps_tracker.dart';

SchoolSoftwareGpsTracker createSchoolDeviceGpsTracker({
  required Future<void> Function(String tripId, SchoolSoftwareGpsFix fix) send,
}) =>
    SchoolSoftwareGpsTracker(locations: schoolDeviceLocationStream, send: send);

/// Converts foreground device positions into School transport observations.
Stream<SchoolSoftwareGpsFix> schoolDeviceLocationStream() =>
    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).map((position) => SchoolSoftwareGpsFix(
          latitude: position.latitude,
          longitude: position.longitude,
          recordedAt: position.timestamp,
          speedKmh: position.speed.isFinite && position.speed >= 0
              ? position.speed * 3.6
              : null,
          heading: position.heading.isFinite && position.heading >= 0
              ? position.heading
              : null,
          accuracyMeters: position.accuracy.isFinite && position.accuracy >= 0
              ? position.accuracy
              : null,
        ));
