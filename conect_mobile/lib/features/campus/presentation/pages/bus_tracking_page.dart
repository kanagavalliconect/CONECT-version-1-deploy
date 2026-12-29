import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import 'school_transport_fleet_dashboard.dart';
import 'school_transport_monitoring_views.dart';

/// Display data supplied by the School transport integration.
class BusTrackingSnapshot {
  const BusTrackingSnapshot({
    required this.busNumber,
    this.routeName,
    this.driverName,
    this.attendantName,
    this.status,
    this.source,
    this.updatedAt,
    this.position,
    this.eta,
    this.remainingDistance,
    this.progress,
    this.stops = const [],
    this.routePoints = const [],
  });

  final String busNumber;
  final String? routeName;
  final String? driverName;
  final String? attendantName;
  final String? status;
  final String? source;
  final DateTime? updatedAt;
  final BusMapPoint? position;
  final String? eta;
  final String? remainingDistance;
  final double? progress;
  final List<BusRouteStop> stops;
  final List<BusMapPoint> routePoints;
}

class BusMapPoint {
  const BusMapPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude.abs() <= 85.0511 &&
      longitude.abs() <= 180;
}

/// Map preview for the School fleet dashboard.
class SchoolFleetMap extends StatelessWidget {
  const SchoolFleetMap({super.key, required this.buses});
  final List<BusTrackingSnapshot> buses;

  @override
  Widget build(BuildContext context) {
    final located = buses.where((b) {
      final age =
          b.updatedAt == null ? null : DateTime.now().difference(b.updatedAt!);
      return b.position?.isValid == true &&
          age != null &&
          !age.isNegative &&
          age <= const Duration(minutes: 2);
    }).toList();
    if (located.isEmpty) return const _WaitingMap();
    return Stack(children: [
      Positioned.fill(
          child: _RouteMap(
        center: located.first.position!,
        bus: located.first.position!,
        stops: const [],
        route: const [],
        dark: false,
        additionalBuses: located.skip(1).map((b) => b.position!).toList(),
      )),
      const Positioned(
          right: 4,
          bottom: 4,
          child: ColoredBox(
            color: Colors.white,
            child: Text('© OpenStreetMap contributors',
                style: TextStyle(fontSize: 9, color: Color(0xFF0F172A))),
          )),
    ]);
  }
}

class BusRouteStop {
  const BusRouteStop({
    required this.name,
    this.point,
    this.completed = false,
    this.assigned = false,
    this.eta,
    this.distance,
  });

  final String name;
  final BusMapPoint? point;
  final bool completed;
  final bool assigned;
  final String? eta;
  final String? distance;
}

class BusTrackingPage extends ConsumerStatefulWidget {
  const BusTrackingPage({
    super.key,
    this.snapshot,
    this.onRefresh,
    this.onContactDriver,
    this.onReportIssue,
    this.studentName,
    this.studentClass,
    this.onTripHistory,
  });

  final BusTrackingSnapshot? snapshot;
  final Future<BusTrackingSnapshot?> Function()? onRefresh;
  final VoidCallback? onContactDriver;
  final VoidCallback? onReportIssue;
  final String? studentName;
  final String? studentClass;
  final VoidCallback? onTripHistory;

  @override
  ConsumerState<BusTrackingPage> createState() => _BusTrackingPageState();
}

