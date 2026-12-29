import '../../presentation/pages/bus_tracking_page.dart';

/// Converts the School transport trip view into data for the tracking screen.
class SchoolTransportTripView {
  const SchoolTransportTripView._(
      this.snapshot, this.tripId, this.direction, this.status, this.stops);

  final BusTrackingSnapshot snapshot;
  final String tripId;
  final String direction;
  final String status;
  final List<SchoolTransportStopView> stops;

  factory SchoolTransportTripView.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final bus = json['busNumber'];
    final route = json['routeName'];
    final status = json['status'];
    if (id is! String ||
        bus is! String ||
        route is! String ||
        status is! String) {
      throw const FormatException('Invalid school transport trip.');
    }
    BusMapPoint? point(dynamic value) {
      if (value is! Map) return null;
      final lat = value['latitude'];
      final lon = value['longitude'];
      if (lat is! num || lon is! num) return null;
      final result = BusMapPoint(lat.toDouble(), lon.toDouble());
      return result.isValid ? result : null;
    }

    final stops = <BusRouteStop>[];
    final stopViews = <SchoolTransportStopView>[];
    final rawStops = json['stops'];
    if (rawStops is List) {
      for (final stop in rawStops) {
        if (stop is Map && stop['name'] is String) {
          if (stop['id'] is String) {
            stopViews.add(SchoolTransportStopView(
              id: stop['id'] as String,
              name: stop['name'] as String,
              completed: stop['completed'] == true,
            ));
          }
          stops.add(BusRouteStop(
            name: stop['name'] as String,
            point: point(stop),
            completed: stop['completed'] == true,
            assigned: stop['assigned'] == true,
            eta: stop['etaMinutes'] is num
                ? '${(stop['etaMinutes'] as num).round()} min'
                : null,
            distance: stop['distanceToStopKm'] is num
                ? '${(stop['distanceToStopKm'] as num).toStringAsFixed(1)} km'
                : null,
          ));
        }
      }
    }
    final position = json['position'];
    final updatedAt = position is Map && position['updatedAt'] is String
        ? DateTime.tryParse(position['updatedAt'] as String)
        : null;
    final estimate = json['estimate'];
    final progress = estimate is Map ? estimate['progress'] : null;
    final distance = estimate is Map ? estimate['remainingDistanceKm'] : null;
    final eta = estimate is Map ? estimate['etaMinutes'] : null;
    final rawGeometry = json['routePoints'];
    final geometry = rawGeometry is List
        ? rawGeometry.map(point).whereType<BusMapPoint>().toList()
        : <BusMapPoint>[];
    return SchoolTransportTripView._(
      BusTrackingSnapshot(
        busNumber: bus,
        routeName: route,
        driverName:
            json['driverName'] is String ? json['driverName'] as String : null,
        attendantName: json['attendantName'] is String
            ? json['attendantName'] as String
            : null,
        source: json['source'] == 'SOFTWARE'
            ? 'Software GPS'
            : json['source'] == 'HARDWARE'
                ? 'Hardware GPS'
                : null,
        status: status.replaceAll('_', ' ').toLowerCase(),
        updatedAt: updatedAt,
        position: point(position),
        eta: eta is num ? '${eta.round()} min' : null,
        remainingDistance:
            distance is num ? '${distance.toStringAsFixed(1)} km' : null,
        progress: progress is num ? progress.toDouble().clamp(0.0, 1.0) : null,
        stops: stops,
        routePoints: geometry.length >= 2
            ? geometry
            : stops.map((s) => s.point).whereType<BusMapPoint>().toList(),
      ),
      id,
      json['direction'] is String ? json['direction'] as String : '',
      status,
      stopViews,
    );
  }
}

class SchoolTransportStopView {
  const SchoolTransportStopView({
    required this.id,
    required this.name,
    required this.completed,
  });

  final String id;
  final String name;
  final bool completed;
}
