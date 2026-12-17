import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../data/college_api.dart';

// ─────────────────────────────────────────────────────────────
// Small shared helpers (UI only)
// ─────────────────────────────────────────────────────────────
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _two(int n) => n.toString().padLeft(2, '0');

String _prettyDate(dynamic value) {
  final t = value?.toString() ?? '';
  if (t.isEmpty) return '—';
  if (t.length < 10) return t;
  final d = DateTime.tryParse(t.substring(0, 10));
  if (d == null) return t.substring(0, 10);
  return '${_two(d.day)} ${_months[d.month - 1]} ${d.year}';
}

Color _statusColor(String status) {
  switch (status.toUpperCase()) {
    case 'ACTIVE':
      return const Color(0xFF16A34A);
    case 'UPCOMING':
      return const Color(0xFFF59E0B);
    case 'ENDED':
      return const Color(0xFF64748B);
    case 'PENDING':
      return const Color(0xFFF59E0B);
    case 'SUSPENDED':
      return const Color(0xFFDC2626);
    default:
      return const Color(0xFF64748B);
  }
}

class CollegeProfilePage extends ConsumerStatefulWidget {
  final String collegeId;
  const CollegeProfilePage({super.key, required this.collegeId});

  @override
  ConsumerState<CollegeProfilePage> createState() => _CollegeProfilePageState();
}

class _CollegeProfilePageState extends ConsumerState<CollegeProfilePage> {
  final _formKey = GlobalKey<FormState>();
  bool _loading = true;
  bool _isSaving = false;

  // Controllers
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _affUnivCtrl = TextEditingController();
  final _estYearCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _altPhoneCtrl = TextEditingController();
  final _address1Ctrl = TextEditingController();
  final _address2Ctrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _chairmanNameCtrl = TextEditingController();
  final _principalNameCtrl = TextEditingController();
  final _academicYearCtrl = TextEditingController(text: '2026-2027');

  // Image URLs (from API)
  String? _logoUrl;
  String? _bannerUrl;
  String? _chairmanPhotoUrl;
  String? _principalPhotoUrl;

  // Selected image bytes for upload (works on both mobile and web)
  Uint8List? _logoBytes;
  Uint8List? _bannerBytes;
  Uint8List? _chairmanPhotoBytes;
  Uint8List? _principalPhotoBytes;

  // Dropdown values
  String _status = 'ACTIVE';
  String _collegeType = 'Engineering';
  String _accreditation = 'NAAC A++';

  final _statuses = ['PENDING', 'ACTIVE', 'SUSPENDED'];
  final _collegeTypes = ['Engineering', 'Arts & Science', 'Medical', 'Polytechnic', 'University'];
  final _accreditations = ['NAAC A++', 'NAAC A+', 'NAAC A', 'NAAC B++', 'NBA', 'NIRF Top 50', 'AICTE Approved', 'Others'];

  List<Map<String, String>> _boardMembers = [];
  List<Map<String, String>> _hods = [];

