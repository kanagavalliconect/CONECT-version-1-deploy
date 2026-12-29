import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:conect_mobile/features/campus/data/models/school_transport_trip_view.dart';
import 'package:conect_mobile/features/campus/presentation/pages/school_driver_trip_page.dart';
import 'package:conect_mobile/features/campus/presentation/pages/school_transport_planning_page.dart';
import 'package:conect_mobile/features/campus/presentation/pages/bus_tracking_page.dart';
import 'package:conect_mobile/features/campus/presentation/pages/school_transport_fleet_dashboard.dart';
import 'package:conect_mobile/features/campus/presentation/pages/school_transport_monitoring_views.dart';
import 'package:conect_mobile/features/campus/data/models/school_transport_planning.dart';
import 'package:conect_mobile/features/campus/data/models/school_transport_boarding.dart';
import 'package:conect_mobile/features/campus/presentation/pages/school_transport_boarding_page.dart';
import 'package:conect_mobile/features/campus/presentation/pages/school_transport_reports_page.dart';

SchoolTransportTripView trip(String status) =>
    SchoolTransportTripView.fromJson({
      'id': 'trip-1',
      'busNumber': 'Bus 1',
      'routeName': 'Route 1',
      'status': status,
      'direction': 'OUTBOUND',
      'stops': [
        {
          'id': 'stop-1',
          'name': 'First stop',
          'latitude': 10,
          'longitude': 20,
          'completed': false
        },
      ],
    });

void main() {
  testWidgets('manual boarding requires confirmation and updates the roster',
      (tester) async {
    String? recorded;
    await tester.pumpWidget(MaterialApp(
        home: SchoolTransportBoardingPage(
      students: const [
        SchoolTransportBoardingStudent(
            assignmentId: 'a', name: 'Student A', stopName: 'North')
      ],
      event: 'BOARDED',
      onRecord: (id, event) async {
        recorded = '$id:$event';
        return const [
          SchoolTransportBoardingStudent(
              assignmentId: 'a',
              name: 'Student A',
              stopName: 'North',
              events: {'BOARDED'})
        ];
      },
    )));
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm').last);
    await tester.pumpAndSettle();
    expect(recorded, 'a:BOARDED');
    expect(find.text('Confirmed'), findsOneWidget);
  });

  test('trip view keeps stop estimates separate from trip end ETA', () {
    final view = SchoolTransportTripView.fromJson({
      'id': 'trip',
      'busNumber': 'BUS-01',
      'routeName': 'North',
      'status': 'IN_PROGRESS',
      'estimate': {'etaMinutes': 25, 'remainingDistanceKm': 10},
      'stops': [
        {
          'id': 'stop',
          'name': 'Pickup',
          'latitude': 10,
          'longitude': 20,
          'etaMinutes': 5,
          'distanceToStopKm': 2
        },
      ],
    });
    expect(view.snapshot.eta, '25 min');
    expect(view.snapshot.stops.single.eta, '5 min');
    expect(view.snapshot.stops.single.distance, '2.0 km');
  });

  testWidgets('vehicle edits can deactivate a vehicle', (tester) async {
    bool? active;
    await tester.pumpWidget(MaterialApp(
        home: SchoolTransportPlanningPage(
      routes: const [],
      vehicles: const [SchoolTransportVehicle('v', 'BUS-01', 40)],
      trips: const [],
      onCreateRoute: (_, __) async {},
      onCreateVehicle: (_, __) async {},
      onScheduleTrip: (_, __, ___, ____) async {},
      onRefresh: () async {},
      onUpdateVehicle: (_, __, ___, value) async {
        active = value;
      },
    )));
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit vehicle'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(active, false);
  });

  testWidgets('reports display supplied totals', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: SchoolTransportReportsPage(
      loadReport: (_, __) async => const SchoolTransportReport(
        totals: {'trips': 3, 'distanceKm': 12},
        routes: [],
        vehicles: [],
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('12.0'), findsOneWidget);
  });

  testWidgets('fleet map supports zoom and refreshed positions',
      (tester) async {
    Widget map(double latitude) => MaterialApp(
            home: Scaffold(
                body: SizedBox(
          height: 350,
          child: SchoolFleetMap(buses: [
            BusTrackingSnapshot(
                busNumber: 'BUS-01',
                updatedAt: DateTime.now(),
                position: BusMapPoint(latitude, 20))
          ]),
        )));
    await tester.pumpWidget(map(10));
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    await tester.pumpWidget(map(10.001));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byTooltip('Zoom out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fleet dashboard searches buses and opens sections',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: SchoolTransportFleetDashboard(
      buses: const [
        BusTrackingSnapshot(busNumber: 'BUS-01', routeName: 'North'),
        BusTrackingSnapshot(busNumber: 'BUS-02', routeName: 'South')
      ],
      metrics: const {'Total buses': 2},
      onSelectBus: (_) {},
      sections: {'Routes & stops': (_) => const Text('Route section')},
    )));
    expect(find.text('School Transport Dashboard'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'North');
    await tester.pumpAndSettle();
    expect(find.text('BUS-01'), findsOneWidget);
    expect(find.text('BUS-02'), findsNothing);
    await tester.tap(find.text('Routes & stops'));
    await tester.pumpAndSettle();
    expect(find.text('Route section'), findsOneWidget);
  });

  testWidgets('teacher transport view filters classes', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: SchoolTeacherTransportPage(students: [
      SchoolStudentTransportRow(
          student: 'Student A',
          bus: 'Bus 1',
          status: 'ON_THE_WAY',
          className: 'Class A'),
      SchoolStudentTransportRow(
          student: 'Student B',
          bus: 'Bus 2',
          status: 'REACHED_SCHOOL',
          className: 'Class B'),
    ])));
    expect(find.text('Student A'), findsOneWidget);
    expect(find.text('Student B'), findsNothing);
  });

  testWidgets('driver starts a trip and confirms an arrival', (tester) async {
    String? confirmed;
    await tester.pumpWidget(MaterialApp(
        home: SchoolDriverTripPage(
      trip: trip('SCHEDULED'),
      onStart: () async => trip('IN_PROGRESS'),
      onComplete: () async => trip('COMPLETED'),
      onStopArrival: (id) async {
        confirmed = id;
        return trip('IN_PROGRESS');
      },
    )));
    await tester.tap(find.text('Start trip'));
    await tester.pumpAndSettle();
    expect(find.text('End trip'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(confirmed, 'stop-1');
  });

  testWidgets('vehicle form saves validated details', (tester) async {
    String? number;
    int? capacity;
    await tester.pumpWidget(MaterialApp(
        home: SchoolTransportPlanningPage(
      routes: const [],
      vehicles: const [],
      trips: const [],
      onCreateRoute: (_, __) async {},
      onCreateVehicle: (n, c) async {
        number = n;
        capacity = c;
      },
      onScheduleTrip: (_, __, ___, ____) async {},
      onRefresh: () async {},
    )));
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add vehicle'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'BUS-01');
    await tester.enterText(fields.at(1), '40');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(number, 'BUS-01');
    expect(capacity, 40);
  });
}
