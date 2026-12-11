import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

({String source, String id}) eventIdentity(String eventId) {
  final separator = eventId.indexOf(':');
  if (separator <= 0) return (source: 'SCHOOL', id: eventId);
  return (
    source: eventId.substring(0, separator).toUpperCase(),
    id: eventId.substring(separator + 1),
  );
}

String communityEventPath(String eventId) {
  final identity = eventIdentity(eventId);
  return '/community/events/${identity.source}/${Uri.encodeComponent(identity.id)}';
}

// ======================================================
// EVENT MODEL
// ======================================================

class EventModel {
  final String id;
  final String title;
  final String category;
  final String description;
  final String location;
  final DateTime startAt;
  final DateTime endAt;
  final int attendees;
  final bool rsvp;
  final bool isPast;
  final String schoolName;
  final String source;

  EventModel({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.location,
    required this.startAt,
    required this.endAt,
    required this.attendees,
    required this.rsvp,
    required this.isPast,
    this.schoolName = '',
    this.source = 'SCHOOL',
  });

  factory EventModel.fromJson(Map<String, dynamic> json) {
    return EventModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      startAt: json['startAt'] != null
          ? DateTime.parse(json['startAt'].toString())
          : DateTime.now(),
      endAt: json['endAt'] != null
          ? DateTime.parse(json['endAt'].toString())
          : DateTime.now(),
      attendees: (json['attendees'] as num?)?.toInt() ?? 0,
      rsvp: json['rsvp'] == true,
      isPast: json['isPast'] == true,
      schoolName:
          (json['schoolName'] ?? json['collegeName'] ?? json['institutionName'])
                  ?.toString() ??
              '',
      source: json['source']?.toString().toUpperCase() ?? 'SCHOOL',
    );
  }

  EventModel copyWith({
    bool? rsvp,
    int? attendees,
  }) {
    return EventModel(
      id: id,
      title: title,
      category: category,
      description: description,
      location: location,
      startAt: startAt,
      endAt: endAt,
      attendees: attendees ?? this.attendees,
      rsvp: rsvp ?? this.rsvp,
      isPast: isPast,
      schoolName: schoolName,
      source: source,
    );
  }
}

// ======================================================
// EVENTS NOTIFIER
// ======================================================

class EventsNotifier extends StateNotifier<AsyncValue<List<EventModel>>> {
  EventsNotifier() : super(const AsyncValue.loading()) {
    load();
  }

  String? _category;
  String? _source;

  // ----------------------------------------------------
  // LOAD EVENTS
  // ----------------------------------------------------

  Future<void> load({String? category, String? source}) async {
    _category = category;
    _source = source;

    if (state is! AsyncData) {
      state = const AsyncValue.loading();
    }

    try {
      final res = await DioClient.instance.client.get(
        '/community/events',
        queryParameters: {
          if (category != null && category != 'All') 'category': category,
          if (source != null && source != 'ALL') 'source': source,
        },
      );

      final raw = (res.data as List?) ?? [];

      final events = raw
          .map(
            (e) => EventModel.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList();

      state = AsyncValue.data(events);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  // ----------------------------------------------------
  // REGISTER FOR EVENT
  // Record RSVP through the shared endpoint so School and College members
  // can register for events across either institution.
  // ----------------------------------------------------

  Future<void> registerForEvent({required String eventId}) async {
    await DioClient.instance.client.post(
      '${communityEventPath(eventId)}/rsvp',
      data: {'on': true},
    );

    await load(category: _category, source: _source);
  }

  // ----------------------------------------------------
  // CANCEL EVENT REGISTRATION
  // DELETE /events/:id/register
  // ----------------------------------------------------

  Future<void> cancelRegistration(String eventId) async {
    await DioClient.instance.client.post(
      '${communityEventPath(eventId)}/rsvp',
      data: {'on': false},
    );

    await load(category: _category, source: _source);
  }

  // ----------------------------------------------------
  // REFRESH EVENTS
  // ----------------------------------------------------

  Future<void> refresh() {
    return load(category: _category, source: _source);
  }
}

// ======================================================
// EVENTS PROVIDER
// ======================================================

final eventsProvider =
    StateNotifierProvider<EventsNotifier, AsyncValue<List<EventModel>>>(
  (ref) => EventsNotifier(),
);

// ======================================================
// EVENT DETAIL MODEL
// ======================================================

class EventDetail {
  final String id;
  final String title;
  final String category;
  final String description;
  final String location;
  final DateTime startAt;
  final DateTime endAt;
  final int attendees;
  final bool rsvp;
  final bool isPast;
  final String schoolName;
  final bool canManageRegistrations;

  EventDetail({
    required this.id,
    required this.title,
    this.category = '',
    required this.description,
    required this.location,
    required this.startAt,
    required this.endAt,
    required this.attendees,
    required this.rsvp,
    required this.isPast,
    required this.schoolName,
    this.canManageRegistrations = false,
  });

  factory EventDetail.fromJson(Map<String, dynamic> json) {
    return EventDetail(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      startAt: json['startAt'] != null
          ? DateTime.parse(json['startAt'].toString())
          : DateTime.now(),
      endAt: json['endAt'] != null
          ? DateTime.parse(json['endAt'].toString())
          : DateTime.now(),
      attendees: (json['attendees'] as num?)?.toInt() ?? 0,
      rsvp: json['rsvp'] == true,
      isPast: json['isPast'] == true,
      schoolName:
          (json['schoolName'] ?? json['collegeName'] ?? json['institutionName'])
                  ?.toString() ??
              '',
      canManageRegistrations: json['canManageRegistrations'] == true,
    );
  }
}

// ======================================================
// ATTENDEE MODEL
// ======================================================

class AttendeeEntry {
  final String userId;
  final String name;
  final String? avatarUrl;
  final String role;
  final bool isMe;

  AttendeeEntry({
    required this.userId,
    required this.name,
    this.avatarUrl,
    required this.role,
    required this.isMe,
  });

  factory AttendeeEntry.fromJson(Map<String, dynamic> json) {
    return AttendeeEntry(
      userId: json['userId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString(),
      role: json['role']?.toString() ?? 'STUDENT',
      isMe: json['isMe'] == true,
    );
  }
}

// ======================================================
// EVENT DETAIL PROVIDER
// ======================================================

final eventDetailProvider =
    FutureProvider.autoDispose.family<EventDetail, String>(
  (ref, id) async {
    final res = await DioClient.instance.client.get(
      communityEventPath(id),
    );

    return EventDetail.fromJson(
      res.data as Map<String, dynamic>,
    );
  },
);

// ======================================================
// EVENT ATTENDEES PROVIDER
// ======================================================

final eventAttendeesProvider =
    FutureProvider.autoDispose.family<List<AttendeeEntry>, String>(
  (ref, id) async {
    final res = await DioClient.instance.client.get(
      '${communityEventPath(id)}/attendees',
    );

    final raw = (res.data as List?) ?? [];

    return raw
        .map(
          (e) => AttendeeEntry.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList();
  },
);