class _BusTrackingPageState extends ConsumerState<BusTrackingPage> {
  static const _navy = Color(0xFF0F172A);
  static const _blue = Color(0xFF2563EB);
  static const _muted = Color(0xFF64748B);
  BusTrackingSnapshot? _snapshot;
  BusMapPoint? _selectedPoint;
  Timer? _clock;
  bool _refreshing = false;
  bool _darkMap = false;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.snapshot;
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _snapshot?.updatedAt != null) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant BusTrackingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot) {
      _snapshot = widget.snapshot;
      _selectedPoint = null;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  bool get _hasPosition => _snapshot?.position?.isValid ?? false;
  bool get _fresh {
    final time = _snapshot?.updatedAt;
    if (!_hasPosition || time == null) return false;
    final age = DateTime.now().difference(time);
    return !age.isNegative && age <= const Duration(minutes: 2);
  }

  Future<void> _refresh() async {
    final refresh = widget.onRefresh;
    if (refresh == null || _refreshing) return;
    setState(() => _refreshing = true);
    try {
      final result = await refresh();
      if (mounted) {
        setState(() {
          _snapshot = result;
          _selectedPoint = null;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not refresh bus information.')),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openExternalMap() async {
    final point = _selectedPoint ?? _snapshot?.position;
    if (point == null || !point.isValid) return;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${point.latitude},${point.longitude}',
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the map.')),
      );
    }
  }

  String _lastUpdate() {
    final time = _snapshot?.updatedAt;
    if (time == null) return 'No GPS update yet';
    final age = DateTime.now().difference(time);
    if (age.isNegative) return 'Update time unavailable';
    if (age.inMinutes < 1) return 'Updated less than a minute ago';
    if (age.inHours < 1) return 'Updated ${age.inMinutes} min ago';
    if (age.inDays < 1) return 'Updated ${age.inHours} hr ago';
    return 'Updated ${age.inDays} day(s) ago';
  }

  @override
  Widget build(BuildContext context) {
    final data = _snapshot;
    final user = ref.watch(authProvider).user;
    final schoolRole = user?.institutionType.toUpperCase() == 'SCHOOL'
        ? user?.role.toUpperCase()
        : null;
    if (data == null && widget.onRefresh == null) {
      if (schoolRole == 'ADMIN' || schoolRole == 'SUPER_ADMIN') {
        return SchoolTransportFleetDashboard(
          buses: const [],
          metrics: const {},
          organizationWide: schoolRole == 'SUPER_ADMIN',
        );
      }
      if (schoolRole == 'TEACHER') {
        return const SchoolTeacherTransportPage(students: []);
      }
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: Text(
            schoolRole == 'PARENT'
                ? 'Parent · Live Tracking'
                : schoolRole == 'STUDENT'
                    ? 'Student Transport'
                    : 'Bus Tracking',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (widget.onRefresh != null)
            IconButton(
              tooltip: 'Refresh tracking',
              onPressed: _refreshing ? null : _refresh,
              icon: _refreshing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final map = _mapPanel();
          final details = _detailsPanel(data);
          if (!wide) return _mobileJourney(data);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 3, child: map),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: details),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [map, const SizedBox(height: 16), details],
                  ),
          );
        }),
      ),
    );
  }

  Widget _mobileJourney(BusTrackingSnapshot? data) {
    final progress = data?.progress?.clamp(0.0, 1.0).toDouble();
    final next =
        data?.stops.where((s) => s.assigned && !s.completed).firstOrNull ??
            data?.stops.where((s) => !s.completed).firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.studentName != null) ...[
          _whiteCard(Row(children: [
            _badgeIcon(Icons.person_outline_rounded),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(widget.studentName!,
                      style: const TextStyle(
                          color: _navy, fontWeight: FontWeight.w800)),
                  if (widget.studentClass != null)
                    Text(widget.studentClass!,
                        style: const TextStyle(color: _muted, fontSize: 12)),
                ])),
          ])),
          const SizedBox(height: 10),
        ],
        _whiteCard(Row(children: [
          _badgeIcon(Icons.directions_bus_rounded),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(data?.busNumber ?? 'No bus assigned',
                    style: const TextStyle(
                        color: _navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
                Text(data?.routeName ?? 'Route information unavailable',
                    style: const TextStyle(color: _muted, fontSize: 12)),
                if (data?.driverName != null)
                  Text('Driver · ${data!.driverName}',
                      style: const TextStyle(color: _muted, fontSize: 12)),
              ])),
          if (widget.onContactDriver != null)
            IconButton(
                onPressed: widget.onContactDriver,
                icon: const Icon(Icons.call_outlined, color: _blue)),
        ])),
        const SizedBox(height: 14),
        Row(children: [
          const Expanded(
              child: Text('Live tracking',
                  style: TextStyle(
                      color: _navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800))),
          _statusPill(),
        ]),
        const SizedBox(height: 8),
        _mapPanel(compact: true),
        if (next != null) ...[
          const SizedBox(height: 10),
          _whiteCard(Row(children: [
            _badgeIcon(Icons.location_on_outlined),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(next.assigned ? 'Your stop' : 'Next stop',
                      style: const TextStyle(color: _muted, fontSize: 12)),
                  Text(next.name,
                      style: const TextStyle(
                          color: _navy, fontWeight: FontWeight.w800)),
                  if (_fresh && next.eta != null)
                    Text(
                        'ETA ${next.eta}${next.distance == null ? '' : ' · ${next.distance}'}',
                        style: const TextStyle(color: _muted, fontSize: 12)),
                ])),
            if (next.point?.isValid == true && _hasPosition)
              IconButton(
                  onPressed: () => setState(() => _selectedPoint = next.point),
                  icon: const Icon(Icons.chevron_right, color: _muted)),
          ])),
        ],
        const SizedBox(height: 10),
        _whiteCard(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('Journey progress',
                    style:
                        TextStyle(color: _navy, fontWeight: FontWeight.w800))),
            Text(progress == null ? '—' : '${(progress * 100).round()}%',
                style:
                    const TextStyle(color: _blue, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: progress ?? 0,
                  minHeight: 6,
                  color: _blue,
                  backgroundColor: const Color(0xFFE2E8F0))),
          const SizedBox(height: 12),
          _detail(Icons.alt_route_rounded, 'Trip status',
              data?.status ?? 'Unavailable'),
          _detail(Icons.schedule_rounded, 'Trip end ETA',
              _fresh ? data?.eta ?? '—' : '—'),
          _detail(Icons.route_rounded, 'Remaining distance',
              _fresh ? data?.remainingDistance ?? '—' : '—'),
          _detail(Icons.update_rounded, 'GPS update', _lastUpdate()),
        ])),
        const SizedBox(height: 10),
        _detailsPanel(data),
        if (widget.onTripHistory != null || widget.onReportIssue != null) ...[
          const SizedBox(height: 12),
          if (widget.onTripHistory != null)
            OutlinedButton.icon(
                onPressed: widget.onTripHistory,
                icon: const Icon(Icons.history),
                label: const Text('Trip history')),
          if (widget.onReportIssue != null)
            OutlinedButton.icon(
                onPressed: widget.onReportIssue,
                icon: const Icon(Icons.report_outlined),
                label: const Text('Report an issue')),
        ],
      ],
    );
  }

  Widget _whiteCard(Widget child) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0))),
        child: child,
      );

  Widget _badgeIcon(IconData icon) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: _navy),
      );

  Widget _mapPanel({bool compact = false}) {
    final center = _selectedPoint ?? _snapshot?.position;
    final hasMap = center != null && center.isValid && _hasPosition;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!compact)
        Row(children: [
          const Expanded(
            child: Text('Journey map',
                style: TextStyle(
                    color: _navy, fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          _statusPill(),
        ]),
      if (!compact) const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: compact ? 230 : 360,
          child: Stack(children: [
            Positioned.fill(
              child: hasMap
                  ? _RouteMap(
                      center: center,
                      bus: _snapshot!.position!,
                      stops: _snapshot!.stops,
                      route: _snapshot!.routePoints,
                      dark: _darkMap,
                    )
                  : const _WaitingMap(),
            ),
            if (hasMap) ...[
              Positioned(
                top: 12,
                right: 12,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: IconButton(
                    tooltip: 'Toggle map appearance',
                    onPressed: () => setState(() => _darkMap = !_darkMap),
                    icon: Icon(_darkMap ? Icons.light_mode : Icons.dark_mode,
                        color: _navy),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: IconButton(
                    tooltip: 'Center on bus',
                    onPressed: () => setState(() => _selectedPoint = null),
                    icon: const Icon(Icons.my_location, color: _navy),
                  ),
                ),
              ),
              const Positioned(
                right: 5,
                bottom: 4,
                child: ColoredBox(
                  color: Colors.white,
                  child: Padding(
                    padding: EdgeInsets.all(3),
                    child: Text('© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 9, color: _navy)),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
      if (hasMap && !compact)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _openExternalMap,
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Open in Google Maps'),
          ),
        ),
    ]);
  }

  Widget _statusPill() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _fresh ? const Color(0xFFDCFCE7) : const Color(0xFFFFEDD5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle,
              size: 8,
              color:
                  _fresh ? const Color(0xFF15803D) : const Color(0xFFC2410C)),
          const SizedBox(width: 6),
          Text(
              _fresh
                  ? 'Live'
                  : _hasPosition
                      ? 'Stale GPS'
                      : 'Waiting for GPS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color:
                    _fresh ? const Color(0xFF166534) : const Color(0xFF9A3412),
              )),
        ]),
      );

  Widget _detailsPanel(BusTrackingSnapshot? data) {
    final progress = data?.progress?.clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.directions_bus_rounded, color: _blue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(data?.busNumber ?? 'No bus assigned',
                  style: const TextStyle(
                      color: _navy, fontSize: 18, fontWeight: FontWeight.w800)),
              Text(data?.routeName ?? 'Route information unavailable',
                  style: const TextStyle(color: _muted, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        const Divider(color: Color(0xFFE2E8F0)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: _stat(Icons.schedule_rounded, 'Trip end ETA',
                  _fresh ? data?.eta ?? '—' : '—')),
          const SizedBox(width: 10),
          Expanded(
              child: _stat(Icons.route_rounded, 'Distance',
                  _fresh ? data?.remainingDistance ?? '—' : '—')),
        ]),
        const SizedBox(height: 16),
        _detail(Icons.alt_route_rounded, 'Trip status',
            data?.status ?? 'Unavailable'),
        _detail(Icons.gps_fixed_rounded, 'Tracking source',
            data?.source ?? 'Unavailable'),
        _detail(Icons.update_rounded, 'Last update', _lastUpdate()),
        _detail(Icons.person_outline_rounded, 'Driver',
            data?.driverName ?? 'Unavailable'),
        _detail(Icons.badge_outlined, 'Attendant',
            data?.attendantName ?? 'Unavailable'),
        if (progress != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            const Expanded(
                child: Text('Journey progress',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, color: _navy))),
            Text('${(progress * 100).round()}%',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, color: _blue)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: progress, minHeight: 6),
          ),
        ],
        const SizedBox(height: 16),
        const Text('Route stops',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: _navy)),
        const SizedBox(height: 8),
        if (data == null || data.stops.isEmpty)
          const Text('Stops will appear when a route is available.',
              style: TextStyle(fontSize: 13, color: _muted))
        else
          for (final stop in data.stops)
            Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    stop.completed
                        ? Icons.check_circle_rounded
                        : Icons.location_on_outlined,
                    color: stop.completed ? const Color(0xFF16A34A) : _blue,
                  ),
                  title: Text(stop.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(stop.assigned
                      ? 'Assigned stop'
                      : stop.completed
                          ? 'Completed'
                          : 'Upcoming'),
                  onTap: stop.point?.isValid == true && _hasPosition
                      ? () => setState(() => _selectedPoint = stop.point)
                      : null,
                )),
        if (widget.onContactDriver != null || widget.onReportIssue != null) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (widget.onContactDriver != null)
              OutlinedButton.icon(
                  onPressed: widget.onContactDriver,
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Contact driver')),
            if (widget.onReportIssue != null)
              OutlinedButton.icon(
                  onPressed: widget.onReportIssue,
                  icon: const Icon(Icons.report_outlined),
                  label: const Text('Report issue')),
          ]),
        ],
      ]),
    );
  }

  Widget _stat(IconData icon, String label, String value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: _blue, size: 20),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
          Text(value,
              style:
                  const TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _detail(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: _muted, size: 18),
          const SizedBox(width: 9),
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: _muted, fontSize: 13))),
          Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                      color: _navy,
                      fontSize: 13,
                      fontWeight: FontWeight.w600))),
        ]),
      );
}

