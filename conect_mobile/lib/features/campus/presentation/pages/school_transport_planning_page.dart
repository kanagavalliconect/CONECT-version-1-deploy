import 'package:flutter/material.dart';

import '../../data/models/school_transport_planning.dart';

/// School transport planning workspace. The caller supplies current data and actions.
class SchoolTransportPlanningPage extends StatefulWidget {
  const SchoolTransportPlanningPage({
    super.key,
    required this.routes,
    required this.vehicles,
    required this.trips,
    required this.onCreateRoute,
    required this.onCreateVehicle,
    required this.onScheduleTrip,
    required this.onRefresh,
    this.onUpdateRoute,
    this.onUpdateVehicle,
  });

  final List<SchoolTransportRoute> routes;
  final List<SchoolTransportVehicle> vehicles;
  final List<SchoolTransportScheduledTrip> trips;
  final Future<void> Function(String name, List<SchoolTransportStop> stops)
      onCreateRoute;
  final Future<void> Function(String number, int capacity) onCreateVehicle;
  final Future<void> Function(
          String routeId, String vehicleId, DateTime time, String direction)
      onScheduleTrip;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String id, String name, bool active)?
      onUpdateRoute;
  final Future<void> Function(
      String id, String number, int capacity, bool active)? onUpdateVehicle;

  @override
  State<SchoolTransportPlanningPage> createState() =>
      _SchoolTransportPlanningPageState();
}

