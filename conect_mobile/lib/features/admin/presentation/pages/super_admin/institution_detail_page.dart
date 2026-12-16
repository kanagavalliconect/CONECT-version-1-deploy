import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/schools_provider.dart';

class SuperAdminInstitutionDetailPage extends ConsumerWidget {
  final String institutionId;

  const SuperAdminInstitutionDetailPage({
    super.key,
    required this.institutionId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(
      schoolDetailProvider(institutionId),
    );

    return detailAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(
          color: SuperAdminTheme.maroonPrimary,
        ),
      ),
      error: (error, _) => _buildError(context, ref, error),
      data: (school) {
        return DefaultTabController(
          length: 3,
          child: Container(
            color: Colors.white,
            child: NestedScrollView(
              physics: const ClampingScrollPhysics(),

              // Profile scrolls with the page.
              // Tabs remain pinned when the profile scrolls away.
              headerSliverBuilder: (context, innerBoxIsScrolled) {
                return [
                  SliverToBoxAdapter(
                    child: _buildInstitutionHeader(
                      context,
                      school,
                    ),
                  ),
                  const SliverPersistentHeader(
                    pinned: true,
                    delegate: _InstitutionTabBarDelegate(
                      TabBar(
                        isScrollable: false,
                        tabAlignment: TabAlignment.fill,
                        labelColor: SuperAdminTheme.maroonPrimary,
                        unselectedLabelColor: SuperAdminTheme.textMuted,
                        indicatorColor: SuperAdminTheme.maroonPrimary,
                        indicatorWeight: 3,
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        tabs: [
                          Tab(
                            icon: Icon(
                              Icons.dashboard_outlined,
                              size: 18,
                            ),
                            text: 'Overview',
                          ),
                          Tab(
                            icon: Icon(
                              Icons.location_on_outlined,
                              size: 18,
                            ),
                            text: 'Contact & Address',
                          ),
                          Tab(
                            icon: Icon(
                              Icons.workspace_premium_outlined,
                              size: 18,
                            ),
                            text: 'Subscription',
                          ),
                        ],
                      ),
                    ),
                  ),
                ];
              },

              // Tab content
              body: TabBarView(
                children: [
                  _buildOverviewTab(school, context, ref),
                  _buildContactTab(school),
                  _buildSubscriptionTab(school, context, ref),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------
  // INSTITUTION PROFILE HEADER
  // ---------------------------------------------------------

  Widget _buildInstitutionHeader(
    BuildContext context,
    SchoolDetail school,
  ) {
    final isActive = school.status.toUpperCase() == 'ACTIVE';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 12,
      ),
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 500;

          final profile = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: SuperAdminTheme.maroonPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    school.name.isNotEmpty ? school.name[0].toUpperCase() : 'C',
                    style: const TextStyle(
                      color: SuperAdminTheme.maroonPrimary,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      school.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: SuperAdminTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Code: ${school.code}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: SuperAdminTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Type: ${school.type}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: SuperAdminTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy institution code',
                onPressed: () {
                  _copyToClipboard(
                    context,
                    school.code,
                    'Institution code copied',
                  );
                },
                icon: const Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: SuperAdminTheme.textMuted,
                ),
              ),
            ],
          );

          final status = Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: isActive
                  ? SuperAdminTheme.success.withValues(alpha: 0.10)
                  : SuperAdminTheme.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isActive
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  size: 14,
                  color: isActive
                      ? SuperAdminTheme.success
                      : SuperAdminTheme.warning,
                ),
                const SizedBox(width: 6),
                Text(
                  school.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isActive
                        ? SuperAdminTheme.success
                        : SuperAdminTheme.warning,
                  ),
                ),
              ],
            ),
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(child: profile),
                const SizedBox(width: 12),
                status,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              profile,
              const SizedBox(height: 14),
              status,
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // OVERVIEW TAB
  // ---------------------------------------------------------

