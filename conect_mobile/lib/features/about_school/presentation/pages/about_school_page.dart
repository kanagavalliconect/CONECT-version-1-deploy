
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../providers/about_school_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../features/shell/presentation/shell_page.dart';
import '../../../../shared/widgets/app_drawer.dart';

class AboutSchoolPage extends ConsumerStatefulWidget {
  const AboutSchoolPage({super.key});

  @override
  ConsumerState<AboutSchoolPage> createState() => _AboutSchoolPageState();
}

class _AboutSchoolPageState extends ConsumerState<AboutSchoolPage> {
  final _introductionController = TextEditingController();
  final _historyController = TextEditingController();
  final _visionController = TextEditingController();
  final _missionController = TextEditingController();

  final GlobalKey<ScaffoldState> _pageScaffoldKey =
      GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();

  final GlobalKey _overviewKey = GlobalKey();
  final GlobalKey _editorKey = GlobalKey();
  final GlobalKey _leadershipKey = GlobalKey();
  final GlobalKey _achievementsKey = GlobalKey();
  final GlobalKey _facilitiesKey = GlobalKey();
  final GlobalKey _informationKey = GlobalKey();

  String? _loadedKey;
  String _selectedSection = 'Overview';

  bool _saving = false;

  static const double _contentMaxWidth = 1180;

  static const Color _statCardColor = Color(0xFF626873);

  @override
  void dispose() {
    _introductionController.dispose();
    _historyController.dispose();
    _visionController.dispose();
    _missionController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ThemeTokens get _tokens => ref.read(themeTokensProvider);

  bool _isAdmin() {
    final role = ref.read(authProvider).user?.role.toUpperCase();
    return role == 'ADMIN';
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  List<dynamic> _list(dynamic value) {
    return value is List ? value : [];
  }

  String _string(dynamic value, [String fallback = '']) {
    return value?.toString() ?? fallback;
  }

  Color _surfaceColor(ThemeTokens t) => t.surface;

  Color _borderColor(ThemeTokens t) => t.border;

  Color _mutedColor(ThemeTokens t) => t.textSecondary;

  Color _softPrimary(ThemeTokens t) =>
      Color.alphaBlend(t.primary.withOpacity(0.075), t.surface);

  BoxDecoration _cardDecoration(
    ThemeTokens t, {
    double radius = 16,
    bool shadow = false,
  }) {
    return BoxDecoration(
      color: _surfaceColor(t),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _borderColor(t)),
      boxShadow: shadow
          ? [
              BoxShadow(
                color: Colors.black.withOpacity(0.035),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ]
          : null,
    );
  }

  void _initializeControllers(Map<String, dynamic> data) {
    final profile = _map(data['profile']);
    final key = _string(
      profile['updatedAt'],
      profile['id']?.toString() ?? 'new-profile',
    );

    if (_loadedKey == key) return;

    _loadedKey = key;
    _introductionController.text = _string(profile['introduction']);
    _historyController.text = _string(profile['history']);
    _visionController.text = _string(profile['vision']);
    _missionController.text = _string(profile['mission']);
  }

  Future<void> _refresh() async {
    _loadedKey = null;
    ref.invalidate(aboutSchoolProvider);
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red.shade700 : _tokens.primary,
        margin: const EdgeInsets.all(14),
      ),
    );
  }

