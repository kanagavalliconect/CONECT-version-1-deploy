import 'package:flutter/material.dart';

import '../../../../core/network/community_client.dart';
import '../../../../core/theme/app_colors.dart';

class EventRegistrationsPage extends StatefulWidget {
  const EventRegistrationsPage({
    super.key,
    required this.eventId,
    required this.eventTitle,
    this.collegeId,
  });

  final String eventId;
  final String eventTitle;
  final String? collegeId;

  @override
  State<EventRegistrationsPage> createState() => _EventRegistrationsPageState();
}

class _EventRegistrationsPageState extends State<EventRegistrationsPage> {
  late Future<List<Map<String, dynamic>>> _registrations;

  @override
  void initState() {
    super.initState();
    _registrations = _loadRegistrations();
  }

  Future<List<Map<String, dynamic>>> _loadRegistrations() async {
    final parts = widget.eventId.split(':');
    final source = parts.length > 1 ? parts.first : 'COLLEGE';
    final eventId = parts.length > 1 ? parts.skip(1).join(':') : widget.eventId;
    final response = await CommunityClient.instance.client.get(
      '/community/events/${Uri.encodeComponent(source)}/${Uri.encodeComponent(eventId)}/registrations',
    );
    return ((response.data['registrations'] as List?) ?? [])
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Event Registrants'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _registrations,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Unable to load registrants: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final registrations = snapshot.data!;
          if (registrations.isEmpty) {
            return Center(
              child: Text(
                'No one has registered for ${widget.eventTitle} yet.',
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: registrations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _RegistrationCard(
              registration: registrations[index],
            ),
          );
        },
      ),
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({required this.registration});

  final Map<String, dynamic> registration;

  String _value(String key) {
    final value = registration[key]?.toString().trim() ?? '';
    return value.isEmpty ? 'Not provided' : value;
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _value('name'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            _detail(Icons.email_outlined, _value('email')),
            _detail(Icons.phone_outlined, _value('phone')),
            _detail(Icons.school_outlined, _value('institutionName')),
            _detail(
                Icons.location_on_outlined, 'Pincode: ${_value('pincode')}'),
            _detail(Icons.badge_outlined, _value('role')),
          ],
        ),
      ),
    );
  }

  Widget _detail(IconData icon, String value) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(child: SelectableText(value)),
          ],
        ),
      );
}
