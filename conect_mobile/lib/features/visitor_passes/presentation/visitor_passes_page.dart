import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr/qr.dart';

import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class VisitorPassesPage extends ConsumerStatefulWidget {
  const VisitorPassesPage({super.key, required this.role});
  final String role;

  @override
  ConsumerState<VisitorPassesPage> createState() => _VisitorPassesPageState();
}

class _VisitorPassesPageState extends ConsumerState<VisitorPassesPage> {
  static const navy = Color(0xFF0F172A);
  final MobileScannerController _scannerController = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  static const blue = Color(0xFF2563EB);
  static const muted = Color(0xFF64748B);
  final _dio = DioClient.instance.client;
  final _search = TextEditingController();
  final _gateCode = TextEditingController();
  Timer? _refreshTimer;
  bool _loading = true;
  bool _savingSettings = false;
  String? _error;
  String _status = 'ALL';
  String _category = 'ALL';
  DateTimeRange? _dateRange;
  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _options = {};
  List<Map<String, dynamic>> _passes = [];
  List<Map<String, dynamic>> _incidents = [];
  String? _selectedChildId;

  String get _role => widget.role.toUpperCase();
  bool get _admin => _role == 'ADMIN' || _role == 'SUPER_ADMIN';
  bool get _gate => _admin || _role == 'STAFF';
  bool get _teacher => _role == 'TEACHER';
  bool get _parent => _role == 'PARENT';
  bool get _canRequest => ['ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF'].contains(_role);

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _search.dispose();
    _gateCode.dispose();
    _scannerController.dispose();
    _refreshTimer?.cancel();
    super.dispose();
  }

  dynamic _data(dynamic value) => value is Map && value['data'] != null ? value['data'] : value;

  Future<void> _load({bool quiet = false}) async {
    if (!quiet && mounted) setState(() { _loading = true; _error = null; });
    try {
      final requests = <Future<Response<dynamic>>>[
        _dio.get('/visitor-passes/dashboard'),
        _dio.get('/visitor-passes/options'),
        _dio.get('/visitor-passes', queryParameters: {
          'status': _status,
          'category': _category,
          'pageSize': 100,
          if (_dateRange != null) 'from': _dateRange!.start.toIso8601String(),
          if (_dateRange != null) 'to': _dateRange!.end.toIso8601String(),
          if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
        }),
      ];
      if (_gate) requests.add(_dio.get('/visitor-passes/gate/incidents'));
      final results = await Future.wait(requests);
      final dashboard = Map<String, dynamic>.from(_data(results[0].data) as Map);
      final options = Map<String, dynamic>.from(_data(results[1].data) as Map);
      final list = _data(results[2].data);
      final rows = list is Map ? list['items'] as List? ?? [] : list as List? ?? [];
      final incidentRows = _gate ? _data(results[3].data) as List? ?? [] : [];
      if (!mounted) return;
      setState(() {
        _dashboard = dashboard;
        _options = options;
        _passes = rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _incidents = incidentRows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
        final children = options['children'] as List? ?? [];
        if (_parent && _selectedChildId == null && children.length == 1) {
          _selectedChildId = children.first['id']?.toString();
        }
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      if (quiet) return;
      setState(() { _error = DioClient.handleError(error).toString(); _loading = false; });
    } catch (error) {
      if (!mounted) return;
      if (quiet) return;
      setState(() { _error = error.toString(); _loading = false; });
    }
  }

  Future<void> _setTeacherApproval(bool enabled) async {
    setState(() => _savingSettings = true);
    try {
      await _dio.patch('/visitor-passes/settings/teacher-approval', data: {'enabled': enabled});
      setState(() => _options['teacherVisitorApprovalEnabled'] = enabled);
      _message(enabled ? 'Teacher approvals enabled.' : 'Teacher approvals disabled.');
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
    finally { if (mounted) setState(() => _savingSettings = false); }
  }

  String _text(dynamic value, [String fallback = '']) => value?.toString() ?? fallback;

  DateTime _date(dynamic value) => DateTime.tryParse(_text(value))?.toLocal() ?? DateTime.now();

  String _dateLabel(dynamic value) {
    final date = _date(value);
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _timeLabel(dynamic value) {
    final date = _date(value);
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _utcTime(DateTime day, TimeOfDay time) => DateTime(day.year, day.month, day.day, time.hour, time.minute).toUtc().toIso8601String();

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _requestVisit() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final purpose = TextEditingController();
    final studentName = TextEditingController();
    final admission = TextEditingController();
    final className = TextEditingController();
    final organization = TextEditingController();
    final remarks = TextEditingController();
    final address = TextEditingController();
    final department = TextEditingController();
    final governmentIdType = TextEditingController();
    final governmentIdNumber = TextEditingController();
    final children = _options['children'] as List? ?? [];
    final staff = _options['staff'] as List? ?? [];
    final allCategories = (_options['categories'] as List? ?? ['Parent / Guardian', 'Guest']).map((v) => v.toString()).toList();
    final categories = _role == 'STUDENT' ? ['Parent / Guardian', 'Other'] : allCategories;
    String category = _role == 'STUDENT' ? 'Parent / Guardian' : categories.first;
    String relationship = 'Father';
    String? meetingPersonId;
    PlatformFile? visitorPhoto;
    String? childId = _selectedChildId;
    DateTime visitDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay arrival = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay departure = const TimeOfDay(hour: 16, minute: 0);
    bool sending = false;
    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: !sending,
      builder: (dialogContext) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: const Text('Request a visitor appointment'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(child: Form(
            key: formKey,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_parent && children.isNotEmpty) DropdownButtonFormField<String>(
                value: childId,
                decoration: const InputDecoration(labelText: 'Child'),
                items: children.map((child) => DropdownMenuItem<String>(value: child['id'].toString(), child: Text('${child['name']}'))).toList(),
                onChanged: (value) => update(() => childId = value),
              ),
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Visitor full name'), validator: (value) => value == null || value.trim().isEmpty ? 'Enter the visitor name' : null),
              TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number'), validator: (value) => value == null || value.trim().length < 7 ? 'Enter a valid mobile number' : null),
              TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (optional)')),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () async { final result = await FilePicker.pickFiles(type: FileType.image, withData: true); if (result?.files.isNotEmpty == true) update(() => visitorPhoto = result!.files.first); }, icon: const Icon(Icons.add_a_photo_outlined), label: Text(visitorPhoto?.name ?? 'Add visitor photo (optional)'))),
              DropdownButtonFormField<String>(value: category, decoration: const InputDecoration(labelText: 'Visitor category'), items: categories.map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(), onChanged: (value) => update(() => category = value ?? category)),
              if (_role == 'STUDENT') DropdownButtonFormField<String>(value: relationship, decoration: const InputDecoration(labelText: 'Relationship'), items: ['Father', 'Mother', 'Guardian', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (value) => update(() => relationship = value ?? relationship)),
              if (_admin || _teacher || _role == 'STAFF' || _parent || _role == 'STUDENT') DropdownButtonFormField<String>(value: meetingPersonId, decoration: const InputDecoration(labelText: 'Person to meet (optional)'), items: [const DropdownMenuItem<String>(value: null, child: Text('Not assigned')), ...staff.map((row) => DropdownMenuItem<String>(value: row['id'].toString(), child: Text('${row['name']} · ${row['role']}')))], onChanged: (value) => update(() => meetingPersonId = value)),
              TextFormField(controller: organization, decoration: const InputDecoration(labelText: 'Organization (optional)')),
              if (_admin) TextFormField(controller: department, decoration: const InputDecoration(labelText: 'Department (optional)')),
              if (_admin) TextFormField(controller: address, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Visitor address (optional)')),
              if (_admin) TextFormField(controller: governmentIdType, decoration: const InputDecoration(labelText: 'Government ID type (optional)')),
              if (_admin) TextFormField(controller: governmentIdNumber, decoration: const InputDecoration(labelText: 'Government ID number (stored as a protected hash)')),
              if (_admin || _teacher || _parent) TextFormField(controller: studentName, decoration: const InputDecoration(labelText: 'Student name (optional)')),
              if (_admin || _teacher || _parent) TextFormField(controller: admission, decoration: const InputDecoration(labelText: 'Admission number (optional)')),
              if (_admin) TextFormField(controller: className, decoration: const InputDecoration(labelText: 'Class / section (optional)')),
              TextFormField(controller: purpose, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Purpose of visit'), validator: (value) => value == null || value.trim().isEmpty ? 'Enter the purpose' : null),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(onPressed: () async { final picked = await showDatePicker(context: context, initialDate: visitDate, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365))); if (picked != null) update(() => visitDate = picked); }, icon: const Icon(Icons.calendar_month_outlined), label: Text('${visitDate.day}/${visitDate.month}/${visitDate.year}')),
                OutlinedButton.icon(onPressed: () async { final picked = await showTimePicker(context: context, initialTime: arrival); if (picked != null) update(() => arrival = picked); }, icon: const Icon(Icons.login_outlined), label: Text('Arrive ${arrival.format(context)}')),
                OutlinedButton.icon(onPressed: () async { final picked = await showTimePicker(context: context, initialTime: departure); if (picked != null) update(() => departure = picked); }, icon: const Icon(Icons.logout_outlined), label: Text('Leave ${departure.format(context)}')),
              ]),
              if (_admin || _teacher) TextFormField(controller: remarks, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Additional remarks (optional)')),
            ]),
          )),
        ),
        actions: [
          TextButton(onPressed: sending ? null : () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: sending ? null : () async {
            if (!formKey.currentState!.validate()) return;
            if (_parent && childId == null) { _message('Select your child first.'); return; }
            update(() => sending = true);
            try {
              final data = <String, dynamic>{
                'visitorName': name.text.trim(), 'visitorPhone': phone.text.trim(), 'visitorEmail': email.text.trim(),
                'category': category, 'relationship': relationship, 'meetingPersonId': meetingPersonId,
                'linkedStudentId': childId, 'studentName': studentName.text.trim(), 'admissionNo': admission.text.trim(),
                'className': className.text.trim(),
                'organization': organization.text.trim(), 'department': department.text.trim(), 'address': address.text.trim(),
                'governmentIdType': governmentIdType.text.trim(), 'governmentIdNumber': governmentIdNumber.text.trim(), 'purpose': purpose.text.trim(),
                'visitDate': '${visitDate.year}-${visitDate.month.toString().padLeft(2, '0')}-${visitDate.day.toString().padLeft(2, '0')}',
                'arrivalAt': _utcTime(visitDate, arrival),
                'departureAt': _utcTime(visitDate, departure),
                'arrivalTime': '${arrival.hour.toString().padLeft(2, '0')}:${arrival.minute.toString().padLeft(2, '0')}',
                'departureTime': '${departure.hour.toString().padLeft(2, '0')}:${departure.minute.toString().padLeft(2, '0')}', 'remarks': remarks.text.trim(),
              };
              if (visitorPhoto?.bytes != null) data['photo'] = MultipartFile.fromBytes(visitorPhoto!.bytes!, filename: visitorPhoto!.name);
              await _dio.post('/visitor-passes', data: FormData.fromMap(data));
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on DioException catch (error) { _message(DioClient.handleError(error).toString()); update(() => sending = false); }
          }, child: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Submit request')),
        ],
      )),
    );
    name.dispose(); phone.dispose(); email.dispose(); purpose.dispose(); studentName.dispose(); admission.dispose(); className.dispose(); organization.dispose(); remarks.dispose(); address.dispose(); department.dispose(); governmentIdType.dispose(); governmentIdNumber.dispose();
    if (submitted == true) { _message('Visitor request submitted.'); await _load(); }
  }

  Future<void> _review(Map<String, dynamic> pass, String decision) async {
    String reason = '';
    if (decision != 'APPROVE') {
      final controller = TextEditingController();
      final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: Text(decision == 'REJECT' ? 'Reject visitor request' : 'Hold for verification'),
        content: TextField(controller: controller, autofocus: true, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () { reason = controller.text.trim(); Navigator.pop(context, true); }, child: const Text('Continue'))],
      ));
      controller.dispose();
      if (accepted != true || reason.isEmpty) return;
    }
    try {
      await _dio.patch('/visitor-passes/${pass['id']}/review', data: {'decision': decision, 'reason': reason});
      _message(decision == 'APPROVE' ? 'Visitor pass approved.' : 'Request updated.');
      await _load();
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Future<void> _cancel(Map<String, dynamic> pass) async {
    final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Cancel this visitor pass?'), content: const Text('The pass will no longer be valid at the entrance.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep pass')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel pass'))]));
    if (yes != true) return;
    try { await _dio.patch('/visitor-passes/${pass['id']}/cancel', data: {}); await _load(); }
    on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Future<void> _reschedule(Map<String, dynamic> pass) async {
    final initial = _date(pass['visitDate']);
    final pickedDate = await showDatePicker(context: context, initialDate: initial.isBefore(DateTime.now()) ? DateTime.now() : initial, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (pickedDate == null || !mounted) return;
    final start = _date(pass['validFrom']);
    final end = _date(pass['validUntil']);
    final arrival = await showTimePicker(context: context, initialTime: TimeOfDay(hour: start.hour, minute: start.minute));
    if (arrival == null || !mounted) return;
    final departure = await showTimePicker(context: context, initialTime: TimeOfDay(hour: end.hour, minute: end.minute));
    if (departure == null) return;
    try {
      await _dio.patch('/visitor-passes/${pass['id']}/reschedule', data: {
        'visitDate': '${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}',
        'arrivalAt': _utcTime(pickedDate, arrival),
        'departureAt': _utcTime(pickedDate, departure),
        'arrivalTime': '${arrival.hour.toString().padLeft(2, '0')}:${arrival.minute.toString().padLeft(2, '0')}',
        'departureTime': '${departure.hour.toString().padLeft(2, '0')}:${departure.minute.toString().padLeft(2, '0')}',
      });
      _message('New time sent for approval.');
      await _load();
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Future<void> _gateAction(String action) async {
    final code = _gateCode.text.trim();
    if (code.isEmpty) { _message('Scan or enter the visitor pass code first.'); return; }
    try {
      final result = await _dio.post('/visitor-passes/gate/$action', data: {'verificationCode': code});
      final pass = Map<String, dynamic>.from(_data(result.data) as Map);
      _message(action == 'entry' ? '${pass['visitorName']} checked in.' : '${pass['visitorName']} checked out.');
      _gateCode.clear();
      await _load();
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Future<void> _verifyAtGate() async {
    final code = _gateCode.text.trim();
    if (code.isEmpty) { _message('Enter a pass verification code.'); return; }
    try {
      final result = await _dio.post('/visitor-passes/gate/verify', data: {'verificationCode': code});
      final pass = Map<String, dynamic>.from(_data(result.data) as Map);
      if (!mounted) return;
      showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: Text(_text(pass['visitorName'])),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pass ${_text(pass['passNumber'])}'), Text('Status: ${_text(pass['status'])}'),
          Text('Purpose: ${_text(pass['purpose'])}'), Text('Meeting: ${_text((pass['meetingPerson'] as Map?)?['name'], 'School office')}'),
          Text('Valid ${_dateLabel(pass['validFrom'])}, ${_timeLabel(pass['validFrom'])}–${_timeLabel(pass['validUntil'])}'),
          if (_text(pass['actualEntryAt']).isNotEmpty) Text('Entry: ${_dateLabel(pass['actualEntryAt'])} ${_timeLabel(pass['actualEntryAt'])}'),
        ]),
        actions: [
          OutlinedButton.icon(onPressed: () { Navigator.pop(context); _printPass(pass); }, icon: const Icon(Icons.print_outlined), label: const Text('Print badge')),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ));
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Future<void> _scanPass() async {
    bool handled = false;
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 520,
          height: MediaQuery.sizeOf(context).height * .72,
          child: Stack(children: [
            MobileScanner(
              controller: _scannerController,
              onDetect: (capture) {
                if (handled) return;
                final value = capture.barcodes.map((barcode) => barcode.rawValue).whereType<String>().firstOrNull;
                if (value == null || value.trim().isEmpty) return;
                handled = true;
                Navigator.of(dialogContext).pop(value.trim());
              },
              errorBuilder: (context, error) => Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Camera scanner unavailable: ${error.errorCode.name}', textAlign: TextAlign.center))),
            ),
            Positioned(left: 12, top: 12, child: DecoratedBox(decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)), child: const Padding(padding: EdgeInsets.all(10), child: Text('Point the camera at the visitor QR pass', style: TextStyle(color: Colors.white))))),
            Positioned(right: 6, top: 6, child: IconButton.filled(onPressed: () => Navigator.of(dialogContext).pop(), icon: const Icon(Icons.close))),
          ]),
        ),
      ),
    );
    if (code == null || !mounted) return;
    _gateCode.text = code;
    await _verifyAtGate();
  }

  Future<void> _reportIncident([Map<String, dynamic>? pass]) async {
    final visitorName = TextEditingController(text: _text(pass?['visitorName']));
    final visitorPhone = TextEditingController(text: _text(pass?['visitorPhone']));
    final description = TextEditingController();
    String type = 'SUSPICIOUS_VISITOR';
    final submit = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
      title: const Text('Report a security incident'),
      content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'Incident type'), items: const [DropdownMenuItem(value: 'SUSPICIOUS_VISITOR', child: Text('Suspicious visitor')), DropdownMenuItem(value: 'UNAUTHORIZED_ATTEMPT', child: Text('Unauthorized entry attempt')), DropdownMenuItem(value: 'SAFETY_CONCERN', child: Text('Safety concern'))], onChanged: (value) => update(() => type = value ?? type)),
        TextField(controller: visitorName, decoration: const InputDecoration(labelText: 'Visitor name (if known)')),
        TextField(controller: visitorPhone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number (if known)')),
        TextField(controller: description, autofocus: true, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'What happened?')),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit report'))],
    )));
    if (submit != true) { visitorName.dispose(); visitorPhone.dispose(); description.dispose(); return; }
    try {
      await _dio.post('/visitor-passes/gate/report', data: {
        'passId': pass?['id'], 'visitorName': visitorName.text.trim(), 'visitorPhone': visitorPhone.text.trim(),
        'incidentType': type, 'description': description.text.trim(),
      });
      _message('Security incident sent to administrators.');
      await _load();
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
    visitorName.dispose(); visitorPhone.dispose(); description.dispose();
  }

  Future<void> _resolveIncident(Map<String, dynamic> incident) async {
    final resolution = TextEditingController();
    final submit = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Resolve security incident'),
      content: TextField(controller: resolution, autofocus: true, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Resolution')),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Mark resolved'))],
    ));
    if (submit != true) { resolution.dispose(); return; }
    try {
      await _dio.patch('/visitor-passes/incidents/${incident['id']}/resolve', data: {'resolution': resolution.text.trim()});
      _message('Incident marked resolved.');
      await _load();
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
    resolution.dispose();
  }

  Widget _incidentCard(Map<String, dynamic> incident) {
    final pass = incident['pass'] as Map?;
    return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFFECACA))), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(_text(incident['incidentType']).replaceAll('_', ' '), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF991B1B)))), Text(_text(incident['status']))]),
      Text('${_text(incident['visitorName'], 'Unidentified visitor')} · ${_text((incident['reporter'] as Map?)?['name'])}', style: const TextStyle(color: muted, fontSize: 12)),
      const SizedBox(height: 4), Text(_text(incident['description'])),
      if (_text(pass?['passNumber']).isNotEmpty) Text('Related pass: ${pass?['passNumber']} · ${pass?['status']}', style: const TextStyle(color: muted, fontSize: 11)),
      if (_text(incident['resolution']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text('Resolution: ${incident['resolution']}', style: const TextStyle(color: Color(0xFF166534)))),
      if (_admin && incident['status'] == 'OPEN') Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _resolveIncident(incident), icon: const Icon(Icons.task_alt, size: 16), label: const Text('Resolve'))),
    ])));
  }

  Future<void> _printPass(Map<String, dynamic> pass) async {
    final code = _text(pass['verificationCode']);
    Future<pw.MemoryImage?> image(String url) async {
      if (url.isEmpty) return null;
      try {
        final response = await _dio.get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
        final bytes = response.data;
        return bytes == null || bytes.isEmpty ? null : pw.MemoryImage(Uint8List.fromList(bytes));
      } catch (_) { return null; }
    }
    final school = _options['school'] as Map?;
    final logo = await image(_text(school?['logoUrl']));
    final visitorPhoto = await image(_text(pass['visitorPhotoUrl']));
    final doc = pw.Document();
    doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Container(
      width: 380,
      padding: const pw.EdgeInsets.all(24),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: pdf.PdfColor.fromHex('#0F172A')), borderRadius: pw.BorderRadius.circular(16)),
      child: pw.Column(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        if (logo != null) pw.Center(child: pw.Image(logo, height: 54, fit: pw.BoxFit.contain)),
        pw.Center(child: pw.Text(_text(school?['name'], 'CONECT SCHOOL'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: pdf.PdfColor.fromHex('#64748B')))),
        pw.SizedBox(height: 8), pw.Text('VISITOR PASS', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.Divider(), pw.Text(_text(pass['visitorName']), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        if (visitorPhoto != null) pw.Center(child: pw.Image(visitorPhoto, height: 90, width: 90, fit: pw.BoxFit.cover)),
        pw.Text('Pass: ${_text(pass['passNumber'])}'), pw.Text('Category: ${_text(pass['category'])}'),
        pw.Text('Purpose: ${_text(pass['purpose'])}'), pw.Text('Meeting: ${_text((pass['meetingPerson'] as Map?)?['name'], 'School office')}'),
        if (_text(pass['className']).isNotEmpty) pw.Text('Class: ${_text(pass['className'])}'),
        pw.Text('Date: ${_dateLabel(pass['visitDate'])}'), pw.Text('Valid: ${_timeLabel(pass['validFrom'])} – ${_timeLabel(pass['validUntil'])}'),
        pw.SizedBox(height: 12), if (code.isNotEmpty) pw.Center(child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: code, width: 120, height: 120)),
        pw.SizedBox(height: 5), pw.Text('Show this QR pass at the school entrance.', style: const pw.TextStyle(fontSize: 9)),
      ]),
    ))));
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  Widget _qrCode(String value, {double size = 112}) {
    final code = QrCode(5, QrErrorCorrectLevel.M)..addData(value);
    return CustomPaint(
      size: Size.square(size),
      painter: _VisitorQrPainter(QrImage(code)),
    );
  }

  Future<void> _export() async {
    try {
      final result = await _dio.get('/visitor-passes/reports/export', queryParameters: {
        'status': _status,
        'category': _category,
        if (_dateRange != null) 'from': _dateRange!.start.toIso8601String(),
        if (_dateRange != null) 'to': _dateRange!.end.toIso8601String(),
      });
      final data = Map<String, dynamic>.from(_data(result.data) as Map);
      await FileSaver.instance.saveFile(name: _text(data['fileName'], 'visitor-report.csv').replaceAll('.csv', ''), bytes: Uint8List.fromList(utf8.encode(_text(data['csv']))), fileExtension: 'csv');
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Future<void> _exportPdf() async {
    try {
      final result = await _dio.get('/visitor-passes/reports/export', queryParameters: {
        'status': _status, 'category': _category,
        if (_dateRange != null) 'from': _dateRange!.start.toIso8601String(),
        if (_dateRange != null) 'to': _dateRange!.end.toIso8601String(),
      });
      final data = Map<String, dynamic>.from(_data(result.data) as Map);
      final rows = data['rows'] as List? ?? [];
      final document = pw.Document();
      document.addPage(pw.MultiPage(
        pageFormat: pdf.PdfPageFormat.a4.landscape,
        build: (_) => [
          pw.Header(level: 0, child: pw.Text('${_text((_options['school'] as Map?)?['name'], 'CONECT School')} · Visitor report')),
          pw.TableHelper.fromTextArray(
            headers: const ['Pass', 'Visitor', 'Mobile', 'Category', 'Purpose', 'Meeting', 'Class', 'Visit date', 'Status', 'Entry', 'Exit'],
            data: rows.map((item) {
              final row = item as Map;
              return [row['passNumber'], row['visitorName'], row['visitorPhone'], row['category'], row['purpose'], row['meetingPerson'], row['className'], _dateLabel(row['visitDate']), row['status'], row['actualEntryAt'], row['actualExitAt']].map((value) => _text(value)).toList();
            }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: pdf.PdfColors.white),
            headerDecoration: pw.BoxDecoration(color: pdf.PdfColor.fromHex('#0F172A')),
            cellStyle: const pw.TextStyle(fontSize: 7),
            cellAlignment: pw.Alignment.centerLeft,
            cellPadding: const pw.EdgeInsets.all(4),
          ),
        ],
      ));
      await Printing.layoutPdf(onLayout: (_) => document.save());
    } on DioException catch (error) { _message(DioClient.handleError(error).toString()); }
  }

  Color _statusColor(String status) => switch (status) {
    'APPROVED' || 'SCHEDULED' => const Color(0xFF15803D),
    'CHECKED_IN' => const Color(0xFF2563EB),
    'CHECKED_OUT' => const Color(0xFF64748B),
    'REJECTED' || 'CANCELLED' || 'EXPIRED' => const Color(0xFFB91C1C),
    'ON_HOLD' => const Color(0xFFB45309),
    _ => const Color(0xFF7C3AED),
  };

  Widget _stat(String label, dynamic value, IconData icon, Color color) => Container(
    constraints: const BoxConstraints(minWidth: 144),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 20)), const SizedBox(width: 10), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_text(value, '0'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy)), Text(label, style: const TextStyle(fontSize: 11, color: muted))])]),
  );

  Widget _passCard(Map<String, dynamic> pass) {
    final status = _text(pass['status'], 'PENDING');
    final color = _statusColor(status);
    final requesterId = _text((pass['requester'] as Map?)?['id']);
    final isMine = requesterId == _text(_options['currentUserId']);
    final addressedToMe = _text((pass['meetingPerson'] as Map?)?['id']) == _text(_options['currentUserId']);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(backgroundColor: const Color(0xFFEFF6FF), backgroundImage: _text(pass['visitorPhotoUrl']).isEmpty ? null : NetworkImage(_text(pass['visitorPhotoUrl'])), child: _text(pass['visitorPhotoUrl']).isEmpty ? const Icon(Icons.badge_outlined, color: blue) : null),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_text(pass['visitorName']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: navy)),
            Text('${_text(pass['category'])} · ${_text(pass['visitorPhone'])}', style: const TextStyle(color: muted, fontSize: 12)),
            if (_admin || _teacher || _gate) Text('Requested by ${_text((pass['requester'] as Map?)?['name'])}', style: const TextStyle(color: muted, fontSize: 11)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(20)), child: Text(status.replaceAll('_', ' '), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 10))),
        ]),
        const SizedBox(height: 10),
        Text(_text(pass['purpose']), style: const TextStyle(color: Color(0xFF334155))),
        const SizedBox(height: 7),
        Wrap(spacing: 12, runSpacing: 5, children: [
          _meta(Icons.calendar_month_outlined, _dateLabel(pass['visitDate'])),
          _meta(Icons.schedule, '${_timeLabel(pass['validFrom'])} – ${_timeLabel(pass['validUntil'])}'),
          _meta(Icons.person_outline, _text((pass['meetingPerson'] as Map?)?['name'], 'School office')),
          if (_text(pass['className']).isNotEmpty) _meta(Icons.school_outlined, _text(pass['className'])),
          if (_text(pass['passNumber']).isNotEmpty) _meta(Icons.confirmation_number_outlined, _text(pass['passNumber'])),
          if (_text(pass['actualEntryAt']).isNotEmpty) _meta(Icons.login_outlined, 'Entry ${_dateLabel(pass['actualEntryAt'])} ${_timeLabel(pass['actualEntryAt'])}'),
          if (_text(pass['actualExitAt']).isNotEmpty) _meta(Icons.logout_outlined, 'Exit ${_dateLabel(pass['actualExitAt'])} ${_timeLabel(pass['actualExitAt'])}'),
          if (_text(pass['actualEntryAt']).isNotEmpty && _text(pass['actualExitAt']).isNotEmpty) _meta(Icons.timelapse, 'Duration ${_date(pass['actualExitAt']).difference(_date(pass['actualEntryAt'])).inMinutes} min'),
        ]),
        if (_text(pass['verificationCode']).isNotEmpty && status == 'APPROVED' || _text(pass['verificationCode']).isNotEmpty && status == 'SCHEDULED') ...[
          const SizedBox(height: 10),
          Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)), child: Row(children: [
            _qrCode(_text(pass['verificationCode']), size: 96), const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Show this QR pass at reception', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)), const SizedBox(height: 4), SelectableText('Pass code: ${_text(pass['verificationCode'])}', maxLines: 2, style: const TextStyle(fontSize: 10, fontFamily: 'monospace')), IconButton(tooltip: 'Copy verification code', onPressed: () { Clipboard.setData(ClipboardData(text: _text(pass['verificationCode']))); _message('Pass code copied.'); }, icon: const Icon(Icons.copy_outlined, size: 17))])),
          ])),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if ((_admin || (_teacher && addressedToMe)) && ['PENDING', 'ON_HOLD'].contains(status)) ...[
            FilledButton.tonalIcon(onPressed: () => _review(pass, 'APPROVE'), icon: const Icon(Icons.check, size: 16), label: const Text('Approve')),
            OutlinedButton.icon(onPressed: () => _review(pass, 'REJECT'), icon: const Icon(Icons.close, size: 16), label: const Text('Reject')),
            if (_admin) TextButton(onPressed: () => _review(pass, 'HOLD'), child: const Text('Hold')),
          ],
          if ((_admin && !['CHECKED_IN', 'CHECKED_OUT', 'CANCELLED', 'EXPIRED', 'REJECTED'].contains(status)) || (isMine && ['PENDING', 'ON_HOLD'].contains(status))) TextButton.icon(onPressed: () => _cancel(pass), icon: const Icon(Icons.cancel_outlined, size: 16), label: const Text('Cancel')),
          if ((_admin && ['PENDING', 'ON_HOLD', 'APPROVED', 'SCHEDULED'].contains(status)) || (addressedToMe && ['PENDING', 'ON_HOLD', 'APPROVED', 'SCHEDULED'].contains(status)) || (isMine && ['PENDING', 'ON_HOLD'].contains(status))) TextButton.icon(onPressed: () => _reschedule(pass), icon: const Icon(Icons.event_repeat_outlined, size: 16), label: const Text('Reschedule')),
          if ((_admin || isMine || _gate) && ['APPROVED', 'SCHEDULED'].contains(status) && _text(pass['verificationCode']).isNotEmpty) OutlinedButton.icon(onPressed: () => _printPass(pass), icon: const Icon(Icons.print_outlined, size: 16), label: Text(_gate ? 'Print badge' : 'Print pass')),
          if (_gate && ['APPROVED', 'SCHEDULED'].contains(status)) FilledButton.tonalIcon(onPressed: () { _gateCode.text = _text(pass['verificationCode']); _gateAction('entry'); }, icon: const Icon(Icons.login, size: 16), label: const Text('Check in')),
          if (_gate && status == 'CHECKED_IN') TextButton.icon(onPressed: () { _gateCode.text = _text(pass['verificationCode']); _gateAction('exit'); }, icon: const Icon(Icons.logout, size: 16), label: const Text('Check out')),
          if (_gate) TextButton.icon(onPressed: () => _reportIncident(pass), icon: const Icon(Icons.report_outlined, size: 16), label: const Text('Report concern')),
        ]),
      ])),
    );
  }

  Widget _meta(IconData icon, String label) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: muted), const SizedBox(width: 4), Text(label, style: const TextStyle(color: muted, fontSize: 11))]);

  @override
  Widget build(BuildContext context) {
    final children = _options['children'] as List? ?? [];
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        title: const Text('Visitor Pass Management', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        leading: Builder(builder: (context) => IconButton(tooltip: 'Open navigation menu', icon: const Icon(Icons.menu_rounded), onPressed: () => Scaffold.of(context).openDrawer())),
        actions: [const NotificationBell(iconColor: Colors.white, buttonColor: Colors.transparent), IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: _canRequest ? FloatingActionButton.extended(onPressed: _requestVisit, backgroundColor: navy, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('Request visit')) : null,
      body: SafeArea(child: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB91C1C))), const SizedBox(height: 12), FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again'))]))) : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
        if (_parent && children.length > 1) Padding(padding: const EdgeInsets.only(bottom: 12), child: DropdownButtonFormField<String>(value: _selectedChildId, decoration: const InputDecoration(labelText: 'Child', filled: true, fillColor: Colors.white), items: children.map((child) => DropdownMenuItem<String>(value: child['id'].toString(), child: Text('${child['name']}'))).toList(), onChanged: (value) { setState(() => _selectedChildId = value); _load(); })),
        Text(_gate ? 'Reception and campus entry' : _teacher ? 'Appointments addressed to you' : _parent ? 'Your visitor appointments' : _role == 'STUDENT' ? 'My visitor requests' : 'Visitor records and approvals', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy)),
        const SizedBox(height: 10),
        Wrap(spacing: 9, runSpacing: 9, children: [
          _stat(_role == 'STAFF' ? 'Expected today' : _admin ? 'Visitors today' : 'Today', _dashboard['totalVisitorsToday'], Icons.groups_2_outlined, blue),
          _stat(_admin ? 'Pending approval' : 'Pending', _dashboard['pendingApproval'], Icons.hourglass_top_rounded, const Color(0xFFB45309)),
          _stat(_admin ? 'Approved visitors' : 'Approved', _dashboard['approvedVisitors'], Icons.verified_outlined, const Color(0xFF15803D)),
          if (_admin || _parent) _stat(_admin ? 'Scheduled visits' : 'Upcoming visits', _dashboard['scheduledVisits'], Icons.event_available_outlined, const Color(0xFF0F766E)),
          if (_teacher || _role == 'STUDENT' || _parent) _stat('Completed', _dashboard['checkedOut'], Icons.task_alt_outlined, muted),
          if (_teacher) _stat('Cancelled', _dashboard['cancelledRequests'], Icons.event_busy_outlined, const Color(0xFFB91C1C)),
          if (_admin || _gate) _stat('Inside campus', _dashboard['visitorsInside'], Icons.login_outlined, const Color(0xFF7C3AED)),
          if (_admin) _stat('Checked out', _dashboard['checkedOut'], Icons.logout_outlined, muted),
          if (_admin) _stat('Rejected', _dashboard['rejectedRequests'], Icons.block_outlined, const Color(0xFFB91C1C)),
          if (_admin) _stat('Emergency', _dashboard['emergencyVisitors'], Icons.emergency_outlined, const Color(0xFFDC2626)),
          if (_gate) _stat('Pending verification', _dashboard['pendingVerification'], Icons.report_gmailerrorred_outlined, const Color(0xFFB45309)),
          if (_gate) _stat('Invalid attempts today', _dashboard['invalidPasses'], Icons.gpp_bad_outlined, const Color(0xFFB91C1C)),
        ]),
        if (_admin) ...[
          const SizedBox(height: 8),
          Card(elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))), child: SwitchListTile(
            title: const Text('Allow teachers to approve appointments', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            subtitle: const Text('Teachers can review only visitors assigned to meet them.', style: TextStyle(fontSize: 12)),
            value: _options['teacherVisitorApprovalEnabled'] == true,
            onChanged: _savingSettings ? null : _setTeacherApproval,
          )),
        ],
        if (_gate) ...[
          const SizedBox(height: 16),
          Card(elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE2E8F0))), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Verify visitor pass', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(height: 4), const Text('Scan with a connected scanner or enter the QR pass code.', style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 10), TextField(controller: _gateCode, decoration: const InputDecoration(labelText: 'QR verification code', prefixIcon: Icon(Icons.qr_code_scanner), border: OutlineInputBorder())),
            const SizedBox(height: 8), Wrap(spacing: 8, runSpacing: 6, children: [FilledButton.icon(onPressed: _scanPass, icon: const Icon(Icons.qr_code_scanner, size: 18), label: const Text('Scan QR')), OutlinedButton.icon(onPressed: _verifyAtGate, icon: const Icon(Icons.verified_outlined, size: 18), label: const Text('Verify code')), FilledButton.icon(onPressed: () => _gateAction('entry'), icon: const Icon(Icons.login, size: 16), label: const Text('Record entry')), OutlinedButton.icon(onPressed: () => _gateAction('exit'), icon: const Icon(Icons.logout, size: 16), label: const Text('Record exit')), TextButton.icon(onPressed: () => _reportIncident(), icon: const Icon(Icons.report_outlined, size: 18), label: const Text('Report incident'))]),
          ]))),
        ],
        if (_gate && (_dashboard['today'] as List? ?? []).isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text("Today's expected visitors", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 8),
          ...(_dashboard['today'] as List).map((row) => _passCard(Map<String, dynamic>.from(row as Map))),
        ],
        if (_gate && _incidents.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_admin ? 'Security incident reports' : 'My incident reports', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 8),
          ..._incidents.map(_incidentCard),
        ],
        const SizedBox(height: 16),
        Row(children: [Expanded(child: TextField(controller: _search, onSubmitted: (_) => _load(), decoration: InputDecoration(hintText: 'Search visitor, mobile or pass number', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none)))), const SizedBox(width: 8), if (_admin) IconButton.filledTonal(tooltip: 'Export CSV for Excel', onPressed: _export, icon: const Icon(Icons.download_outlined)), if (_admin) IconButton.filledTonal(tooltip: 'Print or save PDF report', onPressed: _exportPdf, icon: const Icon(Icons.picture_as_pdf_outlined))]),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DropdownButton<String>(value: _category, underline: const SizedBox.shrink(), items: ['ALL', ...(_options['categories'] as List? ?? []).map((value) => value.toString())].map((value) => DropdownMenuItem(value: value, child: Text(value == 'ALL' ? 'All categories' : value))).toList(), onChanged: (value) { setState(() => _category = value ?? 'ALL'); _load(); }),
          if (_admin) OutlinedButton.icon(onPressed: () async {
            final now = DateTime.now();
            final picked = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: now.add(const Duration(days: 365)), initialDateRange: _dateRange ?? DateTimeRange(start: now.subtract(const Duration(days: 30)), end: now));
            if (picked != null) { setState(() => _dateRange = picked); _load(); }
          }, icon: const Icon(Icons.date_range_outlined), label: Text(_dateRange == null ? 'All dates' : '${_dateLabel(_dateRange!.start)} – ${_dateLabel(_dateRange!.end)}')),
          if (_dateRange != null) TextButton(onPressed: () { setState(() => _dateRange = null); _load(); }, child: const Text('Clear dates')),
        ]),
        const SizedBox(height: 6),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: ['ALL', 'PENDING', 'ON_HOLD', 'APPROVED', 'SCHEDULED', 'CHECKED_IN', 'CHECKED_OUT', 'REJECTED', 'CANCELLED', 'EXPIRED'].map((value) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(label: Text(value == 'ALL' ? 'All' : value.replaceAll('_', ' ')), selected: _status == value, onSelected: (_) { setState(() => _status = value); _load(); }))).toList())),
        const SizedBox(height: 12),
        if (_passes.isEmpty) Container(padding: const EdgeInsets.all(28), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: const Column(children: [Icon(Icons.badge_outlined, size: 42, color: Color(0xFF94A3B8)), SizedBox(height: 8), Text('No visitor passes found', style: TextStyle(fontWeight: FontWeight.w700)), Text('Requests and approved visits will appear here.', style: TextStyle(color: muted, fontSize: 12))])) else ..._passes.map(_passCard),
      ]))),
    );
  }
}

class _VisitorQrPainter extends CustomPainter {
  const _VisitorQrPainter(this.image);
  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final module = size.width / (image.moduleCount + 8);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final ink = Paint()..color = Colors.black;
    for (var row = 0; row < image.moduleCount; row++) {
      for (var column = 0; column < image.moduleCount; column++) {
        if (image.isDark(row, column)) {
          canvas.drawRect(
            Rect.fromLTWH((column + 4) * module, (row + 4) * module, module, module),
            ink,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VisitorQrPainter oldDelegate) => image != oldDelegate.image;
}
