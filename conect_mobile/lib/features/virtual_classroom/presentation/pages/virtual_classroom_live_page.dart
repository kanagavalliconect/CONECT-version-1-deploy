import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/virtual_classroom_repository.dart';
import '../providers/virtual_classroom_provider.dart';

const _navy = Color(0xFF0F172A);
const _canvas = Color(0xFFF5F7FB);
const _blue = Color(0xFF2563EB);
const _red = Color(0xFFDC2626);

class VirtualClassroomLivePage extends ConsumerStatefulWidget {
  const VirtualClassroomLivePage({super.key, required this.session});
  final Map<String, dynamic> session;

  @override
  ConsumerState<VirtualClassroomLivePage> createState() =>
      _VirtualClassroomLivePageState();
}

class _VirtualClassroomLivePageState
    extends ConsumerState<VirtualClassroomLivePage> {
  late final Room _room;
  EventsListener<RoomEvent>? _listener;
  Timer? _clock;
  Timer? _chatRefresh;
  DateTime _joinedAt = DateTime.now();
  bool _connecting = true;
  bool _connected = false;
  bool _micOn = false;
  bool _cameraOn = false;
  bool _reconnecting = false;
  bool _busy = false;
  bool _ending = false;
  bool _loadingPanels = false;
  String? _error;
  String? _connectionFailure;
  String _elapsed = '00:00';
  List<Map<String, dynamic>> _messages = const [];
  List<Map<String, dynamic>> _resources = const [];
  List<Map<String, dynamic>> _polls = const [];
  List<Map<String, dynamic>> _attendance = const [];
  List<Map<String, dynamic>> _waiting = const [];
  final _messageController = TextEditingController();
  final _messageScroll = ScrollController();

  String get _role =>
      widget.session['role']?.toString().toUpperCase() ?? 'STUDENT';
  bool get _manager =>
      _role == 'TEACHER' || _role == 'ADMIN' || _role == 'SUPER_ADMIN';
  String get _id => widget.session['classroomId']?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _room = Room(
        roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true));
    _room.addListener(_onRoomChanged);
    _listener = _room.createListener()
      ..on<RoomDisconnectedEvent>((event) {
        if (mounted && !_ending)
          setState(() {
            _connected = false;
            final reason = event.reason?.toString();
            final details = _connectionFailure;
            _error = details != null
                ? 'LiveKit rejected the connection: $details'
                : reason == null
                    ? 'The class connection ended. Check your network and try again.'
                    : 'The class connection ended ($reason). Check your network and try again.';
          });
      })
      ..on<RoomReconnectingEvent>((_) {
        if (mounted) setState(() => _reconnecting = true);
      })
      ..on<RoomReconnectedEvent>((_) {
        if (mounted) setState(() => _reconnecting = false);
      })
      ..on<ParticipantConnectedEvent>((_) => _onRoomChanged())
      ..on<ParticipantDisconnectedEvent>((_) => _onRoomChanged())
      ..on<TrackSubscribedEvent>((_) => _onRoomChanged())
      ..on<TrackUnsubscribedEvent>((_) => _onRoomChanged());
    unawaited(_connect());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_connected) return;
      final seconds = DateTime.now().difference(_joinedAt).inSeconds;
      setState(() => _elapsed =
          '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}');
    });
    _chatRefresh =
        Timer.periodic(const Duration(seconds: 5), (_) => _loadPanels());
    unawaited(_loadPanels());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _chatRefresh?.cancel();
    _listener?.dispose();
    _room.removeListener(_onRoomChanged);
    unawaited(_room.disconnect());
    _messageController.dispose();
    _messageScroll.dispose();
    if (!_ending && _id.isNotEmpty) {
      unawaited(ref
          .read(virtualClassroomRepositoryProvider)
          .leave(_id)
          .catchError((_) {}));
    }
    super.dispose();
  }

  Future<void> _connect() async {
    final url = widget.session['url']?.toString() ?? '';
    final token = widget.session['token']?.toString() ?? '';
    if (mounted) {
      setState(() {
        _connecting = true;
        _connected = false;
        _error = null;
        _connectionFailure = null;
      });
    }
    if (url.isEmpty || token.isEmpty) {
      setState(() {
        _connecting = false;
        _error =
            'The secure meeting token is missing. Return to the class list and try again.';
      });
      return;
    }
    try {
      await _room.connect(url, token);
      if (!mounted) return;
      setState(() {
        _connected = true;
        _connecting = false;
        _joinedAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;
      _connectionFailure = error.toString();
      setState(() {
        _connecting = false;
        _error =
            'Could not connect to the live class. Check the network and meeting service, then retry.\n$error';
      });
    }
  }

  void _onRoomChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPanels() async {
    if (_id.isEmpty || !_connected || _loadingPanels) return;
    _loadingPanels = true;
    final repository = ref.read(virtualClassroomRepositoryProvider);
    try {
      final results = await Future.wait([
        repository.messages(_id),
        repository.resources(_id),
        repository.polls(_id)
      ]);
      final managementData = _manager
          ? await Future.wait([
              repository.attendance(_id),
              repository.waitingRoom(_id),
            ])
          : <List<Map<String, dynamic>>>[];
      final waiting = _manager ? managementData[1] : const <Map<String, dynamic>>[];
      final newRequests = waiting.where((request) => !_waiting.any(
          (existing) => existing['userId'] == request['userId']));
      if (mounted) {
        setState(() {
          _messages = results[0];
          _resources = results[1];
          _polls = results[2];
          _attendance = _manager ? managementData[0] : const [];
          _waiting = waiting;
        });
        for (final request in newRequests) {
          final user = request['user'] is Map
              ? Map<String, dynamic>.from(request['user'] as Map)
              : const <String, dynamic>{};
          _show('${user['name'] ?? 'A student'} is waiting to join the class.');
        }
      }
    } catch (_) {
      // Keep the previous panel state when a poll fails; the next refresh retries.
    } finally {
      _loadingPanels = false;
    }
  }

  Future<void> _toggleMic() async {
    try {
      final next = !_micOn;
      await _room.localParticipant?.setMicrophoneEnabled(next);
      if (mounted) setState(() => _micOn = next);
    } catch (_) {
      _show('Microphone permission is unavailable. Check your device settings.',
          error: true);
    }
  }

  Future<void> _toggleCamera() async {
    try {
      final next = !_cameraOn;
      await _room.localParticipant?.setCameraEnabled(next);
      if (mounted) setState(() => _cameraOn = next);
    } catch (_) {
      _show('Camera permission is unavailable. Check your device settings.',
          error: true);
    }
  }

  Future<void> _raiseHand() async {
    try {
      final identity = _room.localParticipant?.identity ?? 'student';
      await _room.localParticipant?.publishData(
        utf8.encode(jsonEncode({
          'type': 'raise_hand',
          'identity': identity,
          'at': DateTime.now().toUtc().toIso8601String()
        })),
        reliable: true,
        topic: 'classroom.hand',
      );
      _show('Your raised hand was sent to the class.');
    } catch (_) {
      _show('Could not raise your hand. Try again.', error: true);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    try {
      await ref.read(virtualClassroomRepositoryProvider).sendMessage(_id, text);
      _messageController.clear();
      await _loadPanels();
    } catch (_) {
      _show('Message could not be sent.', error: true);
    }
  }

  Future<void> _leave({bool endForAll = false}) async {
    if (_ending) return;
    setState(() => _ending = true);
    try {
      final repository = ref.read(virtualClassroomRepositoryProvider);
      if (endForAll && _manager) {
        await repository.end(_id);
      } else {
        await repository.leave(_id);
      }
      await _room.disconnect();
      if (mounted) {
        ref.invalidate(virtualClassroomDashboardProvider);
        context.go('/virtual-classroom');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _ending = false);
        _show('Could not finish the class action. Try again.', error: true);
      }
    }
  }

  void _show(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: error ? _red : _navy,
        behavior: SnackBarBehavior.floating));
  }

  List<Widget> _videoTiles() {
    final people = <dynamic>[];
    final local = _room.localParticipant;
    if (local != null) people.add(local);
    people.addAll(_room.remoteParticipants.values);
    if (people.isEmpty) return const [];
    return people.map((person) {
      VideoTrack? video;
      try {
        final dynamic publications = person.videoTrackPublications;
        for (final dynamic publication in publications) {
          final dynamic track = publication.track;
          if (track is VideoTrack && track.isActive) {
            video = track;
            break;
          }
        }
      } catch (_) {}
      final String name = person.name.toString().isNotEmpty
          ? person.name.toString()
          : person.identity.toString();
      final bool muted = person.isMuted;
      return Container(
        decoration: BoxDecoration(
            color: const Color(0xFF18243A),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: person == local
                    ? const Color(0xFF60A5FA)
                    : const Color(0xFF334155),
                width: person == local ? 2 : 1)),
        clipBehavior: Clip.antiAlias,
        child: Stack(fit: StackFit.expand, children: [
          if (video != null)
            VideoTrackRenderer(video!, fit: VideoViewFit.cover)
          else
            Center(
                child: CircleAvatar(
                    radius: 30,
                    backgroundColor: const Color(0xFF334155),
                    child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700)))),
          Positioned(
              left: 10,
              bottom: 10,
              right: 10,
              child: Row(children: [
                Expanded(
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 8)
                            ]))),
                Icon(muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    color: muted ? const Color(0xFFFCA5A5) : Colors.white,
                    size: 17)
              ])),
        ]),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.session['title']?.toString() ?? 'Live class';
    final subtitle =
        '${widget.session['subjectName'] ?? 'Subject'} · ${widget.session['className'] ?? 'Class'}';
    final videos = _videoTiles();
    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        titleSpacing: 14,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text(subtitle,
              style: const TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)))
        ]),
        actions: [
          Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                  color: _reconnecting
                      ? const Color(0xFF92400E)
                      : _connected
                          ? const Color(0xFF14532D)
                          : const Color(0xFF7F1D1D),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                        color: _connected
                            ? const Color(0xFF4ADE80)
                            : const Color(0xFFFCA5A5),
                        shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(
                    _reconnecting
                        ? 'RECONNECTING'
                        : _connected
                            ? _elapsed
                            : 'OFFLINE',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700))
              ]))
        ],
      ),
      body: _connecting
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              CircularProgressIndicator(color: _navy),
              SizedBox(height: 14),
              Text('Connecting to your class…',
                  style: TextStyle(color: Color(0xFF64748B)))
            ]))
          : _error != null
              ? Center(
                  child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.cloud_off_rounded,
                            color: Color(0xFF64748B), size: 44),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: _connect,
                              child: const Text('Try again'),
                            ),
                            FilledButton(
                              onPressed: () => context.go('/virtual-classroom'),
                              style: FilledButton.styleFrom(backgroundColor: _navy),
                              child: const Text('Back to classes'),
                            ),
                          ],
                        )
                      ])))
              : Column(children: [
                  Expanded(child: LayoutBuilder(builder: (context, box) {
                    final columns = box.maxWidth > 800
                        ? 3
                        : box.maxWidth > 480
                            ? 2
                            : 1;
                    return GridView.count(
                        padding: const EdgeInsets.all(14),
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: columns == 1 ? 1.36 : 1.25,
                        children: videos.isEmpty
                            ? [
                                Container(
                                    decoration: BoxDecoration(
                                        color: const Color(0xFF18243A),
                                        borderRadius:
                                            BorderRadius.circular(18)),
                                    child: const Center(
                                        child: Text(
                                            'Waiting for participants to join',
                                            style: TextStyle(
                                                color: Colors.white70))))
                              ]
                            : videos);
                  })),
                  Container(
                    padding: EdgeInsets.fromLTRB(
                        10, 9, 10, MediaQuery.paddingOf(context).bottom + 8),
                    decoration: const BoxDecoration(color: _navy, boxShadow: [
                      BoxShadow(
                          color: Color(0x22000000),
                          blurRadius: 14,
                          offset: Offset(0, -3))
                    ]),
                    child: SafeArea(
                        top: false,
                        child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 5,
                            runSpacing: 7,
                            children: [
                              _Control(
                                  icon: _micOn
                                      ? Icons.mic_rounded
                                      : Icons.mic_off_rounded,
                                  label: _micOn ? 'Mute' : 'Unmute',
                                  active: _micOn,
                                  onTap: _toggleMic),
                              _Control(
                                  icon: _cameraOn
                                      ? Icons.videocam_rounded
                                      : Icons.videocam_off_rounded,
                                  label: _cameraOn ? 'Camera on' : 'Camera',
                                  active: _cameraOn,
                                  onTap: _toggleCamera),
                              if (_role == 'STUDENT')
                                _Control(
                                    icon: Icons.front_hand_rounded,
                                    label: 'Raise hand',
                                    onTap: _raiseHand),
                              _Control(
                                  icon: Icons.people_alt_outlined,
                                  label:
                                      'People ${_room.remoteParticipants.length + 1}',
                                  onTap: () => _openPanel('participants')),
                              if (_manager)
                                _Control(
                                    icon: Icons.meeting_room_outlined,
                                    label: 'Waiting ${_waiting.length}',
                                    active: _waiting.isNotEmpty,
                                    onTap: () => _openPanel('waiting')),
                              if (_manager)
                                _Control(
                                    icon: Icons.fact_check_outlined,
                                    label: 'Attendance',
                                    onTap: () => _openPanel('attendance')),
                              if (_role != 'PARENT')
                                _Control(
                                    icon: Icons.chat_bubble_outline_rounded,
                                    label: 'Chat',
                                    onTap: () => _openPanel('chat')),
                              _Control(
                                  icon: Icons.menu_book_rounded,
                                  label: 'Materials',
                                  onTap: () => _openPanel('resources')),
                              _Control(
                                  icon: Icons.poll_outlined,
                                  label: 'Polls',
                                  onTap: () => _openPanel('polls')),
                              if (_manager)
                                _Control(
                                    icon: Icons.call_end_rounded,
                                    label: 'End for all',
                                    danger: true,
                                    onTap: () => _confirmEnd()),
                              _Control(
                                  icon: Icons.logout_rounded,
                                  label: 'Leave',
                                  danger: true,
                                  onTap: () => _leave()),
                            ])),
                  ),
                ]),
    );
  }

  Future<void> _confirmEnd() async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('End class for everyone?'),
                content: const Text(
                    'All participants will be disconnected and the class will be marked completed.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(backgroundColor: _red),
                      child: const Text('End class'))
                ]));
    if (confirm == true) await _leave(endForAll: true);
  }

  Future<void> _openPanel(String tab) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(builder: (context, update) {
        final isChat = tab == 'chat';
        return SafeArea(
            child: Container(
                height: MediaQuery.sizeOf(context).height * .72,
                decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(22))),
                child: Column(children: [
                  const SizedBox(height: 12),
                  Row(children: [
                    const SizedBox(width: 18),
                    Expanded(
                        child: Text(
                            {
                              'participants': 'Participants',
                              'waiting': 'Waiting room',
                              'attendance': 'Class attendance',
                              'chat': 'Class chat',
                              'resources': 'Study materials',
                              'polls': 'Live polls'
                            }[tab]!,
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF172033)))),
                    if (_manager && tab == 'resources')
                      IconButton(
                          tooltip: 'Share material link',
                          onPressed: _createResource,
                          icon:
                              const Icon(Icons.add_link_rounded, color: _blue)),
                    if (_manager && tab == 'polls')
                      IconButton(
                          tooltip: 'Create a poll',
                          onPressed: _createPoll,
                          icon: const Icon(Icons.add_rounded, color: _blue)),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded)),
                    const SizedBox(width: 6)
                  ]),
                  const Divider(height: 1),
                  Expanded(
                      child: tab == 'participants'
                          ? _participantsView()
                          : tab == 'waiting'
                              ? _waitingRoomView()
                              : tab == 'attendance'
                              ? _attendanceView()
                              : tab == 'chat'
                                  ? _chatView()
                                  : tab == 'resources'
                                      ? _resourcesView()
                                      : _pollsView()),
                  if (isChat && _role != 'PARENT')
                    Padding(
                        padding: EdgeInsets.fromLTRB(14, 8, 14,
                            MediaQuery.viewInsetsOf(context).bottom + 12),
                        child: Row(children: [
                          Expanded(
                              child: TextField(
                                  controller: _messageController,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => _sendMessage(),
                                  decoration: InputDecoration(
                                      hintText: 'Message your class',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(15))))),
                          const SizedBox(width: 8),
                          IconButton.filled(
                              onPressed: _sendMessage,
                              style: IconButton.styleFrom(
                                  backgroundColor: _navy,
                                  foregroundColor: Colors.white),
                              icon: const Icon(Icons.send_rounded))
                        ])),
                ])));
      }),
    );
  }

  Widget _participantsView() {
    final peers = _room.remoteParticipants.values.toList();
    return ListView(children: [
      ListTile(
          leading: const CircleAvatar(
              backgroundColor: Color(0xFFEAF1FF),
              child: Icon(Icons.person_rounded, color: _blue)),
          title: Text(_room.localParticipant?.name ?? 'You'),
          subtitle: const Text('You'),
          trailing: Icon(_micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
              color: _micOn ? _blue : _red)),
      ...peers.map((person) => ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
          title: Text(person.name.isEmpty ? person.identity : person.name),
          subtitle: Text(person.metadata?.isNotEmpty == true
              ? person.metadata!
              : 'In this class'),
          trailing: Icon(
              person.isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
              color: person.isMuted ? _red : _blue))),
      if (_manager)
        Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
                '${peers.length} participants connected. ${_waiting.length} student${_waiting.length == 1 ? '' : 's'} waiting for admission.',
                style:
                    const TextStyle(color: Color(0xFF64748B), fontSize: 12))),
    ]);
  }

  Widget _waitingRoomView() => _waiting.isEmpty
      ? const Center(
          child: Text('No students are waiting to join.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B))))
      : ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: _waiting.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final row = _waiting[index];
            final user = row['user'] is Map
                ? Map<String, dynamic>.from(row['user'] as Map)
                : const <String, dynamic>{};
            final profile = user['studentProfile'] is Map
                ? Map<String, dynamic>.from(user['studentProfile'] as Map)
                : const <String, dynamic>{};
            final name = user['name']?.toString() ?? 'Student';
            return ListTile(
              leading: CircleAvatar(
                  backgroundColor: const Color(0xFFEAF1FF),
                  child: Text(
                      name.isEmpty ? 'S' : name[0].toUpperCase(),
                      style: const TextStyle(
                          color: _blue, fontWeight: FontWeight.w700))),
              title: Text(name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(profile['rollNo'] == null
                  ? 'Waiting to join the class'
                  : 'Roll ${profile['rollNo']}'),
              trailing: FilledButton(
                onPressed: () async {
                  final userId = user['id']?.toString();
                  if (userId == null || userId.isEmpty) return;
                  try {
                    await ref
                        .read(virtualClassroomRepositoryProvider)
                        .admit(_id, userId);
                    await _loadPanels();
                    if (mounted) _show('$name admitted to class.');
                  } catch (error) {
                    if (mounted) {
                      _show('Could not admit $name: $error', error: true);
                    }
                  }
                },
                style: FilledButton.styleFrom(
                    backgroundColor: _navy, foregroundColor: Colors.white),
                child: const Text('Admit'),
              ),
            );
          },
        );

  Widget _attendanceView() => _attendance.isEmpty
      ? const Center(
          child: Text('Attendance will appear as students join the class.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B))))
      : ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: _attendance.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final row = _attendance[index];
            final user = row['user'] is Map
                ? Map<String, dynamic>.from(row['user'] as Map)
                : const <String, dynamic>{};
            final profile = user['studentProfile'] is Map
                ? Map<String, dynamic>.from(user['studentProfile'] as Map)
                : const <String, dynamic>{};
            final status = row['status']?.toString() ?? 'UNKNOWN';
            final minutes = row['totalSeconds'] is num
                ? (row['totalSeconds'] as num).toInt() ~/ 60
                : 0;
            return ListTile(
              leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEAF1FF),
                  child: Icon(Icons.person_rounded, color: _blue)),
              title: Text(user['name']?.toString() ?? 'Student',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                if (profile['rollNo'] != null) 'Roll ${profile['rollNo']}',
                if (minutes > 0) '$minutes min attended',
              ].join(' · ')),
              trailing: Text(status.replaceAll('_', ' '),
                  style: TextStyle(
                      color: status == 'JOINED'
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            );
          },
        );

  Widget _chatView() => _messages.isEmpty
      ? const Center(
          child: Text('No messages yet. Start the class conversation.',
              style: TextStyle(color: Color(0xFF64748B))))
      : ListView.builder(
          controller: _messageScroll,
          padding: const EdgeInsets.all(14),
          itemCount: _messages.length,
          itemBuilder: (context, index) {
            final row = _messages[index];
            final user = row['user'] is Map
                ? Map<String, dynamic>.from(row['user'] as Map)
                : const <String, dynamic>{};
            return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(maxWidth: 460),
                        decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(user['name']?.toString() ?? 'Class member',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: _blue,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Text(row['content']?.toString() ?? '')
                            ]))));
          });

  Widget _resourcesView() => _resources.isEmpty
      ? const Center(
          child: Text('Your teacher has not shared materials yet.',
              style: TextStyle(color: Color(0xFF64748B))))
      : ListView(
          children: _resources
              .map((row) => ListTile(
                  leading: const Icon(Icons.insert_drive_file_outlined,
                      color: _blue),
                  title: Text(row['title']?.toString() ?? 'Learning material'),
                  subtitle: Text(row['fileName']?.toString() ?? '',
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () async {
                    final uri = Uri.tryParse(row['fileUrl']?.toString() ?? '');
                    if (uri == null || uri.scheme != 'https') {
                      _show('This material link is invalid.', error: true);
                      return;
                    }
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }))
              .toList());

  Widget _pollsView() => _polls.isEmpty
      ? const Center(
          child: Text('There are no live polls right now.',
              style: TextStyle(color: Color(0xFF64748B))))
      : ListView(
          padding: const EdgeInsets.all(14),
          children: _polls.map((row) {
            final options = row['options'] is List
                ? (row['options'] as List)
                    .map((item) => item.toString())
                    .toList()
                : <String>[];
            final pollId = row['id']?.toString() ?? '';
            final open = row['isActive'] == true;
            return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE2E8F0))),
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(row['question']?.toString() ?? 'Question',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          ...options.map((option) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(option),
                              trailing: open && _role == 'STUDENT'
                                  ? const Icon(Icons.chevron_right_rounded)
                                  : null,
                              onTap: open && _role == 'STUDENT'
                                  ? () async {
                                      try {
                                        await ref
                                            .read(
                                                virtualClassroomRepositoryProvider)
                                            .answerPoll(_id, pollId, option);
                                        _show('Your answer was submitted.');
                                        await _loadPanels();
                                      } catch (_) {
                                        _show('Could not submit your answer.',
                                            error: true);
                                      }
                                    }
                                  : null)),
                          if (_manager && open)
                            Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                    onPressed: () async {
                                      await ref
                                          .read(
                                              virtualClassroomRepositoryProvider)
                                          .closePoll(_id, pollId);
                                      await _loadPanels();
                                    },
                                    child: const Text('Close poll')))
                        ])));
          }).toList());

  Future<void> _createResource() async {
    final title = TextEditingController();
    final fileName = TextEditingController();
    final link = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Share study material'),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: title,
                    decoration:
                        const InputDecoration(labelText: 'Display title')),
                TextField(
                    controller: fileName,
                    decoration: const InputDecoration(labelText: 'File name')),
                TextField(
                    controller: link,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'HTTPS link')),
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Share'))
              ],
            ));
    if (ok == true) {
      try {
        await ref.read(virtualClassroomRepositoryProvider).addResource(_id,
            title: title.text.trim(),
            fileName: fileName.text.trim(),
            fileUrl: link.text.trim());
        await _loadPanels();
        _show('Study material shared with the class.');
      } catch (_) {
        _show('Could not share this material. Enter a valid HTTPS link.',
            error: true);
      }
    }
    title.dispose();
    fileName.dispose();
    link.dispose();
  }

  Future<void> _createPoll() async {
    final question = TextEditingController();
    final options = List.generate(4, (_) => TextEditingController());
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Create a class poll'),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: question,
                    decoration: const InputDecoration(labelText: 'Question')),
                for (var i = 0; i < options.length; i++)
                  TextField(
                      controller: options[i],
                      decoration:
                          InputDecoration(labelText: 'Option ${i + 1}')),
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Start poll'))
              ],
            ));
    if (ok == true) {
      try {
        await ref.read(virtualClassroomRepositoryProvider).createPoll(
            _id,
            question.text.trim(),
            options
                .map((item) => item.text.trim())
                .where((item) => item.isNotEmpty)
                .toList());
        await _loadPanels();
        _show('Poll is live for students.');
      } catch (_) {
        _show('A poll needs a question and at least two options.', error: true);
      }
    }
    question.dispose();
    for (final item in options) {
      item.dispose();
    }
  }
}

class _Control extends StatelessWidget {
  const _Control(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.active = false,
      this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool danger;
  @override
  Widget build(BuildContext context) => Tooltip(
      message: label,
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
              width: 70,
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(
                  color: danger
                      ? _red
                      : active
                          ? const Color(0xFF334155)
                          : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(13)),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(height: 3),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w600))
                  ]))));
}
