import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/hostel_models.dart';
import '../../data/hostel_repository.dart';

final hostelRepositoryProvider = Provider<HostelRepository>((ref) {
  return HostelRepository();
});

// ── Hostels ──
final hostelsProvider = StateNotifierProvider<HostelsNotifier, AsyncValue<List<Hostel>>>(
  (ref) => HostelsNotifier(ref.read(hostelRepositoryProvider)),
);

class HostelsNotifier extends StateNotifier<AsyncValue<List<Hostel>>> {
  final HostelRepository _repo;
  HostelsNotifier(this._repo) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load({String? overrideCollegeId, String? type}) async {
    state = const AsyncValue.loading();
    try {
      final hostels = await _repo.listHostels(
        overrideCollegeId: overrideCollegeId,
        type: type,
      );
      state = AsyncValue.data(hostels);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> create({
    required String name,
    required String type,
    required String address,
    String? wardenName,
    String? contactNo,
    String? overrideCollegeId,
  }) async {
    try {
      await _repo.createHostel(
        name: name,
        type: type,
        address: address,
        wardenName: wardenName,
        contactNo: contactNo,
        overrideCollegeId: overrideCollegeId,
      );
      await load(overrideCollegeId: overrideCollegeId, type: type);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> delete(String id, {String? overrideCollegeId}) async {
    try {
      await _repo.deleteHostel(id, overrideCollegeId: overrideCollegeId);
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── Rooms ──
final hostelRoomsProvider = StateNotifierProvider.family<
  HostelRoomsNotifier,
  AsyncValue<List<HostelRoom>>,
  String
>((ref, hostelId) => HostelRoomsNotifier(ref.read(hostelRepositoryProvider), hostelId));

class HostelRoomsNotifier extends StateNotifier<AsyncValue<List<HostelRoom>>> {
  final HostelRepository _repo;
  final String _hostelId;
  HostelRoomsNotifier(this._repo, this._hostelId) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load({String? overrideCollegeId, String? status}) async {
    state = const AsyncValue.loading();
    try {
      final rooms = await _repo.listRooms(_hostelId,
        overrideCollegeId: overrideCollegeId,
        status: status,
      );
      state = AsyncValue.data(rooms);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> create({
    required String roomNumber,
    required int floor,
    required int capacity,
    String? status,
    String? overrideCollegeId,
  }) async {
    try {
      await _repo.createRoom(_hostelId,
        roomNumber: roomNumber,
        floor: floor,
        capacity: capacity,
        status: status,
        overrideCollegeId: overrideCollegeId,
      );
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── Beds ──
final hostelBedsProvider = StateNotifierProvider.family<
  HostelBedsNotifier,
  AsyncValue<List<HostelBed>>,
  String
>((ref, roomId) => HostelBedsNotifier(ref.read(hostelRepositoryProvider), roomId));

class HostelBedsNotifier extends StateNotifier<AsyncValue<List<HostelBed>>> {
  final HostelRepository _repo;
  final String _roomId;
  HostelBedsNotifier(this._repo, this._roomId) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load({String? overrideCollegeId}) async {
    state = const AsyncValue.loading();
    try {
      final beds = await _repo.listBeds(_roomId, overrideCollegeId: overrideCollegeId);
      state = AsyncValue.data(beds);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> create({
    required String bedNumber,
    String? overrideCollegeId,
  }) async {
    try {
      await _repo.createBed(_roomId, bedNumber: bedNumber, overrideCollegeId: overrideCollegeId);
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── Allotments ──
final hostelAllotmentsProvider = StateNotifierProvider<HostelAllotmentsNotifier, AsyncValue<List<HostelAllotment>>>(
  (ref) => HostelAllotmentsNotifier(ref.read(hostelRepositoryProvider)),
);

class HostelAllotmentsNotifier extends StateNotifier<AsyncValue<List<HostelAllotment>>> {
  final HostelRepository _repo;
  HostelAllotmentsNotifier(this._repo) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load({String? overrideCollegeId, String? status}) async {
    state = const AsyncValue.loading();
    try {
      final allotments = await _repo.listAllotments(
        overrideCollegeId: overrideCollegeId,
        status: status,
      );
      state = AsyncValue.data(allotments);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> allot({
    required String studentId,
    required String hostelId,
    required String roomId,
    required String bedId,
    required String allotmentDate,
    String? overrideCollegeId,
  }) async {
    try {
      await _repo.allotBed(
        studentId: studentId,
        hostelId: hostelId,
        roomId: roomId,
        bedId: bedId,
        allotmentDate: allotmentDate,
        overrideCollegeId: overrideCollegeId,
      );
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> vacate(String allotmentId, {String? overrideCollegeId}) async {
    try {
      await _repo.vacateBed(allotmentId, overrideCollegeId: overrideCollegeId);
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── My Allotment (student) ──
final myHostelAllotmentProvider = StateNotifierProvider<MyHostelAllotmentNotifier, AsyncValue<HostelAllotment?>>(
  (ref) => MyHostelAllotmentNotifier(ref.read(hostelRepositoryProvider)),
);

class MyHostelAllotmentNotifier extends StateNotifier<AsyncValue<HostelAllotment?>> {
  final HostelRepository _repo;
  MyHostelAllotmentNotifier(this._repo) : super(const AsyncValue.data(null)) {
    load();
  }

  Future<void> load({String? overrideCollegeId}) async {
    state = const AsyncValue.loading();
    try {
      final allotment = await _repo.getMyAllotment(overrideCollegeId: overrideCollegeId);
      state = AsyncValue.data(allotment);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── Stats ──
final hostelStatsProvider = StateNotifierProvider<HostelStatsNotifier, AsyncValue<HostelStats?>>(
  (ref) => HostelStatsNotifier(ref.read(hostelRepositoryProvider)),
);

class HostelStatsNotifier extends StateNotifier<AsyncValue<HostelStats?>> {
  final HostelRepository _repo;
  HostelStatsNotifier(this._repo) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load({String? overrideCollegeId}) async {
    state = const AsyncValue.loading();
    try {
      final stats = await _repo.getStats(overrideCollegeId: overrideCollegeId);
      state = AsyncValue.data(stats);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── Applications ──
final hostelApplicationsProvider = StateNotifierProvider<HostelApplicationsNotifier, AsyncValue<List<HostelApplication>>>(
  (ref) => HostelApplicationsNotifier(ref.read(hostelRepositoryProvider)),
);

class HostelApplicationsNotifier extends StateNotifier<AsyncValue<List<HostelApplication>>> {
  final HostelRepository _repo;
  HostelApplicationsNotifier(this._repo) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load({String? overrideCollegeId, String? status}) async {
    state = const AsyncValue.loading();
    try {
      final apps = await _repo.listApplications(
        overrideCollegeId: overrideCollegeId,
        status: status,
      );
      state = AsyncValue.data(apps);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> create({
    required String hostelType,
    String? hostelId,
    String? overrideCollegeId,
  }) async {
    try {
      await _repo.createApplication(
        hostelType: hostelType,
        hostelId: hostelId,
        overrideCollegeId: overrideCollegeId,
      );
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }

  Future<void> review(
    String id, {
    required String status,
    String? remarks,
    String? overrideCollegeId,
  }) async {
    try {
      await _repo.reviewApplication(
        id,
        status: status,
        remarks: remarks,
        overrideCollegeId: overrideCollegeId,
      );
      await load(overrideCollegeId: overrideCollegeId);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}

// ── My Application (student) ──
final myHostelApplicationProvider = StateNotifierProvider<MyHostelApplicationNotifier, AsyncValue<HostelApplication?>>(
  (ref) => MyHostelApplicationNotifier(ref.read(hostelRepositoryProvider)),
);

class MyHostelApplicationNotifier extends StateNotifier<AsyncValue<HostelApplication?>> {
  final HostelRepository _repo;
  MyHostelApplicationNotifier(this._repo) : super(const AsyncValue.data(null)) {
    load();
  }

  Future<void> load({String? overrideCollegeId}) async {
    state = const AsyncValue.loading();
    try {
      final app = await _repo.getMyApplication(overrideCollegeId: overrideCollegeId);
      state = AsyncValue.data(app);
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
    }
  }
}
