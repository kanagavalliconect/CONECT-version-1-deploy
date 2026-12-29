import 'package:flutter/material.dart';

const _navy = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _border = Color(0xFFE2E8F0);
const _green = Color(0xFF16A34A);

class SchoolStudentTransportRow {
  const SchoolStudentTransportRow(
      {required this.student,
      required this.bus,
      required this.status,
      this.eta,
      required this.className});
  final String student;
  final String bus;
  final String status;
  final String? eta;
  final String className;
}

/// Class transport overview using the supplied class records.
class SchoolTeacherTransportPage extends StatefulWidget {
  const SchoolTeacherTransportPage(
      {super.key, required this.students, this.onAlerts});
  final List<SchoolStudentTransportRow> students;
  final VoidCallback? onAlerts;

  @override
  State<SchoolTeacherTransportPage> createState() =>
      _SchoolTeacherTransportPageState();
}

class _SchoolTeacherTransportPageState
    extends State<SchoolTeacherTransportPage> {
  String? selectedClass;

  @override
  Widget build(BuildContext context) {
    final classes = widget.students.map((s) => s.className).toSet().toList()
      ..sort();
    final current =
        classes.contains(selectedClass) ? selectedClass : classes.firstOrNull;
    final rows = widget.students.where((s) => s.className == current).toList();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          title: const Text('Teacher Dashboard')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (classes.isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: current,
            decoration: const InputDecoration(
                labelText: 'Class', border: OutlineInputBorder()),
            items: classes
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => selectedClass = v),
          ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _stat('Transport users', rows.length.toString()),
          _stat('On the way',
              rows.where((s) => s.status == 'ON_THE_WAY').length.toString()),
          _stat(
              'Reached school',
              rows
                  .where((s) => s.status == 'REACHED_SCHOOL')
                  .length
                  .toString()),
        ]),
        const SizedBox(height: 20),
        const Text('Students transport status',
            style: TextStyle(
                color: _navy, fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 8),
        if (rows.isEmpty) const Text('No transport records available.'),
        for (final s in rows)
          _panel(ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(s.student,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, color: _navy)),
            subtitle: Text(
                '${s.bus} · ${s.status.replaceAll('_', ' ').toLowerCase()}'),
            trailing: s.eta == null
                ? null
                : Text(s.eta!, style: const TextStyle(color: _green)),
          )),
        if (widget.onAlerts != null)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _navy),
            onPressed: widget.onAlerts,
            icon: const Icon(Icons.notifications_outlined),
            label: const Text('View alerts'),
          ),
      ]),
    );
  }
}

class SchoolDeviceDisplay {
  const SchoolDeviceDisplay(
      {required this.name,
      required this.bus,
      this.status,
      this.battery,
      this.signal,
      this.network,
      this.lastUpdate,
      this.model,
      this.firmware,
      this.logs = const []});
  final String name;
  final String bus;
  final String? status;
  final String? battery;
  final String? signal;
  final String? network;
  final String? lastUpdate;
  final String? model;
  final String? firmware;
  final List<String> logs;
}

class SchoolDeviceMonitoringPage extends StatelessWidget {
  const SchoolDeviceMonitoringPage(
      {super.key, required this.device, this.onViewDevices});
  final SchoolDeviceDisplay device;
  final VoidCallback? onViewDevices;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            title: const Text('Hardware Device Monitoring'),
            bottom: const TabBar(tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Health'),
              Tab(text: 'Logs')
            ]),
          ),
          body: TabBarView(children: [
            ListView(padding: const EdgeInsets.all(16), children: [
              _panel(ListTile(
                leading: const Icon(Icons.memory, color: _navy),
                title: Text(device.name,
                    style: const TextStyle(
                        color: _navy, fontWeight: FontWeight.w800)),
                subtitle: Text(device.bus),
                trailing: Text(device.status ?? 'Unknown'),
              )),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _stat('Battery', device.battery ?? '—'),
                _stat('GPS signal', device.signal ?? '—'),
                _stat('Network', device.network ?? '—'),
              ]),
              const SizedBox(height: 12),
              _panel(Column(children: [
                _field('Last update', device.lastUpdate),
                _field('Device model', device.model),
                _field('Firmware', device.firmware),
              ])),
              if (onViewDevices != null)
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _navy),
                    onPressed: onViewDevices,
                    child: const Text('View all devices')),
            ]),
            ListView(padding: const EdgeInsets.all(16), children: [
              _panel(Column(children: [
                _field('Battery', device.battery),
                _field('GPS signal', device.signal),
                _field('Network', device.network)
              ])),
            ]),
            ListView(padding: const EdgeInsets.all(16), children: [
              if (device.logs.isEmpty) const Text('No device logs available.'),
              for (final log in device.logs) _panel(ListTile(title: Text(log))),
            ]),
          ]),
        ),
      );
}

Widget _stat(String label, String value) => Container(
      constraints: const BoxConstraints(minWidth: 98),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 5),
        Text(value,
            style: const TextStyle(
                color: _navy, fontWeight: FontWeight.w800, fontSize: 20)),
      ]),
    );

Widget _panel(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _border)),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );

Widget _field(String label, String? value) => ListTile(
      title: Text(label, style: const TextStyle(color: _muted)),
      trailing: Text(value ?? '—',
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
    );