class _SchoolTransportPlanningPageState
    extends State<SchoolTransportPlanningPage> {
  bool _busy = false;

  Future<({String name, int? capacity, bool active})?> _editDetails(
      String title, String initialName, bool initialActive,
      [int? initialCapacity]) {
    var name = initialName;
    var capacity = initialCapacity;
    var active = initialActive;
    final key = GlobalKey<FormState>();
    return showDialog<({String name, int? capacity, bool active})>(
      context: context,
      builder: (context) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
                title: Text(title),
                content: Form(
                    key: key,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextFormField(
                          initialValue: name,
                          onChanged: (v) => name = v.trim(),
                          decoration: const InputDecoration(
                              labelText: 'Name or number'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Enter a value'
                              : null),
                      if (initialCapacity != null)
                        TextFormField(
                            initialValue: '$initialCapacity',
                            keyboardType: TextInputType.number,
                            onChanged: (v) => capacity = int.tryParse(v),
                            decoration:
                                const InputDecoration(labelText: 'Capacity'),
                            validator: (v) => (int.tryParse(v ?? '') ?? 0) < 1
                                ? 'Enter a positive capacity'
                                : null),
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Active'),
                          value: active,
                          onChanged: (v) => update(() => active = v)),
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A)),
                      onPressed: () {
                        if (key.currentState!.validate())
                          Navigator.pop(context,
                              (name: name, capacity: capacity, active: active));
                      },
                      child: const Text('Save'))
                ],
              )),
    );
  }

  Future<void> _editRoute(SchoolTransportRoute route) async {
    final result = await _editDetails('Edit route', route.name, route.active);
    if (result != null && mounted && widget.onUpdateRoute != null) {
      await _save(
          () => widget.onUpdateRoute!(route.id, result.name, result.active));
    }
  }

  Future<void> _editVehicle(SchoolTransportVehicle vehicle) async {
    final result = await _editDetails(
        'Edit vehicle', vehicle.number, vehicle.active, vehicle.capacity);
    if (result != null &&
        result.capacity != null &&
        mounted &&
        widget.onUpdateVehicle != null) {
      await _save(() => widget.onUpdateVehicle!(
          vehicle.id, result.name, result.capacity!, result.active));
    }
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Could not update transport planning. Please retry.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _vehicle() async {
    var number = '';
    var capacity = 0;
    final key = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Add vehicle'),
              content: Form(
                  key: key,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                        onSaved: (v) => number = v!.trim(),
                        decoration: const InputDecoration(
                            labelText: 'Registration number'),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Enter a number'
                            : null),
                    TextFormField(
                        onSaved: (v) => capacity = int.parse(v!),
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Capacity'),
                        validator: (v) => (int.tryParse(v ?? '') ?? 0) < 1
                            ? 'Enter a positive capacity'
                            : null),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A)),
                    onPressed: () {
                      if (key.currentState!.validate()) {
                        key.currentState!.save();
                        Navigator.pop(context, true);
                      }
                    },
                    child: const Text('Save'))
              ],
            ));
    if (confirmed == true && mounted) {
      await _save(() => widget.onCreateVehicle(number, capacity));
    }
  }

  Future<void> _route() async {
    var name = '';
    final rows = List.generate(2, (_) => _StopFields());
    final key = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
              builder: (context, update) => AlertDialog(
                title: const Text('Create route'),
                content: SizedBox(
                    width: 400,
                    child: Form(
                        key: key,
                        child: SingleChildScrollView(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            TextFormField(
                                onSaved: (v) => name = v!.trim(),
                                decoration: const InputDecoration(
                                    labelText: 'Route name'),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Enter a route name'
                                    : null),
                            for (var i = 0; i < rows.length; i++) ...[
                              const Divider(),
                              Text('Stop ${i + 1}'),
                              TextFormField(
                                  onSaved: (v) => rows[i].name = v!.trim(),
                                  decoration: const InputDecoration(
                                      labelText: 'Stop name'),
                                  validator: (v) =>
                                      v == null || v.trim().isEmpty
                                          ? 'Enter a stop name'
                                          : null),
                              TextFormField(
                                  onSaved: (v) =>
                                      rows[i].latitude = double.parse(v!),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true, signed: true),
                                  decoration: const InputDecoration(
                                      labelText: 'Latitude'),
                                  validator: (v) => _coordinate(v, 90)),
                              TextFormField(
                                  onSaved: (v) =>
                                      rows[i].longitude = double.parse(v!),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true, signed: true),
                                  decoration: const InputDecoration(
                                      labelText: 'Longitude'),
                                  validator: (v) => _coordinate(v, 180)),
                            ],
                            TextButton.icon(
                                onPressed: () =>
                                    update(() => rows.add(_StopFields())),
                                icon: const Icon(Icons.add),
                                label: const Text('Add stop')),
                          ]),
                        ))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A)),
                      onPressed: () {
                        if (key.currentState!.validate()) {
                          key.currentState!.save();
                          Navigator.pop(context, true);
                        }
                      },
                      child: const Text('Save'))
                ],
              ),
            ));
    final stops = confirmed == true
        ? rows
            .map((r) => SchoolTransportStop(
                  r.name,
                  r.latitude,
                  r.longitude,
                ))
            .toList()
        : <SchoolTransportStop>[];
    if (confirmed == true && mounted) {
      await _save(() => widget.onCreateRoute(name, stops));
    }
  }

  String? _coordinate(String? value, double limit) {
    final number = double.tryParse(value ?? '');
    return number == null || !number.isFinite || number.abs() > limit
        ? 'Enter a valid coordinate'
        : null;
  }

  Future<void> _schedule() async {
    final routes = widget.routes.where((r) => r.active).toList();
    final vehicles = widget.vehicles.where((v) => v.active).toList();
    if (routes.isEmpty || vehicles.isEmpty) return;
    var route = routes.first.id;
    var vehicle = vehicles.first.id;
    var direction = 'OUTBOUND';
    var date = DateTime.now();
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
              builder: (context, update) => AlertDialog(
                title: const Text('Schedule trip'),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                      initialValue: route,
                      decoration: const InputDecoration(labelText: 'Route'),
                      items: routes
                          .map((r) => DropdownMenuItem(
                              value: r.id, child: Text(r.name)))
                          .toList(),
                      onChanged: (v) => update(() => route = v!)),
                  DropdownButtonFormField<String>(
                      initialValue: vehicle,
                      decoration: const InputDecoration(labelText: 'Vehicle'),
                      items: vehicles
                          .map((v) => DropdownMenuItem(
                              value: v.id, child: Text(v.number)))
                          .toList(),
                      onChanged: (v) => update(() => vehicle = v!)),
                  DropdownButtonFormField<String>(
                      initialValue: direction,
                      decoration: const InputDecoration(labelText: 'Direction'),
                      items: const [
                        DropdownMenuItem(
                            value: 'OUTBOUND', child: Text('Outbound')),
                        DropdownMenuItem(value: 'RETURN', child: Text('Return'))
                      ],
                      onChanged: (v) => update(() => direction = v!)),
                  TextButton(
                      onPressed: () async {
                        final day = await showDatePicker(
                            context: context,
                            initialDate: date,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100));
                        if (day == null || !context.mounted) return;
                        final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(date));
                        if (time != null && context.mounted) {
                          update(() => date = DateTime(day.year, day.month,
                              day.day, time.hour, time.minute));
                        }
                      },
                      child: Text(date.toLocal().toString().split('.').first)),
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A)),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Schedule'))
                ],
              ),
            ));
    if (confirmed == true && mounted) {
      await _save(() => widget.onScheduleTrip(route, vehicle, date, direction));
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              title: const Text('School transport'),
              actions: [
                IconButton(
                    onPressed: _busy ? null : () => _save(widget.onRefresh),
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh'),
              ],
              bottom: const TabBar(tabs: [
                Tab(text: 'Trips'),
                Tab(text: 'Routes'),
                Tab(text: 'Vehicles')
              ])),
          body: Column(children: [
            if (_busy) const LinearProgressIndicator(),
            Expanded(
                child: TabBarView(children: [
              ListView(padding: const EdgeInsets.all(16), children: [
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A)),
                    onPressed: _busy ||
                            !widget.routes.any((r) => r.active) ||
                            !widget.vehicles.any((v) => v.active)
                        ? null
                        : _schedule,
                    icon: const Icon(Icons.add),
                    label: const Text('Schedule trip')),
                if (widget.trips.isEmpty)
                  const ListTile(title: Text('No trips in this period')),
                for (final t in widget.trips)
                  Card(
                      child: ListTile(
                          title: Text('${t.busNumber} · ${t.routeName}'),
                          subtitle: Text('${t.scheduledAt} · ${t.direction}'),
                          trailing: Text(t.status.replaceAll('_', ' ')))),
              ]),
              ListView(padding: const EdgeInsets.all(16), children: [
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A)),
                    onPressed: _busy ? null : _route,
                    icon: const Icon(Icons.add),
                    label: const Text('Create route')),
                if (widget.routes.isEmpty)
                  const ListTile(title: Text('No routes yet')),
                for (final r in widget.routes)
                  Card(
                      child: ListTile(
                          title: Text(r.name),
                          subtitle: Text(
                              '${r.stops.length} stops · ${r.active ? 'Active' : 'Inactive'}'),
                          trailing: widget.onUpdateRoute == null
                              ? null
                              : IconButton(
                                  onPressed: _busy ? null : () => _editRoute(r),
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'Edit route',
                                ))),
              ]),
              ListView(padding: const EdgeInsets.all(16), children: [
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A)),
                    onPressed: _busy ? null : _vehicle,
                    icon: const Icon(Icons.add),
                    label: const Text('Add vehicle')),
                if (widget.vehicles.isEmpty)
                  const ListTile(title: Text('No vehicles yet')),
                for (final v in widget.vehicles)
                  Card(
                      child: ListTile(
                          title: Text(v.number),
                          subtitle: Text(
                              'Capacity ${v.capacity} · ${v.active ? 'Active' : 'Inactive'}'),
                          trailing: widget.onUpdateVehicle == null
                              ? null
                              : IconButton(
                                  onPressed:
                                      _busy ? null : () => _editVehicle(v),
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'Edit vehicle',
                                ))),
              ]),
            ])),
          ]),
        ),
      );
}

class _StopFields {
  String name = '';
  double latitude = 0;
  double longitude = 0;
}
