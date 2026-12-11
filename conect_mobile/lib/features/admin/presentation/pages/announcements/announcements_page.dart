import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:dio/dio.dart';

import '../../../../../core/network/dio_client.dart';

class AnnouncementsPage extends StatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  State<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends State<AnnouncementsPage> {
  static Color get primary => AppColors.primary;
  static Color get background => AppColors.background;
  static const Color border = Color(0xFFE9E9EE);
  static const Color muted = Color(0xFF777783);

  // Change this only if your existing backend uses another class-list route.
  static const String classesEndpoint = '/admin/classes';

  final Dio _dio = DioClient.instance.client;

  final TextEditingController _titleController =
      TextEditingController();

  final TextEditingController _messageController =
      TextEditingController();

  String _selectedAudience = 'BOTH';

  bool _isLoading = false;
  bool _isPublishing = false;
  bool _isLoadingClasses = false;

  // true = all classes, false = selected classes.
  bool _allClasses = true;

  final Set<String> _selectedClassIds = {};

  List<Map<String, dynamic>> _announcements = [];
  List<Map<String, dynamic>> _classes = [];

  @override
  void initState() {
    super.initState();
    _loadAnnouncements();
    _loadClasses();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // LOAD ANNOUNCEMENTS
  // --------------------------------------------------

  Future<void> _loadAnnouncements() async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final response = await _dio.get('/announcements/admin');

      final items = _extractList(response.data, [
        'data',
        'announcements',
      ]);

      if (!mounted) return;

      setState(() {
        _announcements = items;
      });
    } on DioException catch (e) {
      _showMessage(_getErrorMessage(e));
    } catch (e) {
      _showMessage('Unable to load announcements.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // --------------------------------------------------
  // LOAD CLASSES / SECTIONS
  // --------------------------------------------------

  Future<void> _loadClasses() async {
    if (!mounted) return;

    setState(() => _isLoadingClasses = true);

    try {
      final response = await _dio.get(classesEndpoint);

      final items = _extractList(response.data, [
        'data',
        'classes',
        'classRooms',
        'classrooms',
        'items',
      ]);

      if (!mounted) return;

      setState(() {
        _classes = items.where((item) {
          return item['id'] != null;
        }).toList();
      });
    } on DioException catch (e) {
      if (mounted) {
        _showMessage(
          'Unable to load classes. Check the classes API endpoint.',
        );
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Unable to load classes.');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingClasses = false);
      }
    }
  }

  List<Map<String, dynamic>> _extractList(
    dynamic responseData,
    List<String> possibleKeys,
  ) {
    dynamic data = responseData;

    if (data is Map) {
      for (final key in possibleKeys) {
        if (data[key] is List) {
          data = data[key];
          break;
        }
      }
    }

    if (data is! List) return [];

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _className(Map<String, dynamic> item) {
    final name = item['name']?.toString() ??
        item['className']?.toString() ??
        'Class';

    final section = item['section']?.toString();

    if (section != null &&
        section.isNotEmpty &&
        section.toLowerCase() != 'null') {
      return '$name - $section';
    }

    return name;
  }

  String _classNamesForAnnouncement(dynamic value) {
    if (value is! List || value.isEmpty) {
      return 'All Classes';
    }

    final names = <String>[];

    for (final id in value) {
      final matching = _classes.where(
        (item) => item['id'].toString() == id.toString(),
      );

      if (matching.isNotEmpty) {
        names.add(_className(matching.first));
      }
    }

    if (names.isEmpty) {
      return '${value.length} selected class(es)';
    }

    return names.join(', ');
  }

  // --------------------------------------------------
  // PUBLISH ANNOUNCEMENT
  // --------------------------------------------------

  Future<void> _publishAnnouncement() async {
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();

    if (title.isEmpty) {
      _showMessage('Please enter an announcement title.');
      return;
    }

    if (message.isEmpty) {
      _showMessage('Please enter the announcement message.');
      return;
    }

    if (!_allClasses && _selectedClassIds.isEmpty) {
      _showMessage('Please select at least one class.');
      return;
    }

    setState(() => _isPublishing = true);

    try {
      await _dio.post(
        '/announcements',
        data: {
          'title': title,
          'message': message,
          'audience': _selectedAudience,

          // Empty list means all classes.
          'targetClassIds': _allClasses
              ? <String>[]
              : _selectedClassIds.toList(),
        },
      );

      if (!mounted) return;

      _titleController.clear();
      _messageController.clear();

      setState(() {
        _selectedAudience = 'BOTH';
        _allClasses = true;
        _selectedClassIds.clear();
      });

      Navigator.of(context).pop();

      _showMessage('Announcement published successfully.');

      await _loadAnnouncements();
    } on DioException catch (e) {
      _showMessage(_getErrorMessage(e));
    } catch (e) {
      _showMessage('Unable to publish announcement.');
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  // --------------------------------------------------
  // ERROR HANDLING
  // --------------------------------------------------

  String _getErrorMessage(DioException e) {
    final data = e.response?.data;

    if (data is Map && data['message'] != null) {
      final message = data['message'];

      if (message is List) return message.join('\n');

      return message.toString();
    }

    if (e.response?.statusCode == 401) {
      return 'Session expired. Please log in again.';
    }

    if (e.response?.statusCode == 403) {
      return 'You do not have permission to perform this action.';
    }

    return e.message ?? 'Something went wrong. Please try again.';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // CREATE ANNOUNCEMENT SHEET
  // --------------------------------------------------

  void _showCreateAnnouncementSheet() {
    _titleController.clear();
    _messageController.clear();

    setState(() {
      _selectedAudience = 'BOTH';
      _allClasses = true;
      _selectedClassIds.clear();
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.9,
              ),
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 24,
                bottom:
                    MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Create Announcement',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: primary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'Share an important update with your institution.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 24),

                    _fieldLabel('Announcement Title'),
                    const SizedBox(height: 8),

                    TextField(
                      controller: _titleController,
                      textCapitalization:
                          TextCapitalization.sentences,
                      decoration: _inputDecoration(
                        'Enter announcement title',
                        Icons.title_rounded,
                      ),
                    ),

                    const SizedBox(height: 20),

                    _fieldLabel('Message'),
                    const SizedBox(height: 8),

                    TextField(
                      controller: _messageController,
                      minLines: 4,
                      maxLines: 6,
                      textCapitalization:
                          TextCapitalization.sentences,
                      decoration: _inputDecoration(
                        'Write your announcement here...',
                        Icons.message_outlined,
                      ),
                    ),

                    const SizedBox(height: 22),

                    _fieldLabel('Send Announcement To'),
                    const SizedBox(height: 10),

                    _audienceOption(
                      value: 'STUDENTS',
                      title: 'Students',
                      subtitle:
                          'Students and parents of selected students.',
                      icon: Icons.school_outlined,
                      selected: _selectedAudience,
                      onChanged: (value) {
                        setSheetState(() {
                          _selectedAudience = value;
                        });
                      },
                    ),

                    const SizedBox(height: 10),

                    _audienceOption(
                      value: 'TEACHERS',
                      title: 'Teachers',
                      subtitle: 'Only teachers will receive this.',
                      icon: Icons.person_outline_rounded,
                      selected: _selectedAudience,
                      onChanged: (value) {
                        setSheetState(() {
                          _selectedAudience = value;
                        });
                      },
                    ),

                    const SizedBox(height: 10),

                    _audienceOption(
                      value: 'BOTH',
                      title: 'Everyone',
                      subtitle:
                          'Students, their parents and teachers.',
                      icon: Icons.groups_outlined,
                      selected: _selectedAudience,
                      onChanged: (value) {
                        setSheetState(() {
                          _selectedAudience = value;
                        });
                      },
                    ),

                    const SizedBox(height: 24),

                    _fieldLabel('Select Classes'),
                    const SizedBox(height: 5),

                    Text(
                      'Choose whether this announcement applies to '
                      'all classes or only selected classes.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 12),

                    _classTargetOption(
                      title: 'All Classes',
                      subtitle:
                          'All students in the institution are included.',
                      icon: Icons.groups_rounded,
                      selected: _allClasses,
                      onTap: () {
                        setSheetState(() {
                          _allClasses = true;
                          _selectedClassIds.clear();
                        });
                      },
                    ),

                    const SizedBox(height: 10),

                    _classTargetOption(
                      title: 'Select Specific Classes',
                      subtitle:
                          'Choose one or more classes or sections.',
                      icon: Icons.checklist_rounded,
                      selected: !_allClasses,
                      onTap: () {
                        setSheetState(() {
                          _allClasses = false;
                        });
                      },
                    ),

                    if (!_allClasses) ...[
                      const SizedBox(height: 14),

                      _buildClassSelector(setSheetState),
                    ],

                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _isPublishing
                            ? null
                            : _publishAnnouncement,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                              primary.withValues(alpha: 0.5),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                          ),
                        ),
                        icon: _isPublishing
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                size: 18,
                              ),
                        label: Text(
                          _isPublishing
                              ? 'Publishing...'
                              : 'Publish Announcement',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
  }

  // --------------------------------------------------
  // CLASS TARGET OPTIONS
  // --------------------------------------------------

  Widget _classTargetOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: 0.05)
              : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? primary : border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: selected ? primary : muted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassSelector(
    StateSetter setSheetState,
  ) {
    if (_isLoadingClasses) {
      return Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(color: primary),
        ),
      );
    }

    if (_classes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: muted),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'No classes found. Please check your classes API.',
                style: TextStyle(
                  fontSize: 12,
                  color: muted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Available Classes',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                Text(
                  '${_selectedClassIds.length} selected',
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: border),

          ..._classes.map((item) {
            final id = item['id'].toString();
            final selected = _selectedClassIds.contains(id);

            return CheckboxListTile(
              value: selected,
              onChanged: (checked) {
                setSheetState(() {
                  if (checked == true) {
                    _selectedClassIds.add(id);
                  } else {
                    _selectedClassIds.remove(id);
                  }
                });
              },
              activeColor: primary,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              title: Text(
                _className(item),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
              ),
            );
          }),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // INPUT DECORATION
  // --------------------------------------------------

  InputDecoration _inputDecoration(
    String hint,
    IconData icon,
  ) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: muted,
        fontSize: 13,
      ),
      prefixIcon: Icon(
        icon,
        color: muted,
        size: 19,
      ),
      filled: true,
      fillColor: background,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(
          color: primary,
          width: 1.4,
        ),
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Color(0xFF292932),
      ),
    );
  }

  // --------------------------------------------------
  // AUDIENCE OPTIONS
  // --------------------------------------------------

  Widget _audienceOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
    required String selected,
    required ValueChanged<String> onChanged,
  }) {
    final isSelected = selected == value;

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isSelected
              ? primary.withValues(alpha: 0.05)
              : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: isSelected ? primary : border,
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: isSelected ? primary : muted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ANNOUNCEMENT HELPERS
  // --------------------------------------------------

  String _audienceLabel(String? audience) {
    switch (audience) {
      case 'STUDENTS':
        return 'Students & Parents';
      case 'TEACHERS':
        return 'Teachers';
      case 'BOTH':
        return 'Everyone';
      default:
        return audience ?? 'Unknown';
    }
  }

  IconData _audienceIcon(String? audience) {
    switch (audience) {
      case 'STUDENTS':
        return Icons.school_outlined;
      case 'TEACHERS':
        return Icons.person_outline_rounded;
      default:
        return Icons.groups_outlined;
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Date unavailable';

    final local = date.toLocal();

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '${local.day} ${months[local.month - 1]} '
        '${local.year} • $hour:$minute $period';
  }

  // --------------------------------------------------
  // ANNOUNCEMENT CARD
  // --------------------------------------------------

  Widget _buildAnnouncementCard(
    Map<String, dynamic> item,
  ) {
    final audience = item['audience']?.toString();
    final targetClassIds = item['targetClassIds'];

    final targetLabel =
        _classNamesForAnnouncement(targetClassIds);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.campaign_outlined,
                  color: primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title']?.toString() ??
                          'Announcement',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF25252D),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _formatDate(item['createdAt']),
                      style: TextStyle(
                        fontSize: 11,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Text(
            item['message']?.toString() ?? '',
            style: const TextStyle(
              color: Color(0xFF555560),
              fontSize: 13,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 16),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _infoChip(
                icon: _audienceIcon(audience),
                label: _audienceLabel(audience),
              ),
              _infoChip(
                icon: Icons.class_outlined,
                label: targetLabel,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: primary,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY STATE
  // --------------------------------------------------

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 45,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 72,
            width: 72,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.campaign_outlined,
              color: primary,
              size: 34,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'No Announcements Yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Publish your first announcement to keep students '
            'and teachers informed.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _showCreateAnnouncementSheet,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Create Announcement'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: BorderSide(color: primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PAGE UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateAnnouncementSheet,
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Create Announcement',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),

      body: SafeArea(
        child: RefreshIndicator(
          color: primary,
          onRefresh: () async {
            await Future.wait([
              _loadAnnouncements(),
              _loadClasses(),
            ]);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Announcements',
                                    style: TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Manage institution updates',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh',
                              onPressed: () {
                                _loadAnnouncements();
                                _loadClasses();
                              },
                              icon: const Icon(
                                Icons.refresh_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      Container(
                        padding: const EdgeInsets.all(17),
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Keep Everyone Informed',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  SizedBox(height: 7),
                                  Text(
                                    'Share important notices with '
                                    'students, parents and teachers.',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              Icons.campaign_rounded,
                              color: Colors.white.withValues(alpha: 0.9),
                              size: 43,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 23),

                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Published Announcements',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF292932),
                              ),
                            ),
                          ),
                          Text(
                            '${_announcements.length} total',
                            style: TextStyle(
                              fontSize: 11,
                              color: muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ),

              if (_isLoading && _announcements.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: primary,
                    ),
                  ),
                )
              else if (_announcements.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                  ),
                  sliver: SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmptyState(),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    100,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        return _buildAnnouncementCard(
                          _announcements[index],
                        );
                      },
                      childCount: _announcements.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
