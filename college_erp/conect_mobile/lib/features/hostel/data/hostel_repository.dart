import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'hostel_models.dart';

class HostelRepository {
  Dio get _dio => DioClient.instance.client;

  // ════════════════════════════════════════════════════════════════════════════════
  // HOSTELS
  // ════════════════════════════════════════════════════════════════════════════════

  Future<List<Hostel>> listHostels({
    String? overrideCollegeId,
    String? type,
    int page = 1,
    int take = 50,
  }) async {
    try {
      final res = await _dio.get('/hostel/hostels', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (type != null) 'type': type,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      return raw.map((e) => Hostel.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Hostel> getHostel(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/hostel/hostels/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Hostel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Hostel> createHostel({
    required String name,
    required String type, // 'BOYS' | 'GIRLS'
    required String address,
    String? wardenName,
    String? contactNo,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/hostels', data: {
        'name': name,
        'type': type,
        'address': address,
        if (wardenName != null) 'wardenName': wardenName,
        if (contactNo != null) 'contactNo': contactNo,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Hostel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Hostel> updateHostel(
    String id, {
    String? name,
    String? type,
    String? address,
    String? wardenName,
    String? contactNo,
    bool? isActive,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/hostels/$id', data: {
        if (name != null) 'name': name,
        if (type != null) 'type': type,
        if (address != null) 'address': address,
        if (wardenName != null) 'wardenName': wardenName,
        if (contactNo != null) 'contactNo': contactNo,
        if (isActive != null) 'isActive': isActive,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Hostel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteHostel(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.post('/hostel/hostels/$id/delete', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // ROOMS
  // ════════════════════════════════════════════════════════════════════════════════

  Future<List<HostelRoom>> listRooms(String hostelId, {
    String? overrideCollegeId,
    String? status,
  }) async {
    try {
      final res = await _dio.get('/hostel/hostels/$hostelId/rooms', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (status != null) 'status': status,
      });
      final data = res.data as List?;
      return (data ?? [])
          .map((e) => HostelRoom.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelRoom> createRoom(String hostelId, {
    required String roomNumber,
    required int floor,
    required int capacity,
    String? status,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/hostels/$hostelId/rooms', data: {
        'roomNumber': roomNumber,
        'floor': floor,
        'capacity': capacity,
        if (status != null) 'status': status,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelRoom.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelRoom> getRoom(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/hostel/rooms/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelRoom.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelRoom> updateRoom(
    String id, {
    String? roomNumber,
    int? floor,
    int? capacity,
    String? status,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/rooms/$id', data: {
        if (roomNumber != null) 'roomNumber': roomNumber,
        if (floor != null) 'floor': floor,
        if (capacity != null) 'capacity': capacity,
        if (status != null) 'status': status,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelRoom.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteRoom(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.post('/hostel/rooms/$id/delete', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // BEDS
  // ════════════════════════════════════════════════════════════════════════════════

  Future<List<HostelBed>> listBeds(String roomId, {
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/hostel/rooms/$roomId/beds', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final data = res.data as List?;
      return (data ?? [])
          .map((e) => HostelBed.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelBed> createBed(String roomId, {
    required String bedNumber,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/rooms/$roomId/beds', data: {
        'bedNumber': bedNumber,
        'roomId': roomId,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelBed.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelBed> getBed(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/hostel/beds/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelBed.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // ALLOTMENTS
  // ════════════════════════════════════════════════════════════════════════════════

  Future<HostelAllotment> allotBed({
    required String studentId,
    required String hostelId,
    required String roomId,
    required String bedId,
    required String allotmentDate,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/allotments', data: {
        'studentId': studentId,
        'hostelId': hostelId,
        'roomId': roomId,
        'bedId': bedId,
        'allotmentDate': allotmentDate,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelAllotment.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> vacateBed(String allotmentId, {String? overrideCollegeId}) async {
    try {
      await _dio.post('/hostel/allotments/$allotmentId/vacate', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<HostelAllotment>> listAllotments({
    String? overrideCollegeId,
    String? status,
    int page = 1,
    int take = 50,
  }) async {
    try {
      final res = await _dio.get('/hostel/allotments', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (status != null) 'status': status,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      return raw
          .map((e) => HostelAllotment.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelAllotment?> getMyAllotment({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/hostel/allotments/my', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final data = res.data as Map<String, dynamic>?;
      if (data == null) return null;
      return HostelAllotment.fromJson(data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelStats> getStats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/hostel/hostels/stats', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelStats.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ════════════════════════════════════════════════════════════════════════════════
  // APPLICATIONS
  // ════════════════════════════════════════════════════════════════════════════════

  Future<HostelApplication> createApplication({
    required String hostelType, // 'BOYS' | 'GIRLS'
    String? hostelId,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/applications', data: {
        'hostelType': hostelType,
        if (hostelId != null) 'hostelId': hostelId,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelApplication.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<HostelApplication>> listApplications({
    String? overrideCollegeId,
    String? status,
    int page = 1,
    int take = 50,
  }) async {
    try {
      final res = await _dio.get('/hostel/applications', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (status != null) 'status': status,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      return raw
          .map((e) => HostelApplication.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelApplication> reviewApplication(
    String id, {
    required String status, // 'APPROVED' | 'REJECTED'
    String? remarks,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post('/hostel/applications/$id/review', data: {
        'status': status,
        if (remarks != null) 'remarks': remarks,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HostelApplication.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HostelApplication?> getMyApplication({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/hostel/applications/my', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final data = res.data as Map<String, dynamic>?;
      if (data == null) return null;
      return HostelApplication.fromJson(data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final hostelRepositoryProvider = HostelRepository();