  Future<void> _openProfileEditor() async {
    final targetContext = _editorKey.currentContext;

    if (targetContext == null) return;

    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
      alignment: 0.04,
    );
  }

  Future<void> _saveProfile() async {
    if (_saving) return;

    if (_introductionController.text.trim().isEmpty ||
        _visionController.text.trim().isEmpty ||
        _missionController.text.trim().isEmpty) {
      _message(
        'Please enter the introduction, vision and mission.',
        error: true,
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final repository = ref.read(aboutSchoolRepositoryProvider);

      await repository.updateAboutSchool(
        introduction: _introductionController.text.trim(),
        history: _historyController.text.trim(),
        vision: _visionController.text.trim(),
        mission: _missionController.text.trim(),
      );

      _message('School information saved successfully.');
      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publish(bool value) async {
    if (_saving) return;

    setState(() => _saving = true);

    try {
      final repository = ref.read(aboutSchoolRepositoryProvider);

      final result = await repository.publishAboutSchool(
        isPublished: value,
      );

      _message(
        _string(
          result['message'],
          value ? 'Profile published.' : 'Profile unpublished.',
        ),
      );

      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Map<String, String>?> _showFormDialog({
    required String title,
    required Map<String, String> fields,
  }) async {
    final t = _tokens;
    final controllers = <String, TextEditingController>{};

    for (final entry in fields.entries) {
      controllers[entry.key] = TextEditingController(text: entry.value);
    }

    String? imageField;
    for (final key in fields.keys) {
      if (key == 'Photo URL' || key == 'Image URL') {
        imageField = key;
        break;
      }
    }

    var imageUrl = imageField == null ? null : fields[imageField];
    var uploadingImage = false;

    try {
      final result = await showDialog<Map<String, String>>(
        context: context,
        barrierDismissible: !uploadingImage,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              return AlertDialog(
                backgroundColor: t.surface,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Text(
                  title,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
                content: SizedBox(
                  width: 440,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: controllers.entries.map((entry) {
                        if (entry.key == imageField) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (imageUrl != null &&
                                    imageUrl!.isNotEmpty) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      imageUrl!,
                                      height: 150,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _imageUnavailable(
                                        t,
                                        height: 100,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                OutlinedButton.icon(
                                  onPressed: uploadingImage
                                      ? null
                                      : () async {
                                          setDialogState(
                                            () => uploadingImage = true,
                                          );
                                          try {
                                            final picked =
                                                await _pickAboutImage();
                                            if (picked == null) return;

                                            final url = await ref
                                                .read(
                                                  aboutSchoolRepositoryProvider,
                                                )
                                                .uploadImage(
                                                  bytes: picked.bytes,
                                                  filename: picked.name,
                                                );

                                            if (!dialogContext.mounted) {
                                              return;
                                            }

                                            setDialogState(
                                              () => imageUrl = url,
                                            );
                                          } catch (error) {
                                            _message(
                                              error.toString(),
                                              error: true,
                                            );
                                          } finally {
                                            if (dialogContext.mounted) {
                                              setDialogState(
                                                () => uploadingImage = false,
                                              );
                                            }
                                          }
                                        },
                                  icon: uploadingImage
                                      ? const SizedBox(
                                          width: 17,
                                          height: 17,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.add_photo_alternate_outlined,
                                        ),
                                  label: Text(
                                    uploadingImage
                                        ? 'Uploading image...'
                                        : 'Choose image',
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        final isLong = [
                          'Biography',
                          'Description',
                        ].contains(entry.key);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: TextField(
                            controller: entry.value,
                            maxLines: isLong ? 4 : 1,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              labelText: entry.key,
                              hintText: 'Enter ${entry.key.toLowerCase()}',
                              filled: true,
                              fillColor: t.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: BorderSide(color: t.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: BorderSide(color: t.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: BorderSide(
                                  color: t.primary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                actions: [
                  TextButton(
                    onPressed: uploadingImage
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: uploadingImage
                        ? null
                        : () {
                            final values = <String, String>{};

                            for (final entry in controllers.entries) {
                              values[entry.key] = entry.key == imageField
                                  ? (imageUrl ?? '')
                                  : entry.value.text.trim();
                            }

                            Navigator.pop(dialogContext, values);
                          },
                    child: const Text('Save'),
                  ),
                ],
              );
            },
          );
        },
      );

      return result;
    } finally {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  Future<({Uint8List bytes, String name})?> _pickAboutImage() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: _tokens.primary,
                ),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              ListTile(
                leading: Icon(
                  Icons.folder_open_outlined,
                  color: _tokens.primary,
                ),
                title: const Text('Browse files'),
                onTap: () => Navigator.pop(sheetContext, 'files'),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == 'gallery') {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
      );
      if (image == null) return null;

      final cropped = await _cropAboutImage(image.path);
      if (cropped == null) return null;

      return (
        bytes: await cropped.readAsBytes(),
        name: image.name,
      );
    }

    if (source == 'files') {
      final result = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
      );

      final file = result != null && result.files.isNotEmpty
          ? result.files.first
          : null;

      if (file == null || file.bytes == null) return null;

      if (file.path != null) {
        final cropped = await _cropAboutImage(file.path!);
        if (cropped == null) return null;
        return (bytes: await cropped.readAsBytes(), name: file.name);
      }

      return (
        bytes: file.bytes!,
        name: file.name,
      );
    }

    return null;
  }

  Future<CroppedFile?> _cropAboutImage(String path) {
    final screenSize = MediaQuery.sizeOf(context);
    final cropperWidth = (screenSize.width - 88).clamp(240.0, 480.0).round();
    final cropperHeight = (screenSize.height - 300).clamp(240.0, 420.0).round();

    return ImageCropper().cropImage(
      sourcePath: path,
      maxWidth: 1600,
      maxHeight: 1200,
      compressQuality: 88,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop photo',
          toolbarColor: _tokens.primary,
          toolbarWidgetColor: Colors.white,
          lockAspectRatio: false,
        ),
        IOSUiSettings(
          title: 'Crop photo',
          aspectRatioLockEnabled: false,
        ),
        WebUiSettings(
          context: context,
          size: CropperSize(width: cropperWidth, height: cropperHeight),
        ),
      ],
    );
  }

  Future<void> _saveLeader(
    String role,
    Map<String, dynamic>? existing,
  ) async {
    if (_saving) return;

    final values = await _showFormDialog(
      title: existing == null ? 'Add $role' : 'Edit $role',
      fields: {
        'Name': _string(existing?['name']),
        'Designation': _string(existing?['designation']),
        'Photo URL': _string(existing?['photoUrl']),
        'Biography': _string(existing?['biography']),
      },
    );

    if (values == null) return;

    if ((values['Name'] ?? '').isEmpty) {
      _message('Leader name is required.', error: true);
      return;
    }

    setState(() => _saving = true);

    try {
      final repository = ref.read(aboutSchoolRepositoryProvider);

      await repository.saveLeader(
        role: role.toUpperCase().replaceAll(' ', '_'),
        name: values['Name']!,
        designation: values['Designation'],
        photoUrl: values['Photo URL'],
        biography: values['Biography'],
      );

      _message('$role details saved.');
      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addAchievement() async {
    if (_saving) return;

    final values = await _showFormDialog(
      title: 'Add Achievement',
      fields: {
        'Title': '',
        'Description': '',
        'Image URL': '',
      },
    );

    if (values == null) return;

    if ((values['Title'] ?? '').isEmpty) {
      _message('Achievement title is required.', error: true);
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(aboutSchoolRepositoryProvider).addAchievement(
            title: values['Title']!,
            description: values['Description'],
            imageUrl: values['Image URL'],
          );

      _message('Achievement added successfully.');
      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editAchievement(Map<String, dynamic> achievement) async {
    if (_saving) return;

    final values = await _showFormDialog(
      title: 'Edit Achievement',
      fields: {
        'Title': _string(achievement['title']),
        'Description': _string(achievement['description']),
        'Image URL': _string(achievement['imageUrl']),
      },
    );

    if (values == null) return;
    if ((values['Title'] ?? '').isEmpty) {
      _message('Achievement title is required.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(aboutSchoolRepositoryProvider).updateAchievement(
            id: _string(achievement['id']),
            title: values['Title']!,
            description: values['Description'],
            imageUrl: values['Image URL'],
          );
      _message('Achievement updated successfully.');
      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addFacility() async {
    if (_saving) return;

    final values = await _showFormDialog(
      title: 'Add School Facility',
      fields: {
        'Name': '',
        'Description': '',
        'Image URL': '',
      },
    );

    if (values == null) return;

    if ((values['Name'] ?? '').isEmpty) {
      _message('Facility name is required.', error: true);
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(aboutSchoolRepositoryProvider).addFacility(
            name: values['Name']!,
            description: values['Description'],
            imageUrl: values['Image URL'],
          );

      _message('Facility added successfully.');
      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDelete(String title) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _tokens.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Text(
              'Delete item?',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            content: Text('Are you sure you want to delete $title?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _deleteItem(
    String id,
    String type,
    String label,
  ) async {
    if (_saving || id.isEmpty) return;
    if (!await _confirmDelete(label)) return;

    setState(() => _saving = true);

    try {
      final repository = ref.read(aboutSchoolRepositoryProvider);

      if (type == 'leader') {
        await repository.deleteLeader(id);
      } else if (type == 'achievement') {
        await repository.deleteAchievement(id);
      } else {
        await repository.deleteFacility(id);
      }

      _message('$label deleted successfully.');
      await _refresh();
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _scrollToSection(String section) async {
    final keys = {
      'Overview': _overviewKey,
      'Leadership': _leadershipKey,
      'Achievements': _achievementsKey,
      'Facilities': _facilitiesKey,
      'School Information': _informationKey,
    };

    final key = keys[section];
    final targetContext = key?.currentContext;

    if (targetContext == null) return;

    setState(() => _selectedSection = section);

    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      alignment: 0.04,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final isAdmin = _isAdmin();
    final aboutAsync = ref.watch(aboutSchoolProvider);

    return Scaffold(
      key: _pageScaffoldKey,
      drawer: const AppDrawer(),
      backgroundColor: t.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: t.header,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Open menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final pageScaffold = _pageScaffoldKey.currentState;
            if (pageScaffold?.hasDrawer ?? false) {
              pageScaffold!.openDrawer();
            } else {
              final shellScaffold = ShellPage.shellScaffoldKey.currentState;
              if (shellScaffold?.hasDrawer ?? false) {
                shellScaffold!.openDrawer();
              }
            }
          },
        ),
        titleSpacing: 4,
        title: const Text(
          'About School',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _saving ? null : _refresh,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: aboutAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: t.primary),
        ),
        error: (error, stack) => _errorView(error.toString(), t),
        data: (data) {
          _initializeControllers(data);

          final school = _map(data['school']);
          final profile = _map(data['profile']);
          final leaders = _list(profile['leaders']);
          final achievements = _list(profile['achievements']);
          final facilities = _list(profile['facilities']);
          final published = data['isPublished'] == true;
          final completion = ((data['completion'] as num?)?.toInt() ?? 0)
              .clamp(0, 100);

          return Stack(
            children: [
              Column(
                children: [
                  _sectionNavigation(
                    t,
                    <String>[
                      'Overview',
                      'Leadership',
                      if (isAdmin || achievements.isNotEmpty) 'Achievements',
                      if (isAdmin || facilities.isNotEmpty) 'Facilities',
                      if (!isAdmin) 'School Information',
                    ],
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      color: t.primary,
                      onRefresh: _refresh,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final horizontalPadding =
                              constraints.maxWidth > 900 ? 28.0 : 16.0;

                          return ListView(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              18,
                              horizontalPadding,
                              36,
                            ),
                            children: [
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: _contentMaxWidth,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        key: _overviewKey,
                                        child: _hero(
                                          school,
                                          published,
                                          t,
                                        ),
                                      ),
                                      if (isAdmin) ...[
                                        const SizedBox(height: 16),
                                        _adminStatus(
                                          completion,
                                          published,
                                          t,
                                        ),
                                        const SizedBox(height: 22),
                                        Container(
                                          key: _editorKey,
                                          child: _editorSection(t),
                                        ),
                                      ] else ...[
                                        const SizedBox(height: 20),
                                        _readerIntroduction(
                                          profile,
                                          school,
                                          t,
                                        ),
                                      ],
                                      const SizedBox(height: 26),
                                      Container(
                                        key: _leadershipKey,
                                        child: _sectionHeading(
                                          'Our Leadership',
                                          'Meet the people guiding our institution',
                                          t,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      ..._leaderCards(
                                        leaders,
                                        isAdmin,
                                        t,
                                      ),
                                      if (achievements.isNotEmpty ||
                                          isAdmin) ...[
                                        const SizedBox(height: 26),
                                        Container(
                                          key: _achievementsKey,
                                          child: _sectionHeading(
                                            'Achievements',
                                            'Milestones that make us proud',
                                            t,
                                            onAdd: isAdmin
                                                ? _addAchievement
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        ..._achievementCards(
                                          achievements,
                                          isAdmin,
                                          t,
                                        ),
                                        if (isAdmin && achievements.isEmpty)
                                          _emptySection(
                                            'No achievements added yet.',
                                            t,
                                          ),
                                      ],
                                      if (facilities.isNotEmpty ||
                                          isAdmin) ...[
                                        const SizedBox(height: 26),
                                        Container(
                                          key: _facilitiesKey,
                                          child: _sectionHeading(
                                            'Our Facilities',
                                            'Spaces and resources for better learning',
                                            t,
                                            onAdd:
                                                isAdmin ? _addFacility : null,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        ..._facilityCards(
                                          facilities,
                                          isAdmin,
                                          t,
                                        ),
                                        if (isAdmin && facilities.isEmpty)
                                          _emptySection(
                                            'No facilities added yet.',
                                            t,
                                          ),
                                      ],
                                      if (!isAdmin) ...[
                                        const SizedBox(height: 26),
                                        Container(
                                          key: _informationKey,
                                          child: _readerVisionMission(
                                            profile,
                                            t,
                                          ),
                                        ),
                                      ],
                                      if (isAdmin) ...[
                                        const SizedBox(height: 24),
                                        _publishCard(published, t),
                                      ],
                                      const SizedBox(height: 28),
                                      Center(
                                        child: Text(
                                          'ABOUT OUR INSTITUTION',
                                          style: TextStyle(
                                            fontSize: 10,
                                            letterSpacing: 2,
                                            fontWeight: FontWeight.w800,
                                            color: t.textMuted,
                                          ),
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
                    ),
                  ),
                ],
              ),
              if (_saving)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black.withOpacity(0.07),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 18,
                        ),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: t.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Please wait...',
                              style: TextStyle(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionNavigation(ThemeTokens t, List<String> sections) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(
          bottom: BorderSide(color: t.border),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 9,
        ),
        child: Row(
          children: sections.map((section) {
            final selected = _selectedSection == section;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Material(
                color: selected ? t.primary : t.background,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  onTap: () => _scrollToSection(section),
                  borderRadius: BorderRadius.circular(9),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    child: Text(
                      section,
                      style: TextStyle(
                        color: selected ? Colors.white : t.textSecondary,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _errorView(String error, ThemeTokens t) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: _softPrimary(t),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.school_outlined,
                  size: 38,
                  color: t.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'About School is not available yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isAdmin()
                    ? 'Start adding your school information to create your profile.'
                    : 'Your school has not published its profile yet.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
              if (_isAdmin()) ...[
                const SizedBox(height: 12),
                Text(
                  'Technical detail: $error',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    color: t.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(
    Map<String, dynamic> school,
    bool published,
    ThemeTokens t,
  ) {
    final name = _string(school['name'], 'Our School');
    final logo = _string(school['logoUrl']);
    final banner = _string(school['bannerUrl']);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 480;
        final bannerHeight = compact ? 138.0 : 166.0;

        return Container(
          decoration: BoxDecoration(
            color: t.primary,
            borderRadius: BorderRadius.circular(17),
            boxShadow: [
              BoxShadow(
                color: t.primary.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: bannerHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (banner.isNotEmpty)
                      Image.network(
                        banner,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _bannerFallback(t),
                      )
                    else
                      _bannerFallback(t),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(0.02),
                            Colors.black.withOpacity(0.62),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 15,
                      child: Row(
                        children: [
                          Container(
                            width: compact ? 52 : 60,
                            height: compact ? 52 : 60,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: logo.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      logo,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _schoolIcon(t),
                                    ),
                                  )
                                : _schoolIcon(t),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: compact ? 16 : 20,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 13),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFFFFD66B),
                      size: 17,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Discover our story, people and achievements',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (published) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.verified_rounded,
                        color: Color(0xFF8EE5C2),
                        size: 19,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _bannerFallback(ThemeTokens t) {
    return Container(
      decoration: BoxDecoration(
        gradient: t.primaryGradient,
      ),
      child: const Center(
        child: Icon(
          Icons.school_rounded,
          size: 70,
          color: Colors.white24,
        ),
      ),
    );
  }

  Widget _schoolIcon(ThemeTokens t) {
    return Container(
      color: _softPrimary(t),
      alignment: Alignment.center,
      child: Icon(
        Icons.school_rounded,
        color: t.primary,
        size: 30,
      ),
    );
  }

    // Corporate-style interactive profile completion card.
  // Tapping the card takes the admin directly to the School Story editor.
  Widget _adminStatus(
    int completion,
    bool published,
    ThemeTokens t,
  ) {
    return Material(
      color: _statCardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.12),
      child: InkWell(
        onTap: _saving ? null : _openProfileEditor,
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.white.withOpacity(0.10),
        highlightColor: Colors.white.withOpacity(0.05),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Completion header
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.analytics_outlined,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profile Completion',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Your school profile progress',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$completion%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Completion progress
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: completion / 100,
                  minHeight: 9,
                  backgroundColor: Colors.white.withOpacity(0.22),
                  color: Colors.white,
                ),
              ),

              const SizedBox(height: 9),

              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '$completion% completed',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              const SizedBox(height: 15),

              Divider(
                height: 1,
                thickness: 1,
                color: Colors.white.withOpacity(0.18),
              ),

              const SizedBox(height: 14),

              // Publication status
              Row(
                children: [
                  Icon(
                    published
                        ? Icons.public_rounded
                        : Icons.edit_note_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          published
                              ? 'Profile Published'
                              : 'Draft – Not Published',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          published
                              ? 'Visible to your community'
                              : 'Complete your profile to publish',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.13),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      published ? 'LIVE' : 'DRAFT',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Interactive footer
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withOpacity(0.15),
                    ),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Tap to edit school information',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
        
  Widget _editorSection(ThemeTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'School Story',
          'Tell everyone what makes your school special',
          t,
        ),
        const SizedBox(height: 12),
        _textEditor(
          'Introduction',
          'Introduce your school, its culture and its learning environment.',
          _introductionController,
          Icons.waving_hand_rounded,
          t,
        ),
        _textEditor(
          'Our History',
          'Share the journey and milestones of your institution.',
          _historyController,
          Icons.history_edu_rounded,
          t,
        ),
        _textEditor(
          'Our Vision',
          'What future do you want to create for your students?',
          _visionController,
          Icons.visibility_rounded,
          t,
        ),
        _textEditor(
          'Our Mission',
          'Describe your values, purpose and educational commitment.',
          _missionController,
          Icons.flag_rounded,
          t,
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: _saving ? null : _saveProfile,
            icon: const Icon(Icons.save_rounded, size: 18),
            label: const Text(
              'Save School Information',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _textEditor(
    String title,
    String hint,
    TextEditingController controller,
    IconData icon,
    ThemeTokens t,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration(t, radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 31,
                height: 31,
                decoration: BoxDecoration(
                  color: _softPrimary(t),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: t.primary, size: 17),
              ),
              const SizedBox(width: 9),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: t.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 13,
              height: 1.45,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                color: t.textMuted,
                fontSize: 12,
              ),
              filled: true,
              fillColor: t.background,
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.primary, width: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readerIntroduction(
    Map<String, dynamic> profile,
    Map<String, dynamic> school,
    ThemeTokens t,
  ) {
    final introduction = _string(profile['introduction']);
    final history = _string(profile['history']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _contentCard(
          'Welcome to ${_string(school['name'], 'Our School')}',
          introduction.isNotEmpty
              ? introduction
              : _string(school['description']),
          Icons.waving_hand_rounded,
          t,
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 12),
          _contentCard(
            'Our Journey',
            history,
            Icons.history_edu_rounded,
            t,
          ),
        ],
      ],
    );
  }

  Widget _readerVisionMission(
    Map<String, dynamic> profile,
    ThemeTokens t,
  ) {
    final vision = _string(profile['vision']);
    final mission = _string(profile['mission']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vision.isNotEmpty)
          _contentCard(
            'Our Vision',
            vision,
            Icons.visibility_rounded,
            t,
          ),
        if (mission.isNotEmpty) ...[
          const SizedBox(height: 12),
          _contentCard(
            'Our Mission',
            mission,
            Icons.flag_rounded,
            t,
          ),
        ],
      ],
    );
  }

  Widget _contentCard(
    String title,
    String content,
    IconData icon,
    ThemeTokens t,
  ) {
    if (content.trim().isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: _cardDecoration(t, radius: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _softPrimary(t),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: t.primary, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: t.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: TextStyle(
              color: t.textSecondary,
              height: 1.6,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(
    String title,
    String subtitle,
    ThemeTokens t, {
    VoidCallback? onAdd,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: t.textMuted,
                ),
              ),
            ],
          ),
        ),
        if (onAdd != null)
          IconButton.filledTonal(
            onPressed: _saving ? null : onAdd,
            tooltip: 'Add',
            style: IconButton.styleFrom(
              backgroundColor: _softPrimary(t),
              foregroundColor: t.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.add_rounded),
          ),
      ],
    );
  }

  List<Widget> _leaderCards(
    List<dynamic> leaders,
    bool isAdmin,
    ThemeTokens t,
  ) {
    const roles = [
      'PRINCIPAL',
      'VICE_PRINCIPAL',
      'CORRESPONDENT',
    ];

    const labels = {
      'PRINCIPAL': 'Principal',
      'VICE_PRINCIPAL': 'Vice Principal',
      'CORRESPONDENT': 'Correspondent',
    };

    final visibleLeaders = <Map<String, dynamic>>[];

    for (final role in roles) {
      Map<String, dynamic>? leader;

      for (final item in leaders) {
        final map = _map(item);
        if (map['role'] == role) {
          leader = map;
          break;
        }
      }

      if (leader != null || isAdmin) {
        visibleLeaders.add({
          'role': role,
          'label': labels[role]!,
          'leader': leader,
        });
      }
    }

    if (visibleLeaders.isEmpty) {
      return [
        _emptySection(
          'School leadership details will be available here.',
          t,
        ),
      ];
    }

    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 850
              ? 3
              : width >= 560
                  ? 2
                  : 1;

          final spacing = 12.0;
          final cardWidth =
              (width - (spacing * (columns - 1))) / columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: visibleLeaders.map((item) {
              final role = item['role'] as String;
              final label = item['label'] as String;
              final leader = item['leader'] as Map<String, dynamic>?;

              return SizedBox(
                width: cardWidth,
                child: _leaderCard(
                  role: role,
                  label: label,
                  leader: leader,
                  isAdmin: isAdmin,
                  t: t,
                ),
              );
            }).toList(),
          );
        },
      ),
    ];
  }

  Widget _leaderCard({
    required String role,
    required String label,
    required Map<String, dynamic>? leader,
    required bool isAdmin,
    required ThemeTokens t,
  }) {
    final name = _string(leader?['name']);
    final photo = _string(leader?['photoUrl']);
    final leaderId = _string(leader?['id'], role);
    final designation = _string(leader?['designation']);
    final biography = _string(leader?['biography']);

    return Container(
      decoration: _cardDecoration(t, radius: 15, shadow: true),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: leader == null
            ? (isAdmin ? () => _saveLeader(label, null) : null)
            : () => _showLeaderDetails(
                  role: role,
                  label: label,
                  leader: leader,
                  isAdmin: isAdmin,
                ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: 'about-school-leader-$leaderId',
                child: _leaderAvatar(photo, t, size: 82),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            label.toUpperCase(),
                            style: TextStyle(
                              color: t.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        if (isAdmin && leader != null)
                          IconButton(
                            tooltip: 'Edit $label',
                            onPressed: _saving
                                ? null
                                : () => _saveLeader(label, leader),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            color: t.primary,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      name.isEmpty ? 'Not added yet' : name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      designation.isNotEmpty
                          ? designation
                          : leader == null
                              ? 'Add a profile and photo'
                              : 'School leadership',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: t.textMuted),
                    ),
                    if (biography.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        biography,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          leader == null ? 'Add profile' : 'View profile',
                          style: TextStyle(
                            color: t.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Icon(Icons.arrow_forward_rounded,
                            color: t.primary, size: 16),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _leaderAvatar(String photo, ThemeTokens t, {required double size}) {
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photo.isEmpty
            ? _leaderPhotoPlaceholder(t)
            : Image.network(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _leaderPhotoPlaceholder(t),
              ),
      ),
    );
  }

  Widget _leaderPhotoPlaceholder(ThemeTokens t) {
    return Container(
      color: _softPrimary(t),
      child: Center(
        child: Icon(
          Icons.person_rounded,
          size: 65,
          color: t.primary.withOpacity(0.65),
        ),
      ),
    );
  }

  Future<void> _showLeaderDetails({
    required String role,
    required String label,
    required Map<String, dynamic> leader,
    required bool isAdmin,
  }) async {
    final t = _tokens;
    final name = _string(leader['name']);
    final photo = _string(leader['photoUrl']);
    final id = _string(leader['id'], role);
    final designation = _string(leader['designation']);
    final biography = _string(leader['biography']);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(22),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 10),
              decoration: BoxDecoration(
                color: t.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 52, 10),
                  child: Row(
                    children: [
                      Hero(
                        tag: 'about-school-leader-$id',
                        child: _leaderAvatar(photo, t, size: 92),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label.toUpperCase(),
                              style: TextStyle(
                                color: t.primary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 19,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
                                color: t.textPrimary,
                              ),
                            ),
                            if (designation.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                designation,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: t.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 8,
                  child: IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: Icon(Icons.close, color: t.textMuted),
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                children: [
                  if (biography.isNotEmpty) ...[
                    Text(
                      biography,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isAdmin)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 15),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _saveLeader(label, leader);
                          },
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit profile'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton.filledTonal(
                        tooltip: 'Delete profile',
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _deleteItem(id, 'leader', label);
                        },
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.red.withOpacity(0.09),
                          foregroundColor: Colors.red.shade700,
                        ),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _achievementCards(
    List<dynamic> achievements,
    bool isAdmin,
    ThemeTokens t,
  ) {
    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 850
              ? 3
              : constraints.maxWidth >= 560
                  ? 2
                  : 1;

          final spacing = 12.0;
          final width =
              (constraints.maxWidth - spacing * (columns - 1)) / columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: achievements.map((item) {
              final data = _map(item);
              final image = _string(data['imageUrl']);

              return SizedBox(
                width: width,
                child: Container(
                  decoration: _cardDecoration(t, radius: 14),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipOval(
                          child: SizedBox.square(
                            dimension: 76,
                            child: image.isNotEmpty
                                ? Image.network(
                                    image,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _achievementIcon(t),
                                  )
                                : _achievementIcon(t),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _string(data['title']),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: t.textPrimary,
                                ),
                              ),
                              if (_string(data['description']).isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  _string(data['description']),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.4,
                                    color: t.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (isAdmin)
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints.tightFor(
                                  width: 32,
                                  height: 32,
                                ),
                                padding: EdgeInsets.zero,
                                tooltip: 'Edit achievement',
                                onPressed: _saving
                                    ? null
                                    : () => _editAchievement(data),
                                icon: Icon(
                                  Icons.edit_outlined,
                                  color: t.primary,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints.tightFor(
                                  width: 32,
                                  height: 32,
                                ),
                                padding: EdgeInsets.zero,
                                tooltip: 'Delete achievement',
                                onPressed: _saving
                                    ? null
                                    : () => _deleteItem(
                                          _string(data['id']),
                                          'achievement',
                                          _string(
                                            data['title'],
                                            'achievement',
                                          ),
                                        ),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.red.shade600,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    ];
  }

  Widget _achievementIcon(ThemeTokens t) {
    return Container(
      color: const Color(0xFFFFF4DF),
      child: const Center(
        child: Icon(
          Icons.emoji_events_rounded,
          size: 36,
          color: Color(0xFFE6A52E),
        ),
      ),
    );
  }

  List<Widget> _facilityCards(
    List<dynamic> facilities,
    bool isAdmin,
    ThemeTokens t,
  ) {
    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 850
              ? 3
              : constraints.maxWidth >= 560
                  ? 2
                  : 1;

          final spacing = 12.0;
          final width =
              (constraints.maxWidth - spacing * (columns - 1)) / columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: facilities.map((item) {
              final data = _map(item);
              final image = _string(data['imageUrl']);

              return SizedBox(
                width: width,
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: _cardDecoration(t, radius: 14),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 70,
                          height: 70,
                          child: image.isNotEmpty
                              ? Image.network(
                                  image,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _facilityIcon(t),
                                )
                              : _facilityIcon(t),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _string(data['name']),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                                color: t.textPrimary,
                              ),
                            ),
                            if (_string(data['description']).isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                _string(data['description']),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
                                  color: t.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isAdmin)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Delete facility',
                          onPressed: _saving
                              ? null
                              : () => _deleteItem(
                                    _string(data['id']),
                                    'facility',
                                    _string(data['name'], 'facility'),
                                  ),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.red.shade600,
                            size: 19,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    ];
  }

  Widget _facilityIcon(ThemeTokens t) {
    return Container(
      color: const Color(0xFFE8F7F1),
      alignment: Alignment.center,
      child: const Icon(
        Icons.apartment_rounded,
        size: 30,
        color: Color(0xFF21966B),
      ),
    );
  }

  Widget _imageUnavailable(
    ThemeTokens t, {
    double height = 90,
  }) {
    return Container(
      height: height,
      color: t.background,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: t.textMuted,
        size: 28,
      ),
    );
  }

  Widget _emptySection(String message, ThemeTokens t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(t, radius: 14),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: t.textMuted,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _publishCard(bool published, ThemeTokens t) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _softPrimary(t),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: t.primary.withOpacity(0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                published
                    ? Icons.check_circle_outline_rounded
                    : Icons.public_rounded,
                color: t.primary,
                size: 21,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  published ? 'Your profile is live' : 'Ready to go live?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: t.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            published
                ? 'Teachers and students can view your published school profile.'
                : 'Save your school details, then publish them for teachers and students.',
            style: TextStyle(
              color: t.textSecondary,
              height: 1.5,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              onPressed: _saving ? null : () => _publish(!published),
              icon: Icon(
                published
                    ? Icons.visibility_off_rounded
                    : Icons.public_rounded,
                size: 18,
              ),
              label: Text(
                published ? 'Unpublish Profile' : 'Publish About School',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor:
                    published ? Colors.orange.shade800 : t.buttonPrimary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}




