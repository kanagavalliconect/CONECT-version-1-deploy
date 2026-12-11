import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/network/community_client.dart';
import '../../../../core/theme/app_colors.dart';
import 'event_registrations_page.dart';
import '../providers/events_provider.dart';

class EventDetailPage extends ConsumerStatefulWidget {
  final String eventId;
  final String? collegeId;
  const EventDetailPage({super.key, required this.eventId, this.collegeId});

  @override
  ConsumerState<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends ConsumerState<EventDetailPage> {
  bool _rsvping = false;

  Future<void> _toggleRsvp() async {
    setState(() => _rsvping = true);
    try {
      final current = ref
          .read(eventDetailProvider(
              (id: widget.eventId, collegeId: widget.collegeId)))
          .valueOrNull;
      final parts = widget.eventId.split(':');
      final source = parts.length > 1 ? parts.first : 'COLLEGE';
      final id = parts.length > 1 ? parts.skip(1).join(':') : widget.eventId;
      await CommunityClient.instance.client.post(
        '/community/events/${Uri.encodeComponent(source)}/${Uri.encodeComponent(id)}/rsvp',
        data: {'on': !(current?.rsvp ?? false)},
      );
      ref.invalidate(eventDetailProvider(
          (id: widget.eventId, collegeId: widget.collegeId)));
      ref.invalidate(eventAttendeesProvider(
          (id: widget.eventId, collegeId: widget.collegeId)));
      ref.invalidate(eventsProvider(widget.collegeId));
      if (mounted) {
        HapticFeedback.mediumImpact();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _rsvping = false);
    }
  }

  Future<void> _addToCalendar(EventDetail event) async {
    HapticFeedback.selectionClick();

    final start = event.startAt.toUtc();
    final end = event.endAt.toUtc();
    String fmt(DateTime d) => DateFormat("yyyyMMdd'T'HHmmss'Z'").format(d);

    final uri = Uri.parse(
      'https://calendar.google.com/calendar/render?action=TEMPLATE'
      '&text=${Uri.encodeComponent(event.title)}'
      '&dates=${fmt(start)}/${fmt(end)}'
      '&details=${Uri.encodeComponent(event.description)}'
      '&location=${Uri.encodeComponent(event.location)}',
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open calendar'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _shareEvent(EventDetail event) async {
    HapticFeedback.selectionClick();
    final text =
        '${event.title}\n\n${event.description}\n\n📍 ${event.location}\n🗓️ ${DateFormat('EEE, dd MMM yyyy · hh:mm a').format(event.startAt)}\n\nShared from Conect';
    await Share.share(text, subject: event.title);
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(
        eventDetailProvider((id: widget.eventId, collegeId: widget.collegeId)));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Scaffold(
          appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.pop(),
            ),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      color: AppColors.danger, size: 42),
                  const SizedBox(height: 12),
                  Text('$e'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(eventDetailProvider(
                        (id: widget.eventId, collegeId: widget.collegeId))),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (event) => _buildContent(event),
      ),
    );
  }

  Widget _buildContent(EventDetail event) {
    return Stack(
      children: [
        _buildScrollView(event),
        if (!event.isPast) _buildBottomBar(event),
      ],
    );
  }

  Widget _buildScrollView(EventDetail event) {
    return CustomScrollView(
      slivers: [
        // Hero gradient header
        SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
          pinned: true,
          expandedHeight: 280,
          backgroundColor: AppColors.primary,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: GestureDetector(
              onTap: () => context.pop(),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back, color: Colors.white),
              ),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                onTap: () => _shareEvent(event),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.3),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.share_outlined,
                      color: Colors.white, size: 20),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                onTap: () => _addToCalendar(event),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.3),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.calendar_month_outlined,
                      color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 80, 24, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          event.category.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        event.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.verified_rounded,
                              color: Colors.white70, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            event.collegeName,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Content
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Date, time, location card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _infoRow(
                        Icons.calendar_today_rounded,
                        'Date',
                        DateFormat('EEEE, MMMM dd, yyyy').format(event.startAt),
                      ),
                      const Divider(height: 20),
                      _infoRow(
                        Icons.access_time_rounded,
                        'Time',
                        '${DateFormat('hh:mm a').format(event.startAt)} – ${DateFormat('hh:mm a').format(event.endAt)}',
                      ),
                      const Divider(height: 20),
                      _infoRow(
                        Icons.location_on_outlined,
                        'Location',
                        event.location,
                      ),
                      const Divider(height: 20),
                      _infoRow(
                        Icons.people_outline,
                        'Attending',
                        '${event.attendees} ${event.attendees == 1 ? 'person' : 'people'}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Description
                if (event.description.isNotEmpty) ...[
                  const Text(
                    'About this event',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    event.description,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                if (event.canManageRegistrations) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EventRegistrationsPage(
                            eventId: widget.eventId,
                            eventTitle: event.title,
                            collegeId: widget.collegeId,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.groups_outlined),
                      label: Text('View registrants (${event.attendees})'),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Attendees
                _buildAttendeesSection(),

                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(EventDetail event) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _addToCalendar(event),
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: const Text('Add to Calendar'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _rsvping ? null : _toggleRsvp,
                  icon: _rsvping
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(
                          event.rsvp
                              ? Icons.check_circle
                              : Icons.add_circle_outline,
                          size: 18,
                        ),
                  label: Text(
                    event.rsvp
                        ? 'Attending · ${event.attendees}'
                        : 'RSVP Now · ${event.attendees}',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    backgroundColor:
                        event.rsvp ? AppColors.success : AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.primary, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAttendeesSection() {
    final attendeesAsync = ref.watch(eventAttendeesProvider(
        (id: widget.eventId, collegeId: widget.collegeId)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Who\'s going',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        attendeesAsync.when(
          loading: () => const SizedBox(
            height: 60,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, __) => const Text('Failed to load attendees'),
          data: (attendees) {
            if (attendees.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Center(
                  child: Text(
                    'No RSVPs yet — be the first! 🎉',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: attendees.take(8).map((a) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: a.isMe
                          ? AppColors.primary.withOpacity(0.06)
                          : Colors.transparent,
                      border: const Border(
                        top: BorderSide(
                          color: AppColors.border,
                          width: 0.5,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.primary.withOpacity(0.15),
                          child: Text(
                            a.name.isNotEmpty ? a.name[0].toUpperCase() : '?',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.isMe ? '${a.name} (You)' : a.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: a.isMe
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: a.isMe
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                _roleLabel(a.role),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.check_circle,
                          color: AppColors.success,
                          size: 18,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  String _roleLabel(String role) => switch (role.toUpperCase()) {
        'TEACHER' => 'Teacher',
        'ADMIN' => 'Admin',
        'SUPER_ADMIN' => 'Super Admin',
        'PARENT' => 'Parent',
        'PUBLIC' => 'Guest',
        _ => 'Student',
      };
}