  // Academic Year & Term Management
  List<Map<String, dynamic>> _academicYears = [];
  List<Map<String, dynamic>> _terms = [];
  Map<String, dynamic>? _selectedYear;
  bool _ayLoading = false;
  bool _termLoading = false;
  String? _ayError;
  String? _termError;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadAcademicYears();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _descriptionCtrl.dispose();
    _affUnivCtrl.dispose();
    _estYearCtrl.dispose();
    _websiteCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _altPhoneCtrl.dispose();
    _address1Ctrl.dispose();
    _address2Ctrl.dispose();
    _cityCtrl.dispose();
    _districtCtrl.dispose();
    _stateCtrl.dispose();
    _pincodeCtrl.dispose();
    _chairmanNameCtrl.dispose();
    _principalNameCtrl.dispose();
    _academicYearCtrl.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════
  // DATA / BACKEND LOGIC (unchanged)
  // ══════════════════════════════════════════════════════

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    try {
      final data = await CollegeApi.instance.detail(widget.collegeId);
      if (!mounted) return;

      _nameCtrl.text = data['name']?.toString() ?? '';
      _codeCtrl.text = data['code']?.toString() ?? '';
      _descriptionCtrl.text = data['description']?.toString() ?? '';
      _affUnivCtrl.text = data['affiliatedUniversity']?.toString() ?? '';
      _estYearCtrl.text = data['establishedYear']?.toString() ?? '';
      _websiteCtrl.text = data['website']?.toString() ?? '';
      _emailCtrl.text = data['email']?.toString() ?? '';
      _phoneCtrl.text = data['phone']?.toString() ?? '';
      _altPhoneCtrl.text = data['altPhone']?.toString() ?? '';
      _address1Ctrl.text = data['addressLine1']?.toString() ?? '';
      _address2Ctrl.text = data['addressLine2']?.toString() ?? '';
      _cityCtrl.text = data['city']?.toString() ?? '';
      _districtCtrl.text = data['district']?.toString() ?? '';
      _stateCtrl.text = data['state']?.toString() ?? '';
      _pincodeCtrl.text = data['pincode']?.toString() ?? '';
      _chairmanNameCtrl.text = data['chairmanName']?.toString() ?? '';
      _principalNameCtrl.text = data['principalName']?.toString() ?? '';
      _academicYearCtrl.text = data['academicYear']?.toString() ?? '2026-2027';
      _status = data['status']?.toString() ?? 'ACTIVE';
      _collegeType = data['type']?.toString() ?? 'Engineering';
      _accreditation = data['accreditation']?.toString() ?? 'NAAC A++';

      _logoUrl = data['logoUrl']?.toString();
      _bannerUrl = data['bannerUrl']?.toString();
      _chairmanPhotoUrl = data['chairmanPhotoUrl']?.toString();
      _principalPhotoUrl = data['principalPhotoUrl']?.toString();

      final bm = data['boardMembers'];
      if (bm is List) {
        _boardMembers = bm.map((e) => {
          'name': e['name']?.toString() ?? '',
          'photoUrl': e['photoUrl']?.toString() ?? '',
        }).toList();
      }

      final hd = data['hods'];
      if (hd is List) {
        _hods = hd.map((e) => {
          'name': e['name']?.toString() ?? '',
          'department': e['department']?.toString() ?? '',
          'photoUrl': e['photoUrl']?.toString() ?? '',
        }).toList();
      }

      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load profile: $e'), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickImage(String type) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      switch (type) {
        case 'logo': _logoBytes = bytes; break;
        case 'banner': _bannerBytes = bytes; break;
        case 'chairman': _chairmanPhotoBytes = bytes; break;
        case 'principal': _principalPhotoBytes = bytes; break;
      }
    });
  }

  String _imageToBase64(Uint8List? bytes) {
    if (bytes == null) return '';
    return base64Encode(bytes);
  }

  // Cache decoded base64 image bytes so re-building the page (dropdown
  // changes, academic-year reloads, etc.) never re-decodes large data URLs
  // on the UI thread. Keyed by the source string.
  final Map<String, Uint8List?> _decodedImageCache = {};

  Uint8List? _decodeBase64Image(String dataUrl) {
    if (_decodedImageCache.containsKey(dataUrl)) {
      return _decodedImageCache[dataUrl];
    }
    Uint8List? decoded;
    try {
      final parts = dataUrl.split(',');
      if (parts.length >= 2) decoded = base64Decode(parts[1]);
    } catch (_) {
      decoded = null;
    }
    _decodedImageCache[dataUrl] = decoded;
    return decoded;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final body = <String, dynamic>{
        'name': _nameCtrl.text.trim(),
        'type': _collegeType,
        'description': _descriptionCtrl.text.trim().isEmpty ? null : _descriptionCtrl.text.trim(),
        'affiliatedUniversity': _affUnivCtrl.text.trim().isEmpty ? null : _affUnivCtrl.text.trim(),
        'accreditation': _accreditation,
        'establishedYear': _estYearCtrl.text.trim().isEmpty ? null : int.tryParse(_estYearCtrl.text),
        'website': _websiteCtrl.text.trim().isEmpty ? null : _websiteCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'altPhone': _altPhoneCtrl.text.trim().isEmpty ? null : _altPhoneCtrl.text.trim(),
        'addressLine1': _address1Ctrl.text.trim().isEmpty ? null : _address1Ctrl.text.trim(),
        'addressLine2': _address2Ctrl.text.trim().isEmpty ? null : _address2Ctrl.text.trim(),
        'city': _cityCtrl.text.trim().isEmpty ? null : _cityCtrl.text.trim(),
        'district': _districtCtrl.text.trim().isEmpty ? null : _districtCtrl.text.trim(),
        'state': _stateCtrl.text.trim().isEmpty ? null : _stateCtrl.text.trim(),
        'pincode': _pincodeCtrl.text.trim().isEmpty ? null : _pincodeCtrl.text.trim(),
        'chairmanName': _chairmanNameCtrl.text.trim().isEmpty ? null : _chairmanNameCtrl.text.trim(),
        'principalName': _principalNameCtrl.text.trim().isEmpty ? null : _principalNameCtrl.text.trim(),
        'academicYear': _academicYearCtrl.text.trim().isEmpty ? '2026-2027' : _academicYearCtrl.text.trim(),
        'status': _status,
        'boardMembers': _boardMembers,
        'hods': _hods,
      };

      // Include base64 image data for new uploads (works on both mobile and web)
      if (_logoBytes != null) body['logoUrl'] = 'data:image/jpeg;base64,${_imageToBase64(_logoBytes)}';
      if (_bannerBytes != null) body['bannerUrl'] = 'data:image/jpeg;base64,${_imageToBase64(_bannerBytes)}';
      if (_chairmanPhotoBytes != null) body['chairmanPhotoUrl'] = 'data:image/jpeg;base64,${_imageToBase64(_chairmanPhotoBytes)}';
      if (_principalPhotoBytes != null) body['principalPhotoUrl'] = 'data:image/jpeg;base64,${_imageToBase64(_principalPhotoBytes)}';

      await CollegeApi.instance.updateProfile(widget.collegeId, body);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully'), backgroundColor: AppColors.success),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e'), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ══════════════════════════════════════════════════════
  // ACADEMIC YEAR & TERM — data logic (unchanged)
  // ══════════════════════════════════════════════════════

  Future<void> _loadAcademicYears() async {
    final collegeId = widget.collegeId;
    if (collegeId.isEmpty) {
      setState(() {
        _ayLoading = false;
        _ayError = 'No college ID available';
      });
      return;
    }
    setState(() {
      _ayLoading = true;
      _ayError = null;
    });
    try {
      final years = await CollegeApi.instance.academicYears(collegeId);
      if (!mounted) return;
      setState(() {
        _academicYears = years.cast<Map<String, dynamic>>();
        _ayLoading = false;
        _selectedYear = _academicYears.isNotEmpty
            ? (_academicYears.firstWhere(
                (y) => y['isCurrent'] == true,
                orElse: () => _academicYears.first,
              ))
            : null;
        if (_selectedYear != null && _selectedYear!.isNotEmpty) {
          _loadTerms(_selectedYear!['id']?.toString() ?? '');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ayLoading = false;
        _ayError = e.toString();
      });
    }
  }

  Future<void> _loadTerms(String yearId) async {
    final collegeId = widget.collegeId;
    if (collegeId.isEmpty || yearId.isEmpty) {
      setState(() => _termLoading = false);
      return;
    }
    setState(() => _termLoading = true);
    try {
      final terms = await CollegeApi.instance.terms(collegeId, yearId);
      if (!mounted) return;
      setState(() {
        _terms = terms.cast<Map<String, dynamic>>();
        _termLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _termLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load terms: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _deleteYear(String yearId) async {
    final confirm = await _confirmDelete(
      'Delete Academic Year',
      'Are you sure you want to delete this academic year? All terms under this year will also be removed.',
    );
    if (confirm != true) return;
    setState(() => _ayLoading = true);
    try {
      await CollegeApi.instance.deleteAcademicYear(widget.collegeId, yearId);
      _loadAcademicYears();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
    } finally {
      if (mounted) setState(() => _ayLoading = false);
    }
  }

  Future<void> _setCurrentYear(String yearId) async {
    setState(() => _ayLoading = true);
    try {
      await CollegeApi.instance.updateAcademicYear(widget.collegeId, yearId, isCurrent: true);
      _loadAcademicYears();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
    } finally {
      if (mounted) setState(() => _ayLoading = false);
    }
  }

  Future<void> _deleteTerm(String termId) async {
    final confirm = await _confirmDelete('Delete Term', 'Are you sure you want to delete this term?');
    if (confirm != true) return;
    setState(() => _termLoading = true);
    try {
      await CollegeApi.instance.deleteTerm(widget.collegeId, _selectedYear!['id']?.toString() ?? '', termId);
      _loadTerms(_selectedYear!['id']?.toString() ?? '');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
    } finally {
      if (mounted) setState(() => _termLoading = false);
    }
  }

  Future<void> _setCurrentTerm(String termId) async {
    setState(() => _termLoading = true);
    try {
      await CollegeApi.instance.updateTerm(
        widget.collegeId,
        _selectedYear!['id']?.toString() ?? '',
        termId,
        isCurrent: true,
      );
      _loadTerms(_selectedYear!['id']?.toString() ?? '');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
    } finally {
      if (mounted) setState(() => _termLoading = false);
    }
  }

  // ══════════════════════════════════════════════════════
  // DATE PICKER  (Day · Month · Year wheels)
  // ══════════════════════════════════════════════════════

  Future<void> _pickDate(BuildContext context, TextEditingController controller, {String title = 'Select date'}) async {
    final text = controller.text.trim();
    final initial = DateTime.tryParse(text.length >= 10 ? text.substring(0, 10) : '') ?? DateTime.now();
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DateWheelSheet(initial: initial, title: title),
    );
    if (picked != null) {
      controller.text = '${picked.year}-${_two(picked.month)}-${_two(picked.day)}';
    }
  }

  // ══════════════════════════════════════════════════════
  // ADD / EDIT DIALOGS (UI → same backend calls)
  // ══════════════════════════════════════════════════════

  Future<bool?> _confirmDelete(String title, String message) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 60,
                  width: 60,
                  decoration: BoxDecoration(color: AppColors.danger.withOpacity(.10), shape: BoxShape.circle),
                  child: Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 28),
                ),
                const SizedBox(height: 16),
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF172033))),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.45, color: Colors.grey.shade600)),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: Colors.grey.shade300),
                        foregroundColor: const Color(0xFF344054),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: const Text('Delete'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateField(BuildContext ctx, TextEditingController c, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        readOnly: true,
        onTap: () => _pickDate(ctx, c, title: label),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF202A3B)),
        decoration: _dec(
          label,
          icon: Icons.calendar_month_outlined,
          hint: 'Tap to select day, month & year',
          suffix: Icon(Icons.unfold_more_rounded, size: 20, color: AppColors.primary),
        ),
      ),
    );
  }

  Widget _statusChoice(String value, String label, String current, VoidCallback onTap) {
    final selected = value == current;
    final color = _statusColor(value);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: selected ? color.withOpacity(.12) : const Color(0xFFF8F9FC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color : Colors.grey.shade200, width: selected ? 1.5 : 1),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(height: 8, width: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: selected ? color : Colors.grey.shade700)),
          ]),
        ),
      ),
    );
  }

  /// One premium dialog used for Add/Edit of Academic Year and Term.
  /// [onSubmit] contains the original backend call + loading/snackbar logic.
  Future<void> _showPeriodDialog({
    required String title,
    required String subtitle,
    required IconData icon,
    required String nameLabel,
    required String currentLabel,
    required String submitLabel,
    String name = '',
    String start = '',
    String end = '',
    String status = 'ACTIVE',
    bool isCurrent = false,
    required Future<void> Function(String name, String start, String end, bool isCurrent, String status) onSubmit,
  }) async {
    final nameCtrl = TextEditingController(text: name);
    final startCtrl = TextEditingController(text: start.length >= 10 ? start.substring(0, 10) : start);
    final endCtrl = TextEditingController(text: end.length >= 10 ? end.substring(0, 10) : end);
    String st = status;
    bool cur = isCurrent;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    _gradientIcon(icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF172033))),
                        const SizedBox(height: 2),
                        Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                      ]),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close_rounded, color: Colors.grey.shade600),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextField(
                      controller: nameCtrl,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF202A3B)),
                      decoration: _dec(nameLabel, icon: Icons.edit_note_rounded),
                    ),
                  ),
                  _dateField(ctx, startCtrl, 'Start Date'),
                  _dateField(ctx, endCtrl, 'End Date'),
                  const Text('Status', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF344054))),
                  const SizedBox(height: 8),
                  Row(children: [
                    _statusChoice('ACTIVE', 'Active', st, () => setSt(() => st = 'ACTIVE')),
                    _statusChoice('UPCOMING', 'Upcoming', st, () => setSt(() => st = 'UPCOMING')),
                    _statusChoice('ENDED', 'Ended', st, () => setSt(() => st = 'ENDED')),
                  ]),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.primary.withOpacity(.18)),
                    ),
                    child: Row(children: [
                      Icon(Icons.verified_outlined, size: 20, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(currentLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF344054))),
                      ),
                      Switch(
                        value: cur,
                        activeColor: AppColors.primary,
                        onChanged: (v) => setSt(() => cur = v),
                      ),
                    ]),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Row(children: [
                      Icon(Icons.error_outline, size: 16, color: AppColors.danger),
                      const SizedBox(width: 6),
                      Expanded(child: Text(error!, style: TextStyle(fontSize: 12, color: AppColors.danger, fontWeight: FontWeight.w600))),
                    ]),
                  ],
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          side: BorderSide(color: Colors.grey.shade300),
                          foregroundColor: const Color(0xFF344054),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: () {
                          if (nameCtrl.text.trim().isEmpty || startCtrl.text.trim().isEmpty || endCtrl.text.trim().isEmpty) {
                            setSt(() => error = 'Please fill the name, start date and end date.');
                            return;
                          }
                          final s = DateTime.tryParse(startCtrl.text.trim());
                          final e = DateTime.tryParse(endCtrl.text.trim());
                          if (s != null && e != null && e.isBefore(s)) {
                            setSt(() => error = 'End date must be on or after the start date.');
                            return;
                          }
                          Navigator.pop(ctx);
                          onSubmit(nameCtrl.text.trim(), startCtrl.text.trim(), endCtrl.text.trim(), cur, st);
                        },
                        icon: const Icon(Icons.check_rounded, size: 19),
                        label: Text(submitLabel),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showAddYearDialog() {
    _showPeriodDialog(
      title: 'Add Academic Year',
      subtitle: 'Create a new academic session',
      icon: Icons.calendar_month_outlined,
      nameLabel: 'Year Name (e.g. 2027-2028)',
      currentLabel: 'Set as current year',
      submitLabel: 'Add Year',
      onSubmit: (name, start, end, isCurrent, status) async {
        setState(() => _ayLoading = true);
        try {
          await CollegeApi.instance.createAcademicYear(
            widget.collegeId,
            name: name,
            startDate: start,
            endDate: end,
            isCurrent: isCurrent,
            status: status,
          );
          _loadAcademicYears();
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger),
          );
        } finally {
          if (mounted) setState(() => _ayLoading = false);
        }
      },
    );
  }

  void _showEditYearDialog(Map<String, dynamic> y) {
    _showPeriodDialog(
      title: 'Edit Academic Year',
      subtitle: 'Update dates and status',
      icon: Icons.edit_calendar_outlined,
      nameLabel: 'Year Name',
      currentLabel: 'Set as current year',
      submitLabel: 'Save',
      name: y['name']?.toString() ?? '',
      start: y['startDate']?.toString() ?? '',
      end: y['endDate']?.toString() ?? '',
      status: y['status']?.toString() ?? 'ACTIVE',
      isCurrent: y['isCurrent'] == true,
      onSubmit: (name, start, end, isCurrent, status) async {
        setState(() => _ayLoading = true);
        try {
          await CollegeApi.instance.updateAcademicYear(
            widget.collegeId,
            y['id']?.toString() ?? '',
            name: name,
            startDate: start,
            endDate: end,
            isCurrent: isCurrent,
            status: status,
          );
          _loadAcademicYears();
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger),
          );
        } finally {
          if (mounted) setState(() => _ayLoading = false);
        }
      },
    );
  }

  void _showAddTermDialog(Map<String, dynamic> year) {
    _showPeriodDialog(
      title: 'Add Term',
      subtitle: 'For ${year['name'] ?? 'selected year'}',
      icon: Icons.event_note_outlined,
      nameLabel: 'Term Name (e.g. Semester 1)',
      currentLabel: 'Set as current term',
      submitLabel: 'Add Term',
      onSubmit: (name, start, end, isCurrent, status) async {
        setState(() => _termLoading = true);
        try {
          await CollegeApi.instance.createTerm(
            widget.collegeId,
            year['id']?.toString() ?? '',
            name: name,
            startDate: start,
            endDate: end,
            isCurrent: isCurrent,
            status: status,
          );
          _loadTerms(year['id']?.toString() ?? '');
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
        } finally {
          if (mounted) setState(() => _termLoading = false);
        }
      },
    );
  }

  void _showEditTermDialog(Map<String, dynamic> t) {
    _showPeriodDialog(
      title: 'Edit Term',
      subtitle: 'Update dates and status',
      icon: Icons.edit_calendar_outlined,
      nameLabel: 'Term Name',
      currentLabel: 'Set as current term',
      submitLabel: 'Save',
      name: t['name']?.toString() ?? '',
      start: t['startDate']?.toString() ?? '',
      end: t['endDate']?.toString() ?? '',
      status: t['status']?.toString() ?? 'ACTIVE',
      isCurrent: t['isCurrent'] == true,
      onSubmit: (name, start, end, isCurrent, status) async {
        setState(() => _termLoading = true);
        try {
          await CollegeApi.instance.updateTerm(
            widget.collegeId,
            _selectedYear!['id']?.toString() ?? '',
            t['id']?.toString() ?? '',
            name: name,
            startDate: start,
            endDate: end,
            isCurrent: isCurrent,
            status: status,
          );
          _loadTerms(_selectedYear!['id']?.toString() ?? '');
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
        } finally {
          if (mounted) setState(() => _termLoading = false);
        }
      },
    );
  }

  // ══════════════════════════════════════════════════════
  // REUSABLE UI PIECES
  // ══════════════════════════════════════════════════════

  Color get _primaryDark => Color.lerp(AppColors.primary, Colors.black, .35)!;

  Widget _gradientIcon(IconData icon, {double size = 44}) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, _primaryDark],
        ),
        boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(.28), blurRadius: 12, offset: const Offset(0, 5))],
      ),
      child: Icon(icon, color: Colors.white, size: size * .5),
    );
  }

  InputDecoration _dec(String label, {IconData? icon, String? hint, Widget? suffix, bool dense = false}) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
      prefixIcon: icon == null ? null : Icon(icon, size: 20, color: Colors.grey.shade600),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF8F9FC),
      isDense: dense,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 13 : 17),
      border: b(Colors.grey.shade200),
      enabledBorder: b(Colors.grey.shade200),
      focusedBorder: b(AppColors.primary, 1.6),
      floatingLabelStyle: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
      labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13.5),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEDEFF5)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF1B2437).withOpacity(.045), blurRadius: 24, offset: const Offset(0, 10)),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(IconData icon, String title, String subtitle, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(children: [
        Row(children: [
          _gradientIcon(icon),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF172033), letterSpacing: -.2)),
              const SizedBox(height: 3),
              Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ]),
          ),
          if (trailing != null) trailing,
        ]),
        const SizedBox(height: 16),
        Container(
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppColors.primary.withOpacity(.35), Colors.grey.shade200, Colors.grey.shade100]),
          ),
        ),
      ]),
    );
  }

  Widget _twoCol(Widget a, Widget b) {
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 560) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: 14),
          Expanded(child: b),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [a, b]);
    });
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    int maxLines = 1,
    bool numeric = false,
    bool readOnly = false,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        keyboardType: numeric ? TextInputType.number : (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
        maxLines: maxLines,
        style: TextStyle(fontSize: 14, color: readOnly ? Colors.grey.shade600 : const Color(0xFF202A3B), fontWeight: FontWeight.w600),
        decoration: _dec(label, icon: icon),
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    IconData? icon,
  }) {
    final safeValue = items.contains(value) ? value : items.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        value: safeValue,
        isExpanded: true,
        borderRadius: BorderRadius.circular(14),
        icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF202A3B)),
        items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: onChanged,
        decoration: _dec(label, icon: icon, dense: true),
      ),
    );
  }

  Widget _imagePreview(String? currentUrl, Uint8List? bytes, String placeholder) {
    Widget child;
    if (bytes != null) {
      child = Image.memory(bytes, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    } else if (currentUrl != null && currentUrl.startsWith('data:')) {
      final decoded = _decodeBase64Image(currentUrl);
      child = decoded == null
          ? _placeholder(placeholder)
          : Image.memory(decoded, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    } else if (currentUrl != null && currentUrl.startsWith('http')) {
      child = CachedImage(currentUrl, fit: BoxFit.cover, width: double.infinity, height: double.infinity,
          errorBuilder: (_, __, ___) => _placeholder(placeholder));
    } else {
      child = _placeholder(placeholder);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(16), child: child);
  }

  Widget _buildImageTile({
    required String label,
    required String? currentUrl,
    required Uint8List? bytes,
    required VoidCallback onPick,
    required String placeholder,
    bool wide = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF344054))),
        const SizedBox(height: 9),
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: wide ? 150 : 124,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F5F9),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.primary.withOpacity(.18)),
            ),
            child: Stack(fit: StackFit.expand, children: [
              _imagePreview(currentUrl, bytes, placeholder),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.96),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(.10), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.photo_camera_outlined, size: 14, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('Change', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primary)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _placeholder(String text) => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add_photo_alternate_outlined, size: 30, color: Colors.grey.shade500),
          const SizedBox(height: 6),
          Text(text, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        ]),
      );

  Widget _pill(String text, Color color, {bool filled = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? color : color.withOpacity(.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: .4, color: filled ? Colors.white : color),
      ),
    );
  }

  Widget _iconBtn(IconData icon, Color color, VoidCallback onTap, String tooltip) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════
  // HERO HEADER
  // ══════════════════════════════════════════════════════

  Widget _heroChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: Colors.white),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
      ]),
    );
  }

  Widget _heroHeader() {
    final name = _nameCtrl.text.trim().isEmpty ? 'Your College' : _nameCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    final hasBanner = _bannerBytes != null || (_bannerUrl != null && _bannerUrl!.isNotEmpty);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, _primaryDark],
        ),
        boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(.30), blurRadius: 28, offset: const Offset(0, 14))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(children: [
          if (hasBanner)
            Positioned.fill(child: Opacity(opacity: .22, child: _imagePreview(_bannerUrl, _bannerBytes, ''))),
          Positioned(
            right: -50,
            top: -50,
            child: Container(height: 170, width: 170, decoration: BoxDecoration(color: Colors.white.withOpacity(.07), shape: BoxShape.circle)),
          ),
          Positioned(
            right: 40,
            bottom: -60,
            child: Container(height: 120, width: 120, decoration: BoxDecoration(color: Colors.white.withOpacity(.05), shape: BoxShape.circle)),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              Container(
                height: 76,
                width: 76,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(.18), blurRadius: 14, offset: const Offset(0, 6))],
                ),
                child: _imagePreview(_logoUrl, _logoBytes, 'Logo'),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2, letterSpacing: -.3),
                  ),
                  if (code.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Code · $code', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(.80), fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    _heroChip(Icons.school_outlined, _collegeType),
                    _heroChip(Icons.workspace_premium_outlined, _accreditation),
                    _heroChip(Icons.calendar_month_outlined, _academicYearCtrl.text.trim().isEmpty ? '2026-2027' : _academicYearCtrl.text.trim()),
                  ]),
                ]),
              ),
            ]),
          ),
          Positioned(
            right: 14,
            top: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(height: 7, width: 7, decoration: BoxDecoration(color: _statusColor(_status), shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text(_status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _statusColor(_status))),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  // ══════════════════════════════════════════════════════
  // ACADEMIC YEAR & TERMS UI
  // ══════════════════════════════════════════════════════

  Widget _emptyState(IconData icon, String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: [
        Icon(icon, size: 30, color: Colors.grey.shade400),
        const SizedBox(height: 8),
        Text(text, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _panel({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback? onAdd,
    required String addLabel,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDEFF5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.primary.withOpacity(.10), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF172033))),
              Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ]),
          ),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 17),
            label: Text(addLabel),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }

  Widget _periodCard({
    required String name,
    required String start,
    required String end,
    required String status,
    required bool isCurrent,
    required bool selected,
    required IconData icon,
    VoidCallback? onTap,
    required VoidCallback onEdit,
    required VoidCallback onSetCurrent,
    required VoidCallback onDelete,
  }) {
    final highlight = selected || isCurrent;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: highlight ? Colors.white : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? AppColors.primary : Colors.grey.shade200, width: selected ? 1.6 : 1),
        boxShadow: selected
            ? [BoxShadow(color: AppColors.primary.withOpacity(.12), blurRadius: 16, offset: const Offset(0, 6))]
            : [BoxShadow(color: Colors.black.withOpacity(.025), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: highlight ? AppColors.primary.withOpacity(.10) : const Color(0xFFF1F3F8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: highlight ? AppColors.primary : Colors.grey.shade600),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF172033))),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (isCurrent) _pill('Current', AppColors.primary, filled: true),
                      _pill(status, _statusColor(status)),
                    ]),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xFFF8F9FC), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.date_range_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$start   →   $end',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF475467)),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                if (selected)
                  Row(children: [
                    Icon(Icons.visibility_outlined, size: 14, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text('Selected', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primary)),
                  ])
                else if (onTap != null)
                  Text('Tap to view terms', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                const Spacer(),
                _iconBtn(Icons.edit_outlined, AppColors.primary, onEdit, 'Edit'),
                const SizedBox(width: 7),
                _iconBtn(
                  isCurrent ? Icons.check_circle : Icons.radio_button_unchecked,
                  isCurrent ? AppColors.primary : Colors.grey.shade500,
                  isCurrent ? () {} : onSetCurrent,
                  isCurrent ? 'Current' : 'Set as current',
                ),
                const SizedBox(width: 7),
                _iconBtn(Icons.delete_outline, AppColors.danger, onDelete, 'Delete'),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _yearCard(Map<String, dynamic> year) {
    final yearId = year['id']?.toString() ?? '';
    final selected = _selectedYear != null && _selectedYear!['id']?.toString() == yearId;
    return _periodCard(
      name: year['name']?.toString() ?? '-',
      start: _prettyDate(year['startDate']),
      end: _prettyDate(year['endDate']),
      status: year['status']?.toString() ?? 'ACTIVE',
      isCurrent: year['isCurrent'] == true,
      selected: selected,
      icon: Icons.calendar_today_outlined,
      onTap: () {
        if (!selected) {
          setState(() => _selectedYear = year);
          _loadTerms(yearId);
        }
      },
      onEdit: () => _showEditYearDialog(year),
      onSetCurrent: () => _setCurrentYear(yearId),
      onDelete: () => _deleteYear(yearId),
    );
  }

  Widget _termCard(Map<String, dynamic> term) {
    final termId = term['id']?.toString() ?? '';
    return _periodCard(
      name: term['name']?.toString() ?? '-',
      start: _prettyDate(term['startDate']),
      end: _prettyDate(term['endDate']),
      status: term['status']?.toString() ?? 'ACTIVE',
      isCurrent: term['isCurrent'] == true,
      selected: false,
      icon: Icons.event_note_outlined,
      onEdit: () => _showEditTermDialog(term),
      onSetCurrent: () => _setCurrentTerm(termId),
      onDelete: () => _deleteTerm(termId),
    );
  }

  Widget _errorWidget({
    required String title,
    required String message,
    required VoidCallback onRetry,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withOpacity(0.25)),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.danger)),
            const SizedBox(height: 4),
            Text(message, style: TextStyle(fontSize: 12, color: AppColors.textMuted), maxLines: 3, overflow: TextOverflow.ellipsis),
          ]),
        ),
        IconButton(icon: const Icon(Icons.refresh, color: AppColors.primary), onPressed: onRetry),
      ]),
    );
  }

  Widget _yearsPanel() {
    return _panel(
      title: 'Academic Years',
      subtitle: '${_academicYears.length} configured',
      icon: Icons.calendar_today_outlined,
      addLabel: 'Add',
      onAdd: _ayLoading ? null : _showAddYearDialog,
      child: _ayLoading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          : _ayError != null
              ? _errorWidget(title: 'Failed to load years', message: _ayError ?? '', onRetry: _loadAcademicYears)
              : Column(children: [
                  if (_academicYears.isEmpty)
                    _emptyState(Icons.event_busy_outlined, 'No academic years configured')
                  else
                    ..._academicYears.map(_yearCard),
                ]),
    );
  }

  Widget _termsPanel() {
    return _panel(
      title: 'Terms · ${_selectedYear?['name'] ?? ''}',
      subtitle: '${_terms.length} configured',
      icon: Icons.event_note_outlined,
      addLabel: 'Add',
      onAdd: _termLoading ? null : () => _showAddTermDialog(_selectedYear!),
      child: _termLoading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          : _termError != null
              ? _errorWidget(
                  title: 'Failed to load terms',
                  message: _termError ?? '',
                  onRetry: () => _loadTerms(_selectedYear!['id']?.toString() ?? ''),
                )
              : Column(children: [
                  if (_terms.isEmpty)
                    _emptyState(Icons.hourglass_empty_rounded, 'No terms configured')
                  else
                    ..._terms.map(_termCard),
                ]),
    );
  }

  Widget _academicSettingsSection() {
    return _sectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionTitle(
          Icons.school_outlined,
          'Academic year & terms',
          'Manage academic sessions, years and terms',
        ),
        LayoutBuilder(builder: (context, box) {
          final hasTerms = _selectedYear != null && _selectedYear!.isNotEmpty;
          if (box.maxWidth >= 760 && hasTerms) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _yearsPanel()),
              const SizedBox(width: 16),
              Expanded(child: _termsPanel()),
            ]);
          }
          return Column(children: [
            _yearsPanel(),
            if (hasTerms) ...[const SizedBox(height: 16), _termsPanel()],
          ]);
        }),
      ]),
    );
  }

  // ══════════════════════════════════════════════════════
  // BOARD MEMBERS / HODs
  // ══════════════════════════════════════════════════════

  Future<void> _showMemberDialog({
    required String title,
    required Map<String, String> current,
    required bool isHod,
    required ValueChanged<Map<String, String>> onSave,
  }) async {
    final nameCtrl = TextEditingController(text: current['name'] ?? '');
    final departmentCtrl = TextEditingController(text: current['department'] ?? '');
    final photoCtrl = TextEditingController(text: current['photoUrl'] ?? '');

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  _gradientIcon(isHod ? Icons.badge_outlined : Icons.groups_2_outlined),
                  const SizedBox(width: 12),
                  Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF172033)))),
                ]),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextField(controller: nameCtrl, decoration: _dec('Name', icon: Icons.person_outline)),
                ),
                if (isHod)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextField(controller: departmentCtrl, decoration: _dec('Department', icon: Icons.apartment_outlined)),
                  ),
                TextField(controller: photoCtrl, decoration: _dec('Photo URL (optional)', icon: Icons.link_rounded)),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        side: BorderSide(color: Colors.grey.shade300),
                        foregroundColor: const Color(0xFF344054),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty) return;
                        onSave({
                          'name': nameCtrl.text.trim(),
                          if (isHod) 'department': departmentCtrl.text.trim(),
                          'photoUrl': photoCtrl.text.trim(),
                        });
                        Navigator.pop(dialogContext);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Save'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );

    nameCtrl.dispose();
    departmentCtrl.dispose();
    photoCtrl.dispose();
  }

  Future<void> _addOrEditMember({
    required bool isHod,
    int? index,
  }) async {
    final list = isHod ? _hods : _boardMembers;
    final current = index == null ? <String, String>{} : Map<String, String>.from(list[index]);

    await _showMemberDialog(
      title: index == null
          ? (isHod ? 'Add HOD' : 'Add Board Member')
          : (isHod ? 'Edit HOD' : 'Edit Board Member'),
      current: current,
      isHod: isHod,
      onSave: (value) {
        setState(() {
          final target = isHod ? _hods : _boardMembers;
          if (index == null) {
            target.add(value);
          } else {
            target[index] = value;
          }
        });
      },
    );
  }

  void _removeMember(bool isHod, int index) {
    setState(() {
      if (isHod) {
        _hods.removeAt(index);
      } else {
        _boardMembers.removeAt(index);
      }
    });
  }

  Widget _peopleSection({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Map<String, String>> people,
    required bool isHod,
  }) {
    return _sectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionTitle(
          icon,
          title,
          subtitle,
          trailing: FilledButton.icon(
            onPressed: () => _addOrEditMember(isHod: isHod),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Add'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary.withOpacity(.10),
              foregroundColor: AppColors.primary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        if (people.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(color: const Color(0xFFF8F9FC), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Icon(Icons.person_add_alt_1_outlined, size: 28, color: Colors.grey.shade400),
              const SizedBox(height: 8),
              Text('No entries added yet', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          )
        else
          ...List.generate(people.length, (index) {
            final person = people[index];
            final name = person['name'] ?? '';
            final photo = person['photoUrl'] ?? '';
            final hasPhoto = photo.startsWith('http');
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEDEFF5)),
              ),
              child: Row(children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary.withOpacity(0.10),
                  backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                  child: hasPhoto
                      ? null
                      : Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'U',
                          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF172033))),
                    const SizedBox(height: 2),
                    Text(
                      isHod ? ((person['department'] ?? '').isEmpty ? 'Department not set' : person['department']!) : 'Board member',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ]),
                ),
                _iconBtn(Icons.edit_outlined, AppColors.primary, () => _addOrEditMember(isHod: isHod, index: index), 'Edit'),
                const SizedBox(width: 7),
                _iconBtn(Icons.delete_outline, AppColors.danger, () => _removeMember(isHod, index), 'Remove'),
              ]),
            );
          }),
      ]),
    );
  }

  // ══════════════════════════════════════════════════════
  // PAGE UI
  // ══════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F9),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        surfaceTintColor: Colors.white,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        titleSpacing: 0,
        title: const Text('College Profile', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.2)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFEDEFF5)),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14, top: 9, bottom: 9),
            child: FilledButton.icon(
              onPressed: _loading || _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_rounded, size: 18),
              label: Text(_isSaving ? 'Saving' : 'Save'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Form(
              key: _formKey,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      _heroHeader(),

                      // ── Basic information
                      _sectionCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _sectionTitle(Icons.account_balance_outlined, 'Basic college information', 'Official identity and academic affiliation'),
                          _twoCol(
                            _buildTextField(controller: _nameCtrl, label: 'College Name', icon: Icons.school_outlined),
                            _buildTextField(controller: _codeCtrl, label: 'College Code', icon: Icons.tag),
                          ),
                          _twoCol(
                            _buildDropdown(
                              label: 'College Type',
                              value: _collegeType,
                              items: _collegeTypes,
                              icon: Icons.category_outlined,
                              onChanged: (value) {
                                if (value != null) setState(() => _collegeType = value);
                              },
                            ),
                            _buildDropdown(
                              label: 'Accreditation',
                              value: _accreditation,
                              items: _accreditations,
                              icon: Icons.workspace_premium_outlined,
                              onChanged: (value) {
                                if (value != null) setState(() => _accreditation = value);
                              },
                            ),
                          ),
                          _buildTextField(controller: _descriptionCtrl, label: 'Description', maxLines: 3, icon: Icons.description_outlined),
                          _twoCol(
                            _buildTextField(controller: _affUnivCtrl, label: 'Affiliated University', icon: Icons.account_balance),
                            _buildTextField(controller: _estYearCtrl, label: 'Established Year', numeric: true, icon: Icons.calendar_today_outlined),
                          ),
                          _buildDropdown(
                            label: 'College Status',
                            value: _status,
                            items: _statuses,
                            icon: Icons.toggle_on_outlined,
                            onChanged: (value) {
                              if (value != null) setState(() => _status = value);
                            },
                          ),
                        ]),
                      ),

                      // ── Images
                      _sectionCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _sectionTitle(Icons.photo_library_outlined, 'College images', 'Upload the college logo and cover banner'),
                          _twoCol(
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _buildImageTile(
                                label: 'College Logo',
                                currentUrl: _logoUrl,
                                bytes: _logoBytes,
                                onPick: () => _pickImage('logo'),
                                placeholder: 'Add college logo',
                                wide: true,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _buildImageTile(
                                label: 'College Banner',
                                currentUrl: _bannerUrl,
                                bytes: _bannerBytes,
                                onPick: () => _pickImage('banner'),
                                placeholder: 'Add college banner',
                                wide: true,
                              ),
                            ),
                          ),
                        ]),
                      ),

                      // ── Contact
                      _sectionCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _sectionTitle(Icons.contact_phone_outlined, 'Contact information', 'Official communication details'),
                          _twoCol(
                            _buildTextField(controller: _websiteCtrl, label: 'Website', icon: Icons.language),
                            _buildTextField(controller: _emailCtrl, label: 'Email', icon: Icons.email_outlined),
                          ),
                          _twoCol(
                            _buildTextField(controller: _phoneCtrl, label: 'Phone', numeric: true, icon: Icons.phone_outlined),
                            _buildTextField(controller: _altPhoneCtrl, label: 'Alternate Phone', numeric: true, icon: Icons.phone_android_outlined),
                          ),
                        ]),
                      ),

                      // ── Address
                      _sectionCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _sectionTitle(Icons.location_on_outlined, 'College address', 'Campus location and postal details'),
                          _twoCol(
                            _buildTextField(controller: _address1Ctrl, label: 'Address Line 1', icon: Icons.home_outlined),
                            _buildTextField(controller: _address2Ctrl, label: 'Address Line 2', icon: Icons.signpost_outlined),
                          ),
                          _twoCol(
                            _buildTextField(controller: _cityCtrl, label: 'City', icon: Icons.location_city_outlined),
                            _buildTextField(controller: _districtCtrl, label: 'District', icon: Icons.map_outlined),
                          ),
                          _twoCol(
                            _buildTextField(controller: _stateCtrl, label: 'State', icon: Icons.flag_outlined),
                            _buildTextField(controller: _pincodeCtrl, label: 'Pincode', numeric: true, icon: Icons.pin_drop_outlined),
                          ),
                        ]),
                      ),

                      // ── Leadership
                      _sectionCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _sectionTitle(Icons.admin_panel_settings_outlined, 'College leadership', 'Chairman and principal details'),
                          _twoCol(
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                _buildTextField(controller: _chairmanNameCtrl, label: 'Chairman Name', icon: Icons.person_outline),
                                _buildImageTile(
                                  label: 'Chairman Photo',
                                  currentUrl: _chairmanPhotoUrl,
                                  bytes: _chairmanPhotoBytes,
                                  onPick: () => _pickImage('chairman'),
                                  placeholder: 'Add chairman photo',
                                ),
                              ]),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                _buildTextField(controller: _principalNameCtrl, label: 'Principal Name', icon: Icons.person_outline),
                                _buildImageTile(
                                  label: 'Principal Photo',
                                  currentUrl: _principalPhotoUrl,
                                  bytes: _principalPhotoBytes,
                                  onPick: () => _pickImage('principal'),
                                  placeholder: 'Add principal photo',
                                ),
                              ]),
                            ),
                          ),
                        ]),
                      ),

                      _peopleSection(
                        title: 'Board Members',
                        subtitle: 'Trustees and governing body',
                        icon: Icons.groups_2_outlined,
                        people: _boardMembers,
                        isHod: false,
                      ),
                      _peopleSection(
                        title: 'Heads of Departments',
                        subtitle: 'Department leaders (HODs)',
                        icon: Icons.badge_outlined,
                        people: _hods,
                        isHod: true,
                      ),

                      // ── Current academic year text
                      _sectionCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _sectionTitle(
                            Icons.calendar_month_outlined,
                            'Current academic year',
                            'Set the academic year displayed on the college profile',
                          ),
                          _buildTextField(controller: _academicYearCtrl, label: 'Academic Year', icon: Icons.event_available_outlined),
                        ]),
                      ),

                      _academicSettingsSection(),
                      const SizedBox(height: 8),

                      SizedBox(
                        height: 56,
                        child: FilledButton.icon(
                          onPressed: _loading || _isSaving ? null : _save,
                          icon: _isSaving
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.save_outlined),
                          label: Text(_isSaving ? 'Saving...' : 'Save College Profile'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 6,
                            shadowColor: AppColors.primary.withOpacity(.4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

// ═════════════════════════════════════════════════════════════
// DATE PICKER SHEET — Day · Month · Year wheels
// ═════════════════════════════════════════════════════════════

class _DateWheelSheet extends StatefulWidget {
  final DateTime initial;
  final String title;
  const _DateWheelSheet({required this.initial, required this.title});

  @override
  State<_DateWheelSheet> createState() => _DateWheelSheetState();
}

class _DateWheelSheetState extends State<_DateWheelSheet> {
  static const int _minYear = 2000;
  static const int _maxYear = 2050;

  late int _day;
  late int _month;
  late int _year;
  late final FixedExtentScrollController _dayCtrl;
  late final FixedExtentScrollController _monthCtrl;
  late final FixedExtentScrollController _yearCtrl;

  int get _daysInMonth => DateTime(_year, _month + 1, 0).day;
  DateTime get _value => DateTime(_year, _month, _day);

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _year = i.year.clamp(_minYear, _maxYear);
    _month = i.month;
    _day = i.day;
    final dim = _daysInMonth;
    if (_day > dim) _day = dim;
    _dayCtrl = FixedExtentScrollController(initialItem: _day - 1);
    _monthCtrl = FixedExtentScrollController(initialItem: _month - 1);
    _yearCtrl = FixedExtentScrollController(initialItem: _year - _minYear);
  }

  @override
  void dispose() {
    _dayCtrl.dispose();
    _monthCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  void _fixDay() {
    final dim = _daysInMonth;
    if (_day > dim) {
      _day = dim;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_dayCtrl.hasClients) _dayCtrl.jumpToItem(_day - 1);
      });
    }
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _year = now.year.clamp(_minYear, _maxYear);
      _month = now.month;
      _day = now.day;
    });
    const d = Duration(milliseconds: 300);
    _dayCtrl.animateToItem(_day - 1, duration: d, curve: Curves.easeOut);
    _monthCtrl.animateToItem(_month - 1, duration: d, curve: Curves.easeOut);
    _yearCtrl.animateToItem(_year - _minYear, duration: d, curve: Curves.easeOut);
  }

  Future<void> _openCalendar() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _value,
      firstDate: DateTime(_minYear),
      lastDate: DateTime(_maxYear, 12, 31),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Colors.black,
          ),
        ),
        child: child!,
      ),
    );
    if (d != null && mounted) Navigator.pop(context, d);
  }

  Widget _wheel({
    required String caption,
    required FixedExtentScrollController controller,
    required int count,
    required int selected,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: Column(children: [
        Text(caption.toUpperCase(),
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: .8, color: Colors.grey.shade500)),
        const SizedBox(height: 6),
        SizedBox(
          height: 190,
          child: ListWheelScrollView.useDelegate(
            controller: controller,
            itemExtent: 46,
            diameterRatio: 1.9,
            perspective: .004,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: onChanged,
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: count,
              builder: (context, i) {
                final sel = i == selected;
                return Center(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 150),
                    style: TextStyle(
                      fontSize: sel ? 20 : 16,
                      fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
                      color: sel ? AppColors.primary : Colors.grey.shade500,
                    ),
                    child: Text(label(i)),
                  ),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = _value;
    final preview = '${_weekdays[v.weekday - 1]}, ${_two(_day)} ${_monthsFull[_month - 1]} $_year';

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.12), blurRadius: 30, offset: const Offset(0, 10))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(height: 4, width: 42, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF172033))),
              ),
              TextButton.icon(
                onPressed: _openCalendar,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: const Text('Calendar'),
                style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
              ),
            ]),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, Color.lerp(AppColors.primary, Colors.black, .35)!],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(children: [
                Text('SELECTED DATE', style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w800, color: Colors.white.withOpacity(.75))),
                const SizedBox(height: 4),
                Text(preview, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
              ]),
            ),
            const SizedBox(height: 14),
            Stack(alignment: Alignment.center, children: [
              Positioned(
                left: 0,
                right: 0,
                top: 25 + (190 - 46) / 2,
                child: IgnorePointer(
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.primary.withOpacity(.20)),
                    ),
                  ),
                ),
              ),
              Row(children: [
                _wheel(
                  caption: 'Day',
                  controller: _dayCtrl,
                  count: _daysInMonth,
                  selected: _day - 1,
                  label: (i) => _two(i + 1),
                  onChanged: (i) => setState(() => _day = i + 1),
                ),
                _wheel(
                  caption: 'Month',
                  controller: _monthCtrl,
                  count: 12,
                  selected: _month - 1,
                  flex: 2,
                  label: (i) => _monthsFull[i],
                  onChanged: (i) => setState(() {
                    _month = i + 1;
                    _fixDay();
                  }),
                ),
                _wheel(
                  caption: 'Year',
                  controller: _yearCtrl,
                  count: _maxYear - _minYear + 1,
                  selected: _year - _minYear,
                  flex: 2,
                  label: (i) => '${_minYear + i}',
                  onChanged: (i) => setState(() {
                    _year = _minYear + i;
                    _fixDay();
                  }),
                ),
              ]),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              OutlinedButton(
                onPressed: _goToday,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                  side: BorderSide(color: AppColors.primary.withOpacity(.4)),
                  foregroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Today', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    side: BorderSide(color: Colors.grey.shade300),
                    foregroundColor: const Color(0xFF344054),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, _value),
                  icon: const Icon(Icons.check_rounded, size: 19),
                  label: const Text('Confirm'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}