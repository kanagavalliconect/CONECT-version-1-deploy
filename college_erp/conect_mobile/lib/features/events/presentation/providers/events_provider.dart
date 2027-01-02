import 'package:dio/dio.dart' show Options;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/community_client.dart';

String _eventPath(String eventId, [String suffix = '']) {
  final separator = eventId.indexOf(':');
  final source = separator < 0 ? 'COLLEGE' : eventId.substring(0, separator);
  final id = separator < 0 ? eventId : eventId.substring(separator + 1);
  return '/community/events/${Uri.encodeComponent(source)}/${Uri.encodeComponent(id)}$suffix';
}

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
  final String collegeName;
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
    this.collegeName = '',
    this.source = 'COLLEGE',
  });

  factory EventModel.fromJson(Map<String, dynamic> json) => EventModel(
        id: _tagEventId(json['id']?.toString() ?? '',
            json['source']?.toString().toUpperCase() ?? 'COLLEGE'),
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
        collegeName: (json['collegeName'] ??
                    json['schoolName'] ??
                    json['institutionName'])
                ?.toString() ??
            '',
        source: json['source']?.toString().toUpperCase() ?? 'COLLEGE',
      );

  static String _tagEventId(String id, String source) =>
      id.contains(':') ? id : '$source:$id';

  EventModel copyWith({bool? rsvp, int? attendees}) {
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
      collegeName: collegeName,
      source: source,
    );
  }
}

class EventsNotifier extends StateNotifier<AsyncValue<List<EventModel>>> {
  EventsNotifier(this.collegeId) : super(const AsyncValue.loading()) {
    load();
  }

  /// College whose events to load (null = resolve from the auth token).
  final String? collegeId;

  String? _category;

  Future<void> load({String? category}) async {
    _category = category;
    if (state is! AsyncData) state = const AsyncValue.loading();
    try {
      final query = {
        if (category != null && category != 'All') 'category': category,
      };
      final results = await Future.wait<List<EventModel>?>([
        () async {
          try {
            final res = await DioClient.instance.client.get(
              '/events',
              queryParameters: query,
            );
            return ((res.data as List?) ?? []).map((entry) {
              final json = Map<String, dynamic>.from(entry as Map);
              json['source'] = 'COLLEGE';
              return EventModel.fromJson(json);
            }).toList();
          } catch (_) {
            return null;
          }
        }(),
        () async {
          try {
            final res = await CommunityClient.instance.client.get(
              '/community/events',
              queryParameters: {...query, 'source': 'SCHOOL'},
              options: Options(extra: {'skipCollegeFallback': true}),
            );
            return ((res.data as List?) ?? []).map((entry) {
              final json = Map<String, dynamic>.from(entry as Map);
              json['source'] = 'SCHOOL';
              return EventModel.fromJson(json);
            }).toList();
          } catch (_) {
            return null;
          }
        }(),
      ]);
      if (results.every((result) => result == null)) {
        throw StateError('Could not load events from either institution.');
      }
      final events = <EventModel>[
        ...(results[0] ?? const <EventModel>[]),
        ...(results[1] ?? const <EventModel>[]),
      ]
        ..sort((a, b) => a.startAt.compareTo(b.startAt));
      state = AsyncValue.data(events);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> toggleRsvp(String eventId) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final idx = current.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;

    final original = current[idx];

    // Optimistic update
    final optimistic = original.copyWith(
      rsvp: !original.rsvp,
      attendees: original.rsvp
          ? (original.attendees - 1).clamp(0, 99999)
          : original.attendees + 1,
    );
    final list = [...current]..[idx] = optimistic;
    state = AsyncValue.data(list);

    try {
      final res = await CommunityClient.instance.client.post(
        _eventPath(eventId, '/rsvp'),
        data: {'on': !original.rsvp},
      );
      final data = res.data as Map<String, dynamic>;
      final confirmed = data['rsvp'] == true;
      final attendees =
          (data['attendees'] as num?)?.toInt() ?? optimistic.attendees;

      // Sync with backend truth
      final synced = original.copyWith(
        rsvp: confirmed,
        attendees: attendees,
      );
      final syncedList = [...current]..[idx] = synced;
      state = AsyncValue.data(syncedList);
    } catch (_) {
      // Rollback
      final rollback = [...current]..[idx] = original;
      state = AsyncValue.data(rollback);
      rethrow;
    }
  }

  Future<void> refresh() => load(category: _category);
}

final eventsProvider = StateNotifierProvider.autoDispose
    .family<EventsNotifier, AsyncValue<List<EventModel>>, String?>(
        (ref, collegeId) {
  return EventsNotifier(collegeId);
});

// ─── EVENT DETAIL ───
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
  final String collegeName;
  final bool canManageRegistrations;

  EventDetail({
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
    required this.collegeName,
    this.canManageRegistrations = false,
  });

  factory EventDetail.fromJson(Map<String, dynamic> json) => EventDetail(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        category: json['category']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        location: json['location']?.toString() ?? '',
        startAt: DateTime.parse(json['startAt'].toString()),
        endAt: DateTime.parse(json['endAt'].toString()),
        attendees: (json['attendees'] as num?)?.toInt() ?? 0,
        rsvp: json['rsvp'] == true,
        isPast: json['isPast'] == true,
        canManageRegistrations: json['canManageRegistrations'] == true,
        collegeName: (json['collegeName'] ??
                    json['schoolName'] ??
                    json['institutionName'])
                ?.toString() ??
            '',
      );
}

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

  factory AttendeeEntry.fromJson(Map<String, dynamic> json) => AttendeeEntry(
        userId: json['userId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        avatarUrl: json['avatarUrl']?.toString(),
        role: json['role']?.toString() ?? 'STUDENT',
        isMe: json['isMe'] == true,
      );
}

final eventDetailProvider = FutureProvider.autoDispose
    .family<EventDetail, ({String id, String? collegeId})>((ref, arg) async {
  final res = await CommunityClient.instance.client.get(_eventPath(arg.id));
  return EventDetail.fromJson(res.data as Map<String, dynamic>);
});

final eventAttendeesProvider = FutureProvider.autoDispose
    .family<List<AttendeeEntry>, ({String id, String? collegeId})>(
        (ref, arg) async {
  final res = await CommunityClient.instance.client.get(_eventPath(arg.id, '/attendees'));
  final raw = (res.data as List?) ?? [];
  return raw
      .map((e) => AttendeeEntry.fromJson(e as Map<String, dynamic>))
      .toList();
});