class _WaitingMap extends StatelessWidget {
  const _WaitingMap();

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _MapIllustration(),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x180F172A),
                    blurRadius: 18,
                    offset: Offset(0, 5)),
              ],
            ),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_searching_rounded,
                  color: Color(0xFF2563EB), size: 30),
              SizedBox(height: 8),
              Text('Waiting for bus location',
                  style: TextStyle(
                      color: Color(0xFF0F172A), fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('The map appears when GPS data is available.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
            ]),
          ),
        ),
      );
}

/// Decorative background for the empty state, with no geographic data.
class _MapIllustration extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xFFE8F0E8));
    final blocks = Paint()..color = const Color(0xFFDCE9D9);
    for (var i = 0; i < 8; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
              (i % 4) * size.width / 4 + 8,
              (i ~/ 4) * size.height / 2 + 8,
              size.width / 4 - 16,
              size.height / 2 - 16),
          const Radius.circular(12),
        ),
        blocks,
      );
    }
    final road = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(size.width * i / 4, 0),
          Offset(size.width * i / 4, size.height), road);
    }
    canvas.drawLine(
        Offset(0, size.height / 2), Offset(size.width, size.height / 2), road);
    canvas.drawLine(Offset(0, size.height * .8),
        Offset(size.width, size.height * .18), road);
  }

  @override
  bool shouldRepaint(covariant _MapIllustration oldDelegate) => false;
}

