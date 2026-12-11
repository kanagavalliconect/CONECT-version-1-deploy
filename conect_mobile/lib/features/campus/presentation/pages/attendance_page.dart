import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/campus_providers.dart';

class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({super.key});

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _status = 'ALL';
  String _dateRange = 'All dates';
  static const _dateRanges = [
    'All dates',
    'Last 30 days',
    'Last 90 days',
    'This year'
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(attendanceProvider);
    await ref.read(attendanceProvider.future);
  }

  bool _withinRange(DateTime date) {
    final now = DateTime.now();
    switch (_dateRange) {
      case 'Last 30 days':
        return !date.isBefore(now.subtract(const Duration(days: 30)));
      case 'Last 90 days':
        return !date.isBefore(now.subtract(const Duration(days: 90)));
      case 'This year':
        return date.year == now.year;
      default:
        return true;
    }
  }

  List<AttendanceModel> _filter(List<AttendanceModel> records) {
    final filtered = records.where((record) {
      final statusMatch =
          _status == 'ALL' || record.status.toUpperCase() == _status;
      final searchable = <String>[
        DateFormat('EEE, dd MMM yyyy').format(record.date),
        record.status,
        record.gate ?? '',
        if (record.checkIn != null)
          DateFormat('hh:mm a').format(record.checkIn!),
        if (record.checkOut != null)
          DateFormat('hh:mm a').format(record.checkOut!),
      ];
      final queryMatch = _query.isEmpty ||
          searchable.any((s) => s.toLowerCase().contains(_query));
      return statusMatch && _withinRange(record.date) && queryMatch;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  int _count(List<AttendanceModel> records, String status) =>
      records.where((record) => record.status.toUpperCase() == status).length;

  Color _statusColor(ThemeTokens t, String status) {
    switch (status.toUpperCase()) {
      case 'PRESENT':
        return t.success;
      case 'ABSENT':
        return t.danger;
      case 'LATE':
        return t.warning;
      default:
        return t.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final attendance = ref.watch(attendanceProvider);
    final isParent =
        ref.watch(authProvider).user?.role.toUpperCase() == 'PARENT';
    return Scaffold(
      drawer: const AppDrawer(),
      backgroundColor: t.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.appBar,
        foregroundColor: isParent ? Colors.white : t.appBarText,
        iconTheme: IconThemeData(color: isParent ? Colors.white : t.appBarIcon),
        elevation: 0,
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        title: Text(
          isParent ? 'Child Attendance' : 'My Attendance',
          style: TextStyle(
            color: isParent ? Colors.white : t.appBarText,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
              tooltip: 'Refresh attendance',
              onPressed: _refresh,
              icon: Icon(Icons.refresh_rounded, color: isParent ? Colors.white : t.appBarIcon)),
          const SizedBox(width: 4),
        ],
      ),
      body: attendance.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (error, _) => _errorView(t, error),
        data: (data) {
          final records = _filter(data.records);
          final present = _count(data.records, 'PRESENT');
          final absent = _count(data.records, 'ABSENT');
          final late = _count(data.records, 'LATE');
          return RefreshIndicator(
            color: t.primary,
            onRefresh: _refresh,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxWidth =
                    constraints.maxWidth > 760 ? 760.0 : constraints.maxWidth;
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: maxWidth,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      children: [
                        _overview(t, data, present),
                        const SizedBox(height: 12),
                        LayoutBuilder(builder: (context, box) {
                          final w = box.maxWidth;
                          final cardWidth = w >= 560
                              ? (w - 20) / 3
                              : w < 340
                                  ? w
                                  : (w - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _stat(t, cardWidth, 'PRESENT', present, t.success,
                                  Icons.check_circle_outline),
                              _stat(t, cardWidth, 'ABSENT', absent, t.danger,
                                  Icons.cancel_outlined),
                              _stat(t, cardWidth, 'LATE', late, t.warning,
                                  Icons.schedule_rounded),
                            ],
                          );
                        }),
                        const SizedBox(height: 18),
                        Row(children: [
                          Expanded(
                              child: Text('Attendance history',
                                  style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800))),
                          Text('${records.length} records',
                              style:
                                  TextStyle(color: t.textMuted, fontSize: 12)),
                        ]),
                        const SizedBox(height: 10),
                        _filters(t),
                        const SizedBox(height: 10),
                        if (records.isEmpty)
                          _emptyView(t)
                        else
                          ...records.map((record) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _record(t, record),
                              )),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _overview(ThemeTokens t, AttendanceData data, int present) {
    final percent = data.percent.clamp(0, 100);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: t.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('Attendance overview',
                  style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800))),
          Text('$percent%',
              style: TextStyle(
                  color: t.primary, fontSize: 22, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: t.primary.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(t.primary)),
        ),
        const SizedBox(height: 7),
        Text('$present present out of ${data.total} recorded days',
            style: TextStyle(color: t.textMuted, fontSize: 12)),
      ]),
    );
  }

  Widget _stat(ThemeTokens t, double width, String status, int value,
      Color color, IconData icon) {
    final selected = _status == status;
    final label = status[0] + status.substring(1).toLowerCase();
    return SizedBox(
      width: width,
      child: Material(
        color: selected ? color.withValues(alpha: 0.08) : t.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => setState(() => _status = selected ? 'ALL' : status),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: selected ? color : t.border)),
            child: Row(children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('$value',
                        style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w900)),
                    Text(label,
                        style: TextStyle(color: t.textMuted, fontSize: 11)),
                  ])),
              if (selected)
                Icon(Icons.filter_alt_rounded, size: 16, color: color),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _filters(ThemeTokens t) => Column(children: [
        TextField(
          controller: _searchController,
          onChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
          style: TextStyle(color: t.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search date, status or gate',
            hintStyle: TextStyle(color: t.textMuted, fontSize: 13),
            prefixIcon: Icon(Icons.search_rounded, color: t.textMuted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                    icon: Icon(Icons.close_rounded, color: t.textMuted),
                  ),
            filled: true,
            fillColor: t.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 11),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.border)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.border)),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                  children: ['ALL', 'PRESENT', 'ABSENT', 'LATE'].map((value) {
                final selected = value == _status;
                final label = value == 'ALL'
                    ? 'All'
                    : value[0] + value.substring(1).toLowerCase();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(label),
                    selected: selected,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selectedColor: t.primary,
                    backgroundColor: t.surface,
                    side: BorderSide(color: selected ? t.primary : t.border),
                    labelStyle: TextStyle(
                        color: selected ? Colors.white : t.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                    onSelected: (_) => setState(() => _status = value),
                  ),
                );
              }).toList()),
            ),
          ),
          const SizedBox(width: 7),
          SizedBox(
            width: 128,
            child: DropdownButtonFormField<String>(
              initialValue: _dateRange,
              isExpanded: true,
              decoration: InputDecoration(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                filled: true,
                fillColor: t.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.border)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.border)),
              ),
              style: TextStyle(color: t.textPrimary, fontSize: 11),
              items: _dateRanges
                  .map((value) => DropdownMenuItem(
                      value: value,
                      child: Text(value, overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _dateRange = value);
              },
            ),
          ),
        ]),
      ]);

  Widget _record(ThemeTokens t, AttendanceModel record) {
    final status = record.status.toUpperCase();
    final color = _statusColor(t, status);
    final inTime = record.checkIn == null
        ? '--'
        : DateFormat('hh:mm a').format(record.checkIn!);
    final outTime = record.checkOut == null
        ? '--'
        : DateFormat('hh:mm a').format(record.checkOut!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: t.border)),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(Icons.calendar_today_rounded, color: color, size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEE, dd MMM yyyy').format(record.date),
              style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Wrap(spacing: 9, runSpacing: 3, children: [
            _meta(t, Icons.login_rounded, 'In $inTime'),
            _meta(t, Icons.logout_rounded, 'Out $outTime'),
            if (record.gate?.trim().isNotEmpty == true)
              _meta(t, Icons.meeting_room_outlined, record.gate!),
          ]),
        ])),
        const SizedBox(width: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20)),
          child: Text(status.replaceAll('_', ' '),
              style: TextStyle(
                  color: color, fontSize: 10, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }

  Widget _meta(ThemeTokens t, IconData icon, String value) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: t.textMuted),
          const SizedBox(width: 3),
          Text(value, style: TextStyle(color: t.textMuted, fontSize: 10))
        ],
      );

  Widget _emptyView(ThemeTokens t) {
    final filtered =
        _status != 'ALL' || _dateRange != 'All dates' || _query.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border)),
      child: Column(children: [
        Icon(filtered ? Icons.filter_alt_off_rounded : Icons.event_busy_rounded,
            size: 34, color: t.textMuted),
        const SizedBox(height: 8),
        Text(filtered ? 'No matching attendance records' : 'No records yet',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700)),
        if (filtered)
          TextButton(
            onPressed: () {
              _searchController.clear();
              setState(() {
                _query = '';
                _status = 'ALL';
                _dateRange = 'All dates';
              });
            },
            child: Text('Clear filters', style: TextStyle(color: t.primary)),
          ),
      ]),
    );
  }

  Widget _errorView(ThemeTokens t, Object error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline_rounded, size: 42, color: t.danger),
            const SizedBox(height: 10),
            Text('Unable to load attendance',
                style: TextStyle(
                    color: t.textPrimary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('$error',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textMuted, fontSize: 12)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _refresh,
              style: FilledButton.styleFrom(
                  backgroundColor: t.buttonPrimary,
                  foregroundColor: t.buttonText),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ]),
        ),
      );
}
