import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/services/discipline_image_upload_service.dart';
import '../../../shell/presentation/shell_page.dart';
import '../providers/discipline_providers.dart';

class TeacherDisciplineReportPage extends ConsumerStatefulWidget {
  const TeacherDisciplineReportPage({super.key});

  @override
  ConsumerState<TeacherDisciplineReportPage> createState() =>
      _TeacherDisciplineReportPageState();
}

class _TeacherDisciplineReportPageState
    extends ConsumerState<TeacherDisciplineReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();

  String? _selectedStudentId;
  String? _selectedReason;

  XFile? _selectedImage;
  Uint8List? _imageBytes;

  bool _isSubmitting = false;
  double _uploadProgress = 0;

  Color get maroon => Theme.of(context).colorScheme.primary;

  final List<String> _reasons = [
    'Misbehavior',
    'Disobedience',
    'Bullying',
    'Physical altercation',
    'Damage to school property',
    'Classroom disturbance',
    'Uniform violation',
    'Other',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  // ==========================================
  // STUDENT DATA HELPERS
  // ==========================================

  String _studentId(Map<String, dynamic> student) {
    final user = student['user'] is Map
        ? Map<String, dynamic>.from(student['user'])
        : <String, dynamic>{};

    return (student['userId'] ??
            user['id'] ??
            student['studentId'] ??
            student['id'] ??
            '')
        .toString();
  }

  String _studentName(Map<String, dynamic> student) {
    final user = student['user'] is Map
        ? Map<String, dynamic>.from(student['user'])
        : <String, dynamic>{};

    final name = user['name'] ??
        student['name'] ??
        student['fullName'] ??
        student['studentName'];

    if (name != null && name.toString().trim().isNotEmpty) {
      return name.toString().trim();
    }

    final first =
        user['firstName']?.toString() ?? student['firstName']?.toString() ?? '';

    final last =
        user['lastName']?.toString() ?? student['lastName']?.toString() ?? '';

    final combined = '$first $last'.trim();

    return combined.isEmpty ? 'Unnamed student' : combined;
  }

  String _studentSubtitle(Map<String, dynamic> student) {
    final classroom = student['classRoom'] is Map
        ? Map<String, dynamic>.from(student['classRoom'])
        : <String, dynamic>{};

    final admissionNo = (student['admissionNo'] ?? '').toString();

    final rollNo = (student['rollNo'] ?? '').toString();

    final className = (classroom['name'] ?? '').toString();

    final section = (classroom['section'] ?? '').toString();

    final details = <String>[];

    if (admissionNo.isNotEmpty) {
      details.add('Admission: $admissionNo');
    }

    if (rollNo.isNotEmpty) {
      details.add('Roll: $rollNo');
    }

    if (className.isNotEmpty) {
      details.add(
        'Class: $className${section.isNotEmpty ? ' - $section' : ''}',
      );
    }

    return details.isEmpty
        ? 'Student details unavailable'
        : details.join(' • ');
  }

  // ==========================================
  // SEARCHABLE STUDENT SELECTOR
  // ==========================================

  Future<Map<String, dynamic>?> _showStudentSearchDialog(
    List<Map<String, dynamic>> students,
  ) async {
    final searchController = TextEditingController();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final query = searchController.text.trim().toLowerCase();

            final filteredStudents = students.where((student) {
              final name = _studentName(student).toLowerCase();

              final admissionNo =
                  (student['admissionNo'] ?? '').toString().toLowerCase();

              final rollNo = (student['rollNo'] ?? '').toString().toLowerCase();

              final classroom = student['classRoom'] is Map
                  ? Map<String, dynamic>.from(student['classRoom'])
                  : <String, dynamic>{};

              final className =
                  (classroom['name'] ?? '').toString().toLowerCase();

              final section =
                  (classroom['section'] ?? '').toString().toLowerCase();

              return name.contains(query) ||
                  admissionNo.contains(query) ||
                  rollNo.contains(query) ||
                  className.contains(query) ||
                  section.contains(query);
            }).toList();

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.72,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: maroon,
                        borderRadius: const BorderRadius.vertical(
                          top: const Radius.circular(18),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person_search_rounded,
                            color: Colors.white,
                            size: 25,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: const Text(
                              'Select Student',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        10,
                      ),
                      child: TextField(
                        controller: searchController,
                        autofocus: true,
                        onChanged: (_) {
                          setDialogState(() {});
                        },
                        decoration: InputDecoration(
                          hintText: 'Search name, admission or roll number',
                          prefixIcon: Icon(
                            Icons.search,
                            color: maroon,
                          ),
                          suffixIcon: searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    searchController.clear();
                                    setDialogState(() {});
                                  },
                                  icon: const Icon(Icons.clear),
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF7F7F8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Available students',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${filteredStudents.length} found',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: filteredStudents.isEmpty
                          ? const Center(
                              child: const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.search_off_rounded,
                                    size: 48,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No matching students found',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  const Text(
                                    'Try another name or number',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                              itemCount: filteredStudents.length,
                              separatorBuilder: (_, __) => const Divider(
                                height: 1,
                                indent: 70,
                              ),
                              itemBuilder: (context, index) {
                                final student = filteredStudents[index];

                                final isSelected =
                                    _studentId(student) == _selectedStudentId;

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 5,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        maroon.withValues(alpha: 0.1),
                                    child: Icon(
                                      Icons.person_outline,
                                      color: maroon,
                                    ),
                                  ),
                                  title: Text(
                                    _studentName(student),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(
                                      top: 4,
                                    ),
                                    child: Text(
                                      _studentSubtitle(student),
                                      style: const TextStyle(
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? Icon(
                                          Icons.check_circle,
                                          color: maroon,
                                        )
                                      : const Icon(
                                          Icons.chevron_right,
                                          color: Colors.grey,
                                        ),
                                  selected: isSelected,
                                  onTap: () {
                                    Navigator.pop(
                                      dialogContext,
                                      student,
                                    );
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    searchController.dispose();

    return result;
  }

  // ==========================================
  // IMAGE PICKER
  // ==========================================

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        _selectedImage = image;
        _imageBytes = bytes;
      });
    } catch (e) {
      _showMessage(
        'Unable to select image: $e',
        isError: true,
      );
    }
  }

  Future<void> _showImageOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined),
                  title: const Text('Take a photo'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // SUBMIT DISCIPLINE REPORT
  // ==========================================

  Future<void> _submitReport() async {
    if (_isSubmitting) return;

    if (!_formKey.currentState!.validate()) return;

    if (_selectedImage == null) {
      _showMessage(
        'Please attach an incident photo',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _uploadProgress = 0;
    });

    var isUploadingImage = true;
    try {
      final uploadedImage = await DisciplineImageUploadService.uploadImage(
        image: _selectedImage!,
        onProgress: (progress) {
          if (mounted) {
            setState(() {
              _uploadProgress = progress;
            });
          }
        },
      );
      isUploadingImage = false;

      final repository = ref.read(disciplineRepositoryProvider);

      await repository.submitReport(
        studentId: _selectedStudentId!,
        photoUrl: uploadedImage['publicUrl'].toString(),
        photoPublicId: uploadedImage['publicId']?.toString(),
        reason: _selectedReason!,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
      );

      ref.invalidate(teacherDisciplineReportsProvider);

      if (!mounted) return;

      setState(() {
        _selectedStudentId = null;
        _selectedReason = null;
        _selectedImage = null;
        _imageBytes = null;
        _uploadProgress = 0;
        _descriptionController.clear();
      });

      _formKey.currentState?.reset();

      _showMessage(
        'Report sent to the student and linked parent(s)',
      );
    } catch (e) {
      if (mounted) {
        final failure = isUploadingImage
            ? 'Image upload failed'
            : 'Report could not be saved';
        _showMessage(
          '$failure: ${_submitErrorMessage(e)}',
          isError: true,
        );
      }

      debugPrint('Discipline submission error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _submitErrorMessage(Object error) {
    if (error is DioException) {
      final responseData = error.response?.data;
      if (responseData is Map) {
        final message = responseData['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
        if (message is List && message.isNotEmpty) {
          return message.join(', ');
        }
      }

      if (error.message?.isNotEmpty == true) return error.message!;
      return 'Check your connection and try again.';
    }

    return error.toString();
  }

  // ==========================================
  // MESSAGE
  // ==========================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : maroon,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================
  // MAIN BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final studentsAsync = ref.watch(disciplineStudentsProvider);
    final reportsAsync = ref.watch(teacherDisciplineReportsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: maroon,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 20,
        ),
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded),
          color: Colors.white,
          onPressed: () {
            ShellPage.shellScaffoldKey.currentState?.openDrawer();
          },
        ),
        title: const Text(
          'Discipline Report',
        ),
      ),
      body: studentsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(
            color: maroon,
          ),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                const Text('Unable to load students'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    ref.invalidate(disciplineStudentsProvider);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (students) {
          final validStudents = students
              .where(
                (student) => _studentId(student).isNotEmpty,
              )
              .toList();

          final selectedStudent = validStudents
              .where(
                (student) => _studentId(student) == _selectedStudentId,
              )
              .firstOrNull;

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _buildHeader(),

                const SizedBox(height: 20),

                _sectionTitle('Student Information'),

                const SizedBox(height: 10),

                // SEARCHABLE STUDENT SELECTOR
                FormField<String>(
                  initialValue: _selectedStudentId,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please select a student';
                    }
                    return null;
                  },
                  builder: (field) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _isSubmitting || validStudents.isEmpty
                              ? null
                              : () async {
                                  final student =
                                      await _showStudentSearchDialog(
                                    validStudents,
                                  );

                                  if (student == null || !mounted) {
                                    return;
                                  }

                                  final id = _studentId(student);

                                  setState(() {
                                    _selectedStudentId = id;
                                  });

                                  field.didChange(id);
                                },
                          child: InputDecorator(
                            decoration: _inputDecoration(
                              'Select student',
                              Icons.person_search_outlined,
                            ).copyWith(
                              errorText: field.errorText,
                              suffixIcon: Icon(
                                Icons.keyboard_arrow_down,
                                color: maroon,
                              ),
                            ),
                            child: selectedStudent == null
                                ? const Text(
                                    'Search and select a student',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 14,
                                    ),
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _studentName(
                                          selectedStudent,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _studentSubtitle(
                                          selectedStudent,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                if (validStudents.isEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'No students are currently available.',
                    style: const TextStyle(
                      color: Colors.red,
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                _sectionTitle('Incident Details'),

                const SizedBox(height: 10),

                DropdownButtonFormField<String>(
                  value: _selectedReason,
                  isExpanded: true,
                  decoration: _inputDecoration(
                    'Select incident reason',
                    Icons.report_problem_outlined,
                  ),
                  items: _reasons.map((reason) {
                    return DropdownMenuItem<String>(
                      value: reason,
                      child: Text(reason),
                    );
                  }).toList(),
                  onChanged: _isSubmitting
                      ? null
                      : (value) {
                          setState(() {
                            _selectedReason = value;
                          });
                        },
                  validator: (value) =>
                      value == null ? 'Please select a reason' : null,
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _descriptionController,
                  enabled: !_isSubmitting,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: _inputDecoration(
                    'Additional description (optional)',
                    Icons.description_outlined,
                  ).copyWith(
                    alignLabelWithHint: true,
                  ),
                ),

                const SizedBox(height: 12),

                _sectionTitle('Incident Photograph'),

                const SizedBox(height: 10),

                GestureDetector(
                  onTap: _isSubmitting ? null : _showImageOptions,
                  child: Container(
                    width: double.infinity,
                    height: 210,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.grey.shade300,
                      ),
                    ),
                    child: _imageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  _imageBytes!,
                                  fit: BoxFit.cover,
                                ),
                                Positioned(
                                  right: 10,
                                  top: 10,
                                  child: IconButton.filled(
                                    onPressed: _isSubmitting
                                        ? null
                                        : () {
                                            setState(() {
                                              _selectedImage = null;
                                              _imageBytes = null;
                                            });
                                          },
                                    icon: const Icon(
                                      Icons.close,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                size: 42,
                                color: maroon.withValues(
                                  alpha: 0.8,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Add incident photograph',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Camera or Gallery • JPG, PNG, WEBP',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                if (_isSubmitting) ...[
                  const SizedBox(height: 18),
                  LinearProgressIndicator(
                    value: _uploadProgress > 0 ? _uploadProgress : null,
                    color: maroon,
                    backgroundColor: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Uploading: ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                    textAlign: TextAlign.center,
                  ),
                ],

                const SizedBox(height: 24),

                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting || validStudents.isEmpty
                        ? null
                        : _submitReport,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: maroon,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade400,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isSubmitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_outlined),
                    label: Text(
                      _isSubmitting
                          ? 'Submitting...'
                          : 'Submit Discipline Report',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  'Submitted reports will be sent for administrator review.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 28),
                _buildParentResponseHistory(reportsAsync),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildParentResponseHistory(
    AsyncValue<List<Map<String, dynamic>>> reportsAsync,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Parent responses',
                style: TextStyle(
                  color: maroon,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Refresh parent responses',
              onPressed: () => ref.invalidate(teacherDisciplineReportsProvider),
              icon: Icon(Icons.refresh_rounded, color: maroon),
            ),
          ],
        ),
        const SizedBox(height: 10),
        reportsAsync.when(
          loading: () => Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: CircularProgressIndicator(color: maroon),
            ),
          ),
          error: (_, __) => const Text(
            'Parent replies could not be loaded. Please refresh the page.',
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
          data: (reports) {
            final responses = reports.where((report) {
              final status = report['parentResponseStatus']?.toString();
              final message = report['parentResponseMessage']?.toString();
              return (status?.isNotEmpty ?? false) ||
                  (message?.trim().isNotEmpty ?? false);
            }).toList();

            if (responses.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Text(
                  'Parent replies to your reports will appear here.',
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              );
            }

            return Column(
              children: responses.map((report) {
                final student = report['student'] is Map
                    ? Map<String, dynamic>.from(report['student'])
                    : <String, dynamic>{};
                final parent = report['parentRespondedBy'] is Map
                    ? Map<String, dynamic>.from(report['parentRespondedBy'])
                    : <String, dynamic>{};
                final status =
                    report['parentResponseStatus']?.toString() ?? 'RESPONSE';
                final isSolved = status == 'SOLVED';
                final message =
                    report['parentResponseMessage']?.toString() ?? '';

                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person_outline, color: maroon),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              student['name']?.toString() ?? 'Student',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(isSolved ? 'Solved' : 'Not solved'),
                            avatar: Icon(
                              isSolved
                                  ? Icons.check_circle_outline
                                  : Icons.info_outline,
                              size: 16,
                              color: Colors.white,
                            ),
                            backgroundColor: maroon,
                            labelStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                            side: BorderSide.none,
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      Text(
                        'Parent: ${parent['name']?.toString() ?? 'Parent'}',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                      if (message.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(message),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        'Incident: ${report['reason']?.toString() ?? 'Discipline report'}',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: maroon,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        children: [
          const Icon(
            Icons.shield_outlined,
            color: Colors.white,
            size: 34,
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Student Discipline',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Record and submit student incidents for review.',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION TITLE
  // ==========================================

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF252525),
      ),
    );
  }

  // ==========================================
  // INPUT DECORATION
  // ==========================================

  InputDecoration _inputDecoration(
    String label,
    IconData icon,
  ) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(
        icon,
        color: maroon,
      ),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Colors.grey.shade300,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: maroon,
          width: 1.5,
        ),
      ),
    );
  }
}