class _RouteMap extends StatefulWidget {
  const _RouteMap({
    super.key,
    required this.center,
    required this.bus,
    required this.stops,
    required this.route,
    required this.dark,
    this.additionalBuses = const [],
  });

  final BusMapPoint center;
  final BusMapPoint bus;
  final List<BusRouteStop> stops;
  final List<BusMapPoint> route;
  final bool dark;
  final List<BusMapPoint> additionalBuses;
  static const zoom = 15;
  static const tileSize = 256.0;
  static const worldSize = tileSize * (1 << zoom);

  static Offset project(BusMapPoint p) {
    final lat = p.latitude * math.pi / 180;
    return Offset(
      (p.longitude + 180) / 360 * worldSize,
      (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) /
          2 *
          worldSize,
    );
  }

  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap>
    with SingleTickerProviderStateMixin {
  late Offset _center = _RouteMap.project(widget.center);
  double _scale = 1;
  double _startScale = 1;
  Offset _gestureAnchor = Offset.zero;
  late final AnimationController _follow;
  Offset _fromCenter = Offset.zero;
  Offset _toCenter = Offset.zero;

  @override
  void initState() {
    super.initState();
    _follow = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650))
      ..addListener(() {
        setState(() => _center = Offset.lerp(_fromCenter, _toCenter,
            Curves.easeInOut.transform(_follow.value))!);
      });
  }

  @override
  void didUpdateWidget(covariant _RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.center.latitude != widget.center.latitude ||
        oldWidget.center.longitude != widget.center.longitude) {
      _fromCenter = _center;
      _toCenter = _RouteMap.project(widget.center);
      _follow.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _follow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final viewportCenter = Offset(size.width / 2, size.height / 2);
        final level = (math.log(_scale) / math.ln2).floor().clamp(0, 3);
        final zoom = _RouteMap.zoom + level;
        final baseTileSize = _RouteMap.tileSize / (1 << level);
        final origin = _center - viewportCenter / _scale;
        final tiles = <Widget>[];
        final firstX = (origin.dx / baseTileSize).floor();
        final firstY = (origin.dy / baseTileSize).floor();
        final lastX =
            ((origin.dx + size.width / _scale) / baseTileSize).floor();
        final lastY =
            ((origin.dy + size.height / _scale) / baseTileSize).floor();
        for (var x = firstX; x <= lastX; x++) {
          for (var y = firstY; y <= lastY; y++) {
            if (y < 0 || y >= (1 << zoom)) continue;
            final wrappedX = x % (1 << zoom);
            tiles.add(Positioned(
              left: (x * baseTileSize - origin.dx) * _scale,
              top: (y * baseTileSize - origin.dy) * _scale,
              width: baseTileSize * _scale,
              height: baseTileSize * _scale,
              child: ColorFiltered(
                colorFilter: widget.dark
                    ? const ColorFilter.matrix([
                        -.75,
                        0,
                        0,
                        0,
                        190,
                        0,
                        -.75,
                        0,
                        0,
                        190,
                        0,
                        0,
                        -.75,
                        0,
                        190,
                        0,
                        0,
                        0,
                        1,
                        0,
                      ])
                    : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                child: Image.network(
                  'https://tile.openstreetmap.org/$zoom/$wrappedX/$y.png',
                  fit: BoxFit.fill,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Color(0xFFE2E8F0)),
                ),
              ),
            ));
          }
        }
        Offset local(BusMapPoint point) =>
            (_RouteMap.project(point) - origin) * _scale;
        final points = widget.route.where((p) => p.isValid).map(local).toList();
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _follow.stop();
            _startScale = _scale;
            _gestureAnchor =
                _center + (details.localFocalPoint - viewportCenter) / _scale;
          },
          onScaleUpdate: (details) {
            setState(() {
              _scale = (_startScale * details.scale).clamp(1.0, 8.0);
              final next = _gestureAnchor -
                  (details.localFocalPoint - viewportCenter) / _scale;
              _center =
                  Offset(next.dx, next.dy.clamp(0.0, _RouteMap.worldSize));
            });
          },
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: ClipRect(
              child: Stack(clipBehavior: Clip.none, children: [
                ...tiles,
                if (points.length > 1)
                  Positioned.fill(
                      child: CustomPaint(painter: _RouteLine(points))),
                for (final stop in widget.stops)
                  if (stop.point?.isValid == true)
                    Positioned(
                      left: local(stop.point!).dx - 10,
                      top: local(stop.point!).dy - 10,
                      child: Icon(Icons.location_on_rounded,
                          size: 20,
                          color: stop.completed
                              ? Colors.green
                              : const Color(0xFFEA580C)),
                    ),
                for (final point in widget.additionalBuses)
                  Positioned(
                    left: local(point).dx - 15,
                    top: local(point).dy - 15,
                    child: const CircleAvatar(
                      radius: 15,
                      backgroundColor: Color(0xFF16A34A),
                      child: Icon(Icons.directions_bus_rounded,
                          size: 18, color: Colors.white),
                    ),
                  ),
                Positioned.fill(
                    child: IgnorePointer(
                        child: TweenAnimationBuilder<Offset>(
                  tween: Tween(
                      begin: _RouteMap.project(widget.bus),
                      end: _RouteMap.project(widget.bus)),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeInOut,
                  builder: (context, world, _) {
                    final point = (world - origin) * _scale;
                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned(
                        left: point.dx - 18,
                        top: point.dy - 18,
                        child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                                color: Color(0xFF2563EB),
                                shape: BoxShape.circle),
                            child: const Icon(Icons.directions_bus_rounded,
                                color: Colors.white, size: 21)),
                      )
                    ]);
                  },
                ))),
                Positioned(
                    right: 10,
                    top: 55,
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            tooltip: 'Zoom in',
                            onPressed: () => setState(
                                () => _scale = (_scale * 2).clamp(1.0, 8.0)),
                            icon: const Icon(Icons.add)),
                        IconButton(
                            tooltip: 'Zoom out',
                            onPressed: () => setState(
                                () => _scale = (_scale / 2).clamp(1.0, 8.0)),
                            icon: const Icon(Icons.remove)),
                      ]),
                    )),
              ]),
            ),
          ),
        );
      });
}

class _RouteLine extends CustomPainter {
  const _RouteLine(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF2563EB)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(covariant _RouteLine oldDelegate) =>
      points != oldDelegate.points;
}
