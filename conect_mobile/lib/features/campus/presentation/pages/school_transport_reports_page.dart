import 'package:flutter/material.dart';

class SchoolTransportReport {
  const SchoolTransportReport(
      {required this.totals, required this.routes, required this.vehicles});
  final Map<String, num> totals;
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> vehicles;

  factory SchoolTransportReport.fromJson(Map<String, dynamic> json) =>
      SchoolTransportReport(
        totals: Map<String, num>.from(json['totals'] as Map),
        routes: (json['routes'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        vehicles: (json['vehicles'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
}

/// Displays the report returned for the selected date range.
class SchoolTransportReportsPage extends StatefulWidget {
  const SchoolTransportReportsPage({super.key, required this.loadReport});
  final Future<SchoolTransportReport> Function(DateTime from, DateTime until)
      loadReport;

  @override
  State<SchoolTransportReportsPage> createState() =>
      _SchoolTransportReportsPageState();
}

class _SchoolTransportReportsPageState
    extends State<SchoolTransportReportsPage> {
  static const navy = Color(0xFF0F172A);
  late DateTime from;
  late DateTime until;
  SchoolTransportReport? report;
  bool loading = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    until = DateTime(now.year, now.month, now.day + 1);
    from = DateTime(now.year, now.month, now.day - 6);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final result = await widget.loadReport(from, until);
      if (mounted) setState(() => report = result);
    } catch (_) {
      if (mounted) {
        setState(() {
          report = null;
          failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _pick() async {
    final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: DateTimeRange(
            start: from,
            end: DateTime(until.year, until.month, until.day - 1)));
    if (range == null || !mounted) return;
    from = range.start;
    until = DateTime(range.end.year, range.end.month, range.end.day + 1);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = report;
    final end = DateTime(until.year, until.month, until.day - 1);
    String date(DateTime d) => '${d.day}/${d.month}/${d.year}';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: const Text('Transport reports')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        OutlinedButton.icon(
            onPressed: loading ? null : _pick,
            icon: const Icon(Icons.date_range),
            label: Text('${date(from)} – ${date(end)}')),
        const SizedBox(height: 12),
        if (loading) const LinearProgressIndicator(),
        if (failed)
          TextButton(
              onPressed: _load,
              child: const Text('Could not load report. Retry')),
        if (data != null) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in const {
              'trips': 'Trips',
              'completed': 'Completed',
              'distanceKm': 'Distance (km)',
              'boarded': 'Boarded',
              'reachedSchool': 'Reached school',
              'droppedOff': 'Dropped off'
            }.entries)
              _tile(
                  entry.value,
                  data.totals[entry.key]?.toStringAsFixed(
                          entry.key == 'distanceKm' ? 1 : 0) ??
                      '—'),
          ]),
          const SizedBox(height: 18),
          const Text('By route',
              style: TextStyle(
                  color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
          if (data.routes.isEmpty) const Text('No trips in this period.'),
          for (final route in data.routes)
            Card(
                child: ListTile(
                    title: Text('${route['name']}'),
                    subtitle: Text('${route['trips']} trips'),
                    trailing: Text('${route['distanceKm']} km'))),
          const SizedBox(height: 18),
          const Text('By vehicle',
              style: TextStyle(
                  color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
          for (final vehicle in data.vehicles)
            Card(
                child: ListTile(
                    title: Text('${vehicle['number']}'),
                    subtitle: Text('${vehicle['trips']} trips'),
                    trailing: Text('${vehicle['distanceKm']} km'))),
        ],
      ]),
    );
  }

  Widget _tile(String label, String value) => Container(
        constraints: const BoxConstraints(minWidth: 104),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
          Text(value,
              style: const TextStyle(
                  color: navy, fontWeight: FontWeight.w800, fontSize: 21)),
        ]),
      );
}
