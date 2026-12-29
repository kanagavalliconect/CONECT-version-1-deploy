import 'package:flutter/material.dart';

import 'bus_tracking_page.dart';

/// Fleet dashboard for School transport. Counts and locations come from the caller.
class SchoolTransportFleetDashboard extends StatefulWidget {
  const SchoolTransportFleetDashboard({
    super.key,
    required this.buses,
    required this.metrics,
    this.onSelectBus,
    this.organizationWide = false,
    this.sections = const {},
    this.actions = const {},
  });

  final List<BusTrackingSnapshot> buses;
  final Map<String, int?> metrics;
  final ValueChanged<BusTrackingSnapshot>? onSelectBus;
  final bool organizationWide;
  final Map<String, WidgetBuilder> sections;
  final Map<String, VoidCallback> actions;

  @override
  State<SchoolTransportFleetDashboard> createState() =>
      _SchoolTransportFleetDashboardState();
}

class _SchoolTransportFleetDashboardState
    extends State<SchoolTransportFleetDashboard> {
  static const navy = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  String selected = 'Overview';
  String query = '';

  List<String> get sections => [
        'Overview',
        if (widget.organizationWide) 'Schools',
        'Buses',
        'Drivers & attendants',
        'Routes & stops',
        'Trips',
        'Live tracking',
        'Attendance',
        'Alerts',
        'Reports',
        'Maintenance',
        'Devices',
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: Text(
              widget.organizationWide
                  ? 'Super Admin Dashboard'
                  : 'School Transport Dashboard',
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        ),
        body: LayoutBuilder(builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 900;
          final content = selected == 'Overview'
              ? _overview(desktop)
              : widget.sections[selected]?.call(context) ?? _sectionContent();
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (desktop)
              SizedBox(
                  width: 205,
                  child: ListView(padding: const EdgeInsets.all(10), children: [
                    for (final item in sections)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          selected: selected == item,
                          selectedTileColor: navy,
                          iconColor: selected == item ? Colors.white : navy,
                          textColor: selected == item ? Colors.white : navy,
                          leading: Icon(_sectionIcon(item), size: 19),
                          title: Text(item),
                          onTap: () => setState(() => selected = item),
                        ),
                      ),
                  ])),
            if (desktop) const VerticalDivider(width: 1, color: border),
            Expanded(
                child: Column(children: [
              if (!desktop)
                SizedBox(
                    height: 52,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      scrollDirection: Axis.horizontal,
                      itemCount: sections.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, i) => ChoiceChip(
                          label: Text(sections[i]),
                          selected: selected == sections[i],
                          selectedColor: const Color(0xFFDBEAFE),
                          onSelected: (_) =>
                              setState(() => selected = sections[i])),
                    )),
              Expanded(child: content),
            ])),
          ]);
        }),
      );

  Widget _overview(bool desktop) {
    final labels = widget.organizationWide
        ? [
            'Total schools',
            'Total buses',
            'Active buses',
            'Buses on trip',
            'Hardware devices',
            'Software tracking',
            'Offline devices',
            'SOS alerts'
          ]
        : [
            'Total buses',
            'Active trips',
            'Available buses',
            'Drivers',
            'Students assigned'
          ];
    final buses = widget.buses
        .where((b) => '${b.busNumber} ${b.routeName ?? ''}'
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    final list = _box(
        'Live buses',
        Column(children: [
          if (buses.isEmpty)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No buses available.')),
          for (final bus in buses)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.directions_bus_rounded, color: navy),
              title: Text(bus.busNumber,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(bus.routeName ?? 'Route unavailable'),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: widget.onSelectBus == null
                  ? null
                  : () => widget.onSelectBus!(bus),
            ),
        ]));
    final map = _box(
        widget.organizationWide ? 'Live fleet map' : 'Live map',
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(height: 300, child: SchoolFleetMap(buses: buses)),
        ));
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
          onChanged: (value) => setState(() => query = value),
          decoration: InputDecoration(
              hintText: 'Search buses or routes',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: border)))),
      // Keep the search field mounted as the results update.
      const SizedBox(height: 14),
      LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 900
            ? 5
            : box.maxWidth >= 560
                ? 3
                : 2;
        return GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.0,
            children: [
              for (var i = 0; i < labels.length; i++) _metric(labels[i], i)
            ]);
      }),
      const SizedBox(height: 16),
      if (desktop)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: list),
          const SizedBox(width: 12),
          Expanded(flex: 4, child: map),
        ])
      else ...[map, const SizedBox(height: 12), list],
      if (widget.actions.isNotEmpty) ...[
        const SizedBox(height: 12),
        _box(
            'Quick actions',
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final action in widget.actions.entries)
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: navy, foregroundColor: Colors.white),
                  onPressed: action.value,
                  child: Text(action.key),
                ),
            ])),
      ],
    ]);
  }

  Widget _sectionContent() {
    if (selected == 'Live tracking') {
      return ListView(padding: const EdgeInsets.all(16), children: [
        _box(
            'Live fleet map',
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                  height: 360, child: SchoolFleetMap(buses: widget.buses)),
            )),
      ]);
    }
    if (selected == 'Buses' ||
        selected == 'Trips' ||
        selected == 'Routes & stops') {
      final buses = widget.buses;
      return ListView(padding: const EdgeInsets.all(16), children: [
        _box(
            selected,
            Column(children: [
              if (buses.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No records available.')),
              for (final bus in buses)
                ListTile(
                  leading:
                      const Icon(Icons.directions_bus_outlined, color: navy),
                  title: Text(selected == 'Routes & stops'
                      ? bus.routeName ?? 'Route unavailable'
                      : bus.busNumber),
                  subtitle: Text(selected == 'Trips'
                      ? bus.status ?? 'Status unavailable'
                      : bus.routeName ?? 'Route unavailable'),
                  onTap: widget.onSelectBus == null
                      ? null
                      : () => widget.onSelectBus!(bus),
                ),
            ])),
      ]);
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      _box(
          selected,
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No records available.'))),
    ]);
  }

  Widget _metric(String label, int index) {
    const colors = [
      Color(0xFF2563EB),
      Color(0xFFEA580C),
      Color(0xFF16A34A),
      Color(0xFF0891B2),
      Color(0xFFDC2626)
    ];
    final color = colors[index % colors.length];
    final value = widget.metrics[label];
    return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(_sectionIcon(label), color: color, size: 25),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 12)),
                Text(value?.toString() ?? '—',
                    style: const TextStyle(
                        color: navy,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
              ])),
        ]));
  }

  Widget _box(String title, Widget child) => Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title,
                style: const TextStyle(
                    color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            child,
          ])));

  IconData _sectionIcon(String name) {
    if (name.contains('bus') || name.contains('Bus')) {
      return Icons.directions_bus_outlined;
    }
    if (name.contains('Driver') || name.contains('Students')) {
      return Icons.people_outline;
    }
    if (name.contains('Route') || name.contains('route')) {
      return Icons.alt_route;
    }
    if (name.contains('Trip')) return Icons.event_note;
    if (name.contains('tracking')) return Icons.location_on_outlined;
    if (name.contains('Device')) return Icons.memory;
    if (name.contains('Alert') || name.contains('SOS')) {
      return Icons.notifications_outlined;
    }
    if (name.contains('Maintenance')) return Icons.build_outlined;
    if (name.contains('Reports')) return Icons.bar_chart;
    if (name.contains('Attendance')) return Icons.fact_check_outlined;
    if (name.contains('Schools')) return Icons.school_outlined;
    return Icons.dashboard_outlined;
  }
}
