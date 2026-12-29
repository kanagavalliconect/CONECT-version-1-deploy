class SchoolTransportRoute {
  const SchoolTransportRoute(this.id, this.name, this.stops,
      {this.active = true});
  final String id;
  final String name;
  final List<SchoolTransportStop> stops;
  final bool active;

  factory SchoolTransportRoute.fromJson(Map<String, dynamic> json) =>
      SchoolTransportRoute(
        json['id'] as String,
        json['name'] as String,
        (json['stops'] as List? ?? const [])
            .whereType<Map>()
            .map((s) => SchoolTransportStop(
                  s['name'] as String,
                  (s['latitude'] as num).toDouble(),
                  (s['longitude'] as num).toDouble(),
                ))
            .toList(),
        active: json['active'] != false,
      );
}

class SchoolTransportStop {
  const SchoolTransportStop(this.name, this.latitude, this.longitude);
  final String name;
  final double latitude;
  final double longitude;
}

class SchoolTransportVehicle {
  const SchoolTransportVehicle(this.id, this.number, this.capacity,
      {this.active = true});
  final String id;
  final String number;
  final int capacity;
  final bool active;

  factory SchoolTransportVehicle.fromJson(Map<String, dynamic> json) =>
      SchoolTransportVehicle(json['id'] as String, json['number'] as String,
          json['capacity'] as int,
          active: json['active'] != false);
}

class SchoolTransportScheduledTrip {
  const SchoolTransportScheduledTrip(this.id, this.routeName, this.busNumber,
      this.scheduledAt, this.status, this.direction);
  final String id;
  final String routeName;
  final String busNumber;
  final DateTime scheduledAt;
  final String status;
  final String direction;

  factory SchoolTransportScheduledTrip.fromJson(Map<String, dynamic> json) =>
      SchoolTransportScheduledTrip(
        json['id'] as String,
        (json['route'] as Map)['name'] as String,
        (json['vehicle'] as Map)['number'] as String,
        DateTime.parse(json['scheduledAt'] as String).toLocal(),
        json['status'] as String,
        json['direction'] as String,
      );
}