  Widget _buildOverviewTab(
    SchoolDetail school,
    BuildContext context,
    WidgetRef ref,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBasicInfoSection(school, context, ref),
          const SizedBox(height: 14),
          _buildSection(
            title: 'Academic Information',
            subtitle: 'Institution academic profile',
            icon: Icons.school_outlined,
            rows: [
              _infoRow('Academic Year', school.academicYear),
              _infoRow('Board', school.board ?? 'N/A'),
              _infoRow('Medium', school.medium),
              _infoRow(
                'Established Year',
                school.establishedYear?.toString() ?? 'N/A',
              ),
              _infoRow(
                'Registered On',
                DateFormat('MMM dd, yyyy').format(school.createdAt),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildSection(
            title: 'Institution Statistics',
            subtitle: 'Current institution overview',
            icon: Icons.analytics_outlined,
            rows: [
              _infoRow('Total Users', '${school.userCount}'),
              _infoRow('Institution Code', school.code),
              _infoRow('Institution Type', school.type),
              _infoRow('Current Status', school.status),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBasicInfoSection(
    SchoolDetail school,
    BuildContext context,
    WidgetRef ref,
  ) {
    final rows = <Widget>[
      _infoRow('Institution Name', school.name),
      _infoRow('Institution Code', school.code, copyable: true),
      _infoRow('Institution Type', school.type),
      _infoRow('Education Board', school.board ?? 'N/A'),
      _infoRow(
        'Established Year',
        school.establishedYear?.toString() ?? 'N/A',
      ),
      _infoRow('Description', school.description ?? 'N/A'),
      _infoRow('Website', school.website ?? 'N/A', copyable: true),
      if ((school.logoUrl ?? '').isNotEmpty)
        _institutionImageRow('School Logo', school.logoUrl!, isLogo: true),
      if ((school.bannerUrl ?? '').isNotEmpty)
        _institutionImageRow('Dashboard Banner', school.bannerUrl!),
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          onPressed: () => _editBasicInfo(context, ref, school),
          icon: const Icon(Icons.edit_outlined, size: 17),
          label: const Text('Edit basic information'),
          style: OutlinedButton.styleFrom(
            foregroundColor: SuperAdminTheme.maroonPrimary,
            side: const BorderSide(color: SuperAdminTheme.maroonPrimary),
          ),
        ),
      ),
    ];

    return _buildSection(
      title: 'Basic Institution Information',
      subtitle: 'Details entered when this institution was created',
      icon: Icons.business_outlined,
      rows: rows,
    );
  }

  Widget _institutionImageRow(
    String label,
    String source, {
    bool isLogo = false,
  }) {
    final provider = _institutionImageProvider(source);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SuperAdminTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: isLogo ? 96 : double.infinity,
              height: isLogo ? 96 : 130,
              color: SuperAdminTheme.background,
              alignment: Alignment.center,
              child: provider == null
                  ? const Icon(Icons.broken_image_outlined)
                  : Image(
                      image: provider,
                      fit: BoxFit.cover,
                      width: isLogo ? 96 : double.infinity,
                      height: isLogo ? 96 : 130,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: SuperAdminTheme.textMuted,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider<Object>? _institutionImageProvider(String? source) {
    if (source == null || source.isEmpty) return null;
    if (source.startsWith('data:image')) {
      try {
        return MemoryImage(base64Decode(source.split(',').last));
      } catch (_) {
        return null;
      }
    }
    return NetworkImage(source);
  }

  Future<void> _editBasicInfo(
    BuildContext pageContext,
    WidgetRef ref,
    SchoolDetail school,
  ) async {
    final nameController = TextEditingController(text: school.name);
    final codeController = TextEditingController(text: school.code);
    final boardController = TextEditingController(text: school.board ?? '');
    final yearController = TextEditingController(
      text: school.establishedYear?.toString() ?? '',
    );
    final descriptionController =
        TextEditingController(text: school.description ?? '');
    final websiteController = TextEditingController(text: school.website ?? '');
    final messenger = ScaffoldMessenger.of(pageContext);
    var selectedType = school.type;
    var logoUrl = school.logoUrl;
    var bannerUrl = school.bannerUrl;
    var saving = false;

    Future<void> pickImage({
      required bool isLogo,
      required StateSetter setDialogState,
      required BuildContext dialogContext,
    }) async {
      try {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: isLogo ? 512 : 1280,
          imageQuality: 80,
        );
        if (file == null) return;
        final bytes = await file.readAsBytes();
        if (isLogo && bytes.length > 500 * 1024) {
          if (dialogContext.mounted) {
            ScaffoldMessenger.of(dialogContext).showSnackBar(
              const SnackBar(content: Text('Logo must be under 500 KB')),
            );
          }
          return;
        }
        final dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        if (!dialogContext.mounted) return;
        setDialogState(() {
          if (isLogo) {
            logoUrl = dataUrl;
          } else {
            bannerUrl = dataUrl;
          }
        });
      } catch (error) {
        if (dialogContext.mounted) {
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            SnackBar(content: Text('Could not select image: $error')),
          );
        }
      }
    }

    try {
      await showDialog<void>(
        context: pageContext,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final types = <String>[
              'Primary School',
              'Middle School',
              'High School',
              'Higher Secondary',
              'International School',
              if (![
                'Primary School',
                'Middle School',
                'High School',
                'Higher Secondary',
                'International School',
              ].contains(selectedType))
                selectedType,
            ];

            Widget imageEditor(String title, String? source, bool isLogo) {
              final imageProvider = _institutionImageProvider(source);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: isLogo ? 76 : 150,
                          height: isLogo ? 76 : 82,
                          color: SuperAdminTheme.background,
                          child: imageProvider == null
                              ? const Icon(Icons.image_outlined)
                              : Image(
                                  image: imageProvider,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.broken_image_outlined,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: saving
                                  ? null
                                  : () => pickImage(
                                        isLogo: isLogo,
                                        setDialogState: setDialogState,
                                        dialogContext: dialogContext,
                                      ),
                              icon: const Icon(Icons.photo_library_outlined,
                                  size: 17),
                              label: Text(imageProvider == null
                                  ? 'Add image'
                                  : 'Change image'),
                            ),
                            if (imageProvider != null)
                              TextButton.icon(
                                onPressed: saving
                                    ? null
                                    : () => setDialogState(() {
                                          if (isLogo) {
                                            logoUrl = null;
                                          } else {
                                            bannerUrl = null;
                                          }
                                        }),
                                icon:
                                    const Icon(Icons.delete_outline, size: 17),
                                label: const Text('Remove'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }

            return AlertDialog(
              title: const Text('Edit basic institution information'),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Institution name *',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: codeController,
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[A-Za-z0-9-]')),
                          LengthLimitingTextInputFormatter(32),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Institution code *',
                          helperText: 'Use 3-32 letters, numbers, or hyphens',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedType,
                        decoration: const InputDecoration(
                            labelText: 'Institution type *'),
                        items: types
                            .map((type) => DropdownMenuItem(
                                  value: type,
                                  child: Text(type),
                                ))
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setDialogState(() => selectedType = value);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: boardController,
                        decoration:
                            const InputDecoration(labelText: 'Education board'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: yearController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        decoration: const InputDecoration(
                            labelText: 'Established year'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descriptionController,
                        minLines: 2,
                        maxLines: 4,
                        decoration:
                            const InputDecoration(labelText: 'Description'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: websiteController,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(labelText: 'Website'),
                      ),
                      const SizedBox(height: 18),
                      imageEditor('School logo', logoUrl, true),
                      const SizedBox(height: 18),
                      imageEditor('Dashboard banner', bannerUrl, false),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          if (name.length < 2) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text('Enter an institution name'),
                              ),
                            );
                            return;
                          }
                          final code = codeController.text.trim().toUpperCase();
                          if (!RegExp(r'^[A-Z0-9][A-Z0-9-]{2,31}$')
                              .hasMatch(code)) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Enter a valid institution code')));
                            return;
                          }
                          final yearText = yearController.text.trim();
                          final establishedYear =
                              yearText.isEmpty ? null : int.tryParse(yearText);
                          if (yearText.isNotEmpty && establishedYear == null) {
                            return;
                          }
                          setDialogState(() => saving = true);
                          try {
                            if (code != school.code.toUpperCase()) {
                              final availability = await DioClient
                                  .instance.client
                                  .get('/schools/check-code',
                                      queryParameters: {'code': code});
                              if (availability.data is Map &&
                                  availability.data['available'] != true) {
                                throw Exception(
                                    'That institution code is already in use');
                              }
                            }
                            await updateSchoolBasicInfo(school.id, {
                              'name': name,
                              'code': code,
                              'type': selectedType,
                              'board': boardController.text.trim(),
                              'establishedYear': establishedYear,
                              'description': descriptionController.text.trim(),
                              'website': websiteController.text.trim(),
                              'logoUrl': logoUrl,
                              'bannerUrl': bannerUrl,
                            });
                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);
                            ref.invalidate(schoolDetailProvider(school.id));
                            ref.invalidate(schoolsListProvider);
                            if (messenger.mounted) {
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Institution details updated'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } catch (error) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Could not update institution: $error'),
                              ),
                            );
                          }
                        },
                  icon: saving
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Save changes'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      nameController.dispose();
      codeController.dispose();
      boardController.dispose();
      yearController.dispose();
      descriptionController.dispose();
      websiteController.dispose();
    }
  }

  // ---------------------------------------------------------
  // CONTACT & ADDRESS TAB
  // ---------------------------------------------------------

  Widget _buildContactTab(SchoolDetail school) {
    final adminEmail = school.primaryAdmin?['email']?.toString().trim();
    final adminPhone = school.primaryAdmin?['phone']?.toString().trim();
    final institutionEmail = school.email?.trim();
    final institutionPhone = school.phone?.trim();
    final displayEmail = (institutionEmail?.isNotEmpty ?? false)
        ? institutionEmail!
        : (adminEmail?.isNotEmpty ?? false)
            ? adminEmail!
            : 'N/A';
    final displayPhone = (institutionPhone?.isNotEmpty ?? false)
        ? institutionPhone!
        : (adminPhone?.isNotEmpty ?? false)
            ? adminPhone!
            : 'N/A';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSection(
            title: 'Contact Information',
            subtitle: 'Official institution contact details',
            icon: Icons.contact_phone_outlined,
            rows: [
              _infoRow(
                (institutionEmail?.isNotEmpty ?? false)
                    ? 'Email'
                    : (adminEmail?.isNotEmpty ?? false)
                        ? 'Admin Email'
                        : 'Email',
                displayEmail,
                copyable: true,
              ),
              _infoRow(
                (institutionPhone?.isNotEmpty ?? false)
                    ? 'Phone'
                    : (adminPhone?.isNotEmpty ?? false)
                        ? 'Admin Phone'
                        : 'Phone',
                displayPhone,
                copyable: true,
              ),
              _infoRow(
                'Website',
                school.website ?? 'N/A',
                copyable: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildSection(
            title: 'Address Information',
            subtitle: 'Registered institution address',
            icon: Icons.location_on_outlined,
            rows: [
              _infoRow(
                'Address Line 1',
                school.addressLine1 ?? 'N/A',
              ),
              _infoRow('City', school.city ?? 'N/A'),
              _infoRow('State', school.state ?? 'N/A'),
              _infoRow('Country', school.country),
              _infoRow('Pincode', school.pincode ?? 'N/A'),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // SUBSCRIPTION TAB
  // ---------------------------------------------------------

  Widget _buildSubscriptionTab(
    SchoolDetail school,
    BuildContext context,
    WidgetRef ref,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSection(
            title: 'Current Subscription',
            subtitle: 'Institution plan and validity',
            icon: Icons.workspace_premium_outlined,
            rows: [
              _infoRow('Plan', school.subscriptionPlan),
              _infoRow('Status', school.status),
              _infoRow(
                'Start Date',
                school.subscriptionStart != null
                    ? DateFormat('MMM dd, yyyy')
                        .format(school.subscriptionStart!)
                    : 'N/A',
              ),
              _infoRow(
                'End Date',
                school.subscriptionEnd != null
                    ? DateFormat('MMM dd, yyyy').format(school.subscriptionEnd!)
                    : 'N/A',
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _editSubscription(context, school, ref),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Change Plan or Extend Subscription'),
              style: FilledButton.styleFrom(
                backgroundColor: SuperAdminTheme.maroonPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: SuperAdminTheme.maroonPrimary.withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: SuperAdminTheme.maroonPrimary.withValues(alpha: 0.12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Institution Configuration',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: SuperAdminTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Manage the institution appearance and enabled modules.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: SuperAdminTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 18),

                // Responsive action buttons
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 420;

                    final themeButton = _actionButton(
                      icon: Icons.palette_outlined,
                      label: 'Manage Theme',
                      onPressed: () {
                        context.push(
                          '/admin/institutions/${school.id}/theme',
                        );
                      },
                    );

                    final modulesButton = _actionButton(
                      icon: Icons.extension_outlined,
                      label: 'Manage Modules',
                      onPressed: () {
                        context.push(
                          '/admin/institutions/${school.id}/modules',
                        );
                      },
                    );

                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: themeButton),
                          const SizedBox(width: 12),
                          Expanded(child: modulesButton),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: themeButton,
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: modulesButton,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editSubscription(
    BuildContext context,
    SchoolDetail school,
    WidgetRef ref,
  ) async {
    try {
      final responses = await Future.wait([
        DioClient.instance.client
            .get('/schools/subscriptions/plans?active=true'),
        DioClient.instance.client
            .get('/schools/subscriptions/institutions/${school.id}'),
      ]);
      final plans = (responses[0].data as List).cast<Map>();
      final subscription = Map<String, dynamic>.from(responses[1].data as Map);
      if (plans.isEmpty) {
        throw StateError('No active subscription plans are available.');
      }
      final currentPlan = subscription['plan'] as Map?;
      var planId = currentPlan?['id']?.toString() ??
          plans
              .cast<Map>()
              .firstWhere(
                (plan) =>
                    plan['name'].toString().toLowerCase() ==
                    school.subscriptionPlan.toLowerCase(),
                orElse: () => plans.first,
              )['id']
              .toString();
      var start =
          DateTime.tryParse(subscription['startsAt']?.toString() ?? '') ??
              school.subscriptionStart ??
              DateTime.now();
      var expiry =
          DateTime.tryParse(subscription['expiresAt']?.toString() ?? '') ??
              school.subscriptionEnd ??
              DateTime.now().add(const Duration(days: 365));
      if (!context.mounted) return;
      final result = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('Subscription · ${school.name}'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: planId,
                    decoration: const InputDecoration(labelText: 'Plan'),
                    items: plans
                        .map((plan) => DropdownMenuItem<String>(
                              value: plan['id'].toString(),
                              child: Text(plan['name'].toString()),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => planId = value);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Subscription start date'),
                    subtitle: Text(DateFormat('MMM dd, yyyy').format(start)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: start,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setDialogState(() => start = picked);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Subscription expiry date'),
                    subtitle: Text(DateFormat('MMM dd, yyyy').format(expiry)),
                    trailing: const Icon(Icons.event_available_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: expiry,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setDialogState(() => expiry = picked);
                    },
                  ),
                  if (expiry.isBefore(start))
                    const Text('Expiry must be on or after the start date.',
                        style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: expiry.isBefore(start)
                    ? null
                    : () => Navigator.pop(dialogContext, {
                          'planId': planId,
                          'startsAt':
                              DateTime.utc(start.year, start.month, start.day)
                                  .toIso8601String(),
                          'expiresAt': DateTime.utc(
                                  expiry.year, expiry.month, expiry.day)
                              .toIso8601String(),
                        }),
                child: const Text('Save subscription'),
              ),
            ],
          ),
        ),
      );
      if (result == null) return;
      await DioClient.instance.client.post(
        '/schools/subscriptions/institutions/${school.id}/assign',
        data: result,
      );
      ref.invalidate(schoolDetailProvider(school.id));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Subscription updated and modules synchronized.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Unable to update subscription: $error')));
      }
    }
  }

  // ---------------------------------------------------------
  // REUSABLE SECTION
  // ---------------------------------------------------------

  Widget _buildSection({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> rows,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SuperAdminTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: SuperAdminTheme.maroonPrimary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: SuperAdminTheme.maroonPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: SuperAdminTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: SuperAdminTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(
            height: 1,
            color: SuperAdminTheme.border,
          ),
          const SizedBox(height: 14),
          ...rows,
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // INFORMATION ROW
  // ---------------------------------------------------------

  Widget _infoRow(
    String label,
    String value, {
    bool copyable = false,
  }) {
    final canCopy = copyable && value.trim().isNotEmpty && value != 'N/A';

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 340;

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: SuperAdminTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 5),
                _valueWidget(value, canCopy, context),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: constraints.maxWidth * 0.42,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: SuperAdminTheme.textMuted,
                  ),
                ),
              ),
              Expanded(
                child: _valueWidget(value, canCopy, context),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _valueWidget(
    String value,
    bool canCopy,
    BuildContext context,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            value.isEmpty ? 'N/A' : value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: SuperAdminTheme.textPrimary,
              height: 1.4,
            ),
          ),
        ),
        if (canCopy)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              _copyToClipboard(
                context,
                value,
                'Copied to clipboard',
              );
            },
            child: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(
                Icons.copy_rounded,
                size: 15,
                color: SuperAdminTheme.textMuted,
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------
  // ACTION BUTTON
  // ---------------------------------------------------------

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: FilledButton.styleFrom(
        backgroundColor: SuperAdminTheme.maroonPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // COPY ACTION
  // ---------------------------------------------------------

  void _copyToClipboard(
    BuildContext context,
    String value,
    String message,
  ) {
    Clipboard.setData(ClipboardData(text: value));

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: SuperAdminTheme.maroonPrimary,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  // ---------------------------------------------------------
  // ERROR STATE
  // ---------------------------------------------------------

  Widget _buildError(
    BuildContext context,
    WidgetRef ref,
    Object error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: SuperAdminTheme.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.cloud_off_outlined,
                size: 30,
                color: SuperAdminTheme.danger,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Unable to load institution',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: SuperAdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: SuperAdminTheme.textMuted,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {
                ref.invalidate(
                  schoolDetailProvider(institutionId),
                );
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
              style: FilledButton.styleFrom(
                backgroundColor: SuperAdminTheme.maroonPrimary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstitutionTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  const _InstitutionTabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Colors.white,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(
    covariant _InstitutionTabBarDelegate oldDelegate,
  ) {
    return oldDelegate.tabBar != tabBar;
  }
}
