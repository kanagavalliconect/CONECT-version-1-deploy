import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';

class AnnouncementsViewPage extends StatefulWidget {
  const AnnouncementsViewPage({super.key});

  @override
  State<AnnouncementsViewPage> createState() => _AnnouncementsViewPageState();
}

class _AnnouncementsViewPageState extends State<AnnouncementsViewPage> {
  static Color get primaryColor => AppColors.primary;
  static const Color backgroundColor = Color(0xFFF7F7F8);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedAudience = 'All';

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _announcements = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _fetchAnnouncements();
  }

  Future<void> _fetchAnnouncements() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final response = await DioClient.instance.client.get(
        '/announcements/my',
      );

      final data = response.data;

      List<dynamic> items = [];

      if (data is List) {
        items = data;
      } else if (data is Map<String, dynamic>) {
        final result = data['data'] ?? data['announcements'];
        if (result is List) {
          items = result;
        }
      }

      if (!mounted) return;

      setState(() {
        _announcements = items
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _isLoading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.response?.data is Map
            ? (e.response?.data['message']?.toString() ??
                'Unable to load announcements.')
            : 'Unable to connect. Please try again.';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Something went wrong. Please try again.';
        _isLoading = false;
      });
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '';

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

    return '${local.day} ${months[local.month - 1]} ${local.year} '
        '• $hour:$minute $period';
  }

  String _audienceLabel(dynamic value) {
    switch (value?.toString().toUpperCase()) {
      case 'STUDENTS':
        return 'Students';
      case 'TEACHERS':
        return 'Teachers';
      case 'BOTH':
        return 'Everyone';
      default:
        return 'Announcement';
    }
  }

  Widget _buildAnnouncementCard(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? 'Announcement';
    final message = item['message']?.toString() ?? '';
    final audience = _audienceLabel(item['audience']);
    final date = _formatDate(item['createdAt']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFECECEC)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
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
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.campaign_rounded,
                  color: primaryColor,
                  size: 23,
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
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF242424),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      date,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: Color(0xFF555555),
            ),
          ),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              audience,
              style: TextStyle(
                color: primaryColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(color: primaryColor),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _fetchAnnouncements,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_announcements.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetchAnnouncements,
        color: primaryColor,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Icon(
              Icons.notifications_none_rounded,
              size: 65,
              color: Colors.black26,
            ),
            SizedBox(height: 15),
            Center(
              child: Text(
                'No announcements yet',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54,
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'New announcements will appear here.',
                style: TextStyle(color: Colors.black45),
              ),
            ),
          ],
        ),
      );
    }

    final query = _searchQuery.trim().toLowerCase();
    final filteredAnnouncements = _announcements.where((item) {
      final text = ((item['title'] ?? '').toString() +
              ' ' +
              (item['message'] ?? '').toString())
          .toLowerCase();
      final matchesSearch = query.isEmpty || text.contains(query);
      final matchesAudience = _selectedAudience == 'All' ||
          _audienceLabel(item['audience']) == _selectedAudience;
      return matchesSearch && matchesAudience;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search announcements',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE3E4E8)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE3E4E8)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: ['All', 'Students', 'Teachers', 'Everyone']
                      .map((audience) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(audience),
                              selected: _selectedAudience == audience,
                              showCheckmark: false,
                              selectedColor:
                                  primaryColor.withValues(alpha: 0.12),
                              side: BorderSide(
                                color: _selectedAudience == audience
                                    ? primaryColor
                                    : const Color(0xFFE3E4E8),
                              ),
                              labelStyle: TextStyle(
                                color: _selectedAudience == audience
                                    ? primaryColor
                                    : Colors.black54,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedAudience = audience),
                            ),
                          ))
                      .toList(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchAnnouncements,
            color: primaryColor,
            child: filteredAnnouncements.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 70),
                      Icon(
                        Icons.filter_alt_off_outlined,
                        size: 44,
                        color: primaryColor.withValues(alpha: 0.45),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          _announcements.isEmpty
                              ? 'No announcements yet'
                              : 'No announcements match your filters',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredAnnouncements.length,
                    itemBuilder: (context, index) =>
                        _buildAnnouncementCard(filteredAnnouncements[index]),
                  ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: const AppDrawer(),
      backgroundColor: backgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 19,
        ),
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          color: Colors.white,
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(
          'Announcements',
        ),
        actions: [
          IconButton(
            onPressed: _fetchAnnouncements,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }
}
