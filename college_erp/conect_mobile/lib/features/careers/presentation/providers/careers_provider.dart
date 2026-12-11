import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/community_client.dart';

class JobModel {
  final String id;
  final String title;
  final String description;
  final String salaryRange;
  final String experience;
  final String type;
  final bool urgent;
  final List<String> requirements;
  final bool isSaved;
  final bool hasApplied;
  final String collegeName;
  final DateTime createdAt;

  JobModel({
    required this.id,
    required this.title,
    required this.description,
    required this.salaryRange,
    required this.experience,
    required this.type,
    required this.urgent,
    required this.requirements,
    this.isSaved = false,
    this.hasApplied = false,
    this.collegeName = '',
    required this.createdAt,
  });

  factory JobModel.fromJson(Map<String, dynamic> json) => JobModel(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        salaryRange: json['salaryRange']?.toString() ?? '',
        experience: json['experience']?.toString() ?? '',
        type: json['type']?.toString() ?? '',
        urgent: json['urgent'] == true,
        requirements: List<String>.from(json['requirements'] ?? []),
        isSaved: json['isSaved'] == true,
        hasApplied: json['hasApplied'] == true,
        collegeName: (json['collegeName'] ?? json['schoolName'] ?? json['institutionName'])?.toString() ?? '',
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'].toString())
            : DateTime.now(),
      );

  JobModel copyWith({bool? isSaved, bool? hasApplied}) {
    return JobModel(
      id: id,
      title: title,
      description: description,
      salaryRange: salaryRange,
      experience: experience,
      type: type,
      urgent: urgent,
      requirements: requirements,
      isSaved: isSaved ?? this.isSaved,
      hasApplied: hasApplied ?? this.hasApplied,
      collegeName: collegeName,
      createdAt: createdAt,
    );
  }
}

/// A single applicant for a job (college admin view).
class JobApplicant {
  final String id;
  final String applicantName;
  final String applicantEmail;
  final String? applicantPhone;
  final String? experience;
  final String? linkedin;
  final String? resumeUrl;
  final String status;
  final DateTime createdAt;

  JobApplicant({
    required this.id,
    required this.applicantName,
    required this.applicantEmail,
    this.applicantPhone,
    this.experience,
    this.linkedin,
    this.resumeUrl,
    required this.status,
    required this.createdAt,
  });

  factory JobApplicant.fromJson(Map<String, dynamic> json) => JobApplicant(
        id: json['id']?.toString() ?? '',
        applicantName: json['applicantName']?.toString() ?? '',
        applicantEmail: json['applicantEmail']?.toString() ?? '',
        applicantPhone: json['applicantPhone']?.toString(),
        experience: json['experience']?.toString(),
        linkedin: json['linkedin']?.toString(),
        resumeUrl: json['resumeUrl']?.toString(),
        status: json['status']?.toString() ?? 'PENDING',
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'].toString())
            : DateTime.now(),
      );
}

class CareersNotifier extends StateNotifier<AsyncValue<List<JobModel>>> {
  CareersNotifier(this.collegeId) : super(const AsyncValue.loading()) {
    refresh();
  }

  /// College whose jobs to load (null = resolve from the auth token).
  final String? collegeId;

  Future<void> refresh() async {
    if (state is! AsyncData) state = const AsyncValue.loading();
    try {
      final res = await CommunityClient.instance.client.get(
        '/community/careers',
      );
      final raw = (res.data as List?) ?? [];
      final jobs = raw.map((e) => JobModel.fromJson(e as Map<String, dynamic>)).toList();
      state = AsyncValue.data(jobs);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> createJob({
    required String title,
    required String description,
    required int salaryMin,
    required int salaryMax,
    required String salaryRange,
    required String experience,
    required String type,
    required bool urgent,
    required List<String> requirements,
  }) async {
    try {
      final res = await DioClient.instance.client.post(
        '/careers',
        queryParameters: {if (collegeId != null) 'collegeId': collegeId},
        data: {
          'title': title,
          'description': description,
          'salaryMin': salaryMin,
          'salaryMax': salaryMax,
          'salaryRange': salaryRange,
          'experience': experience,
          'type': type,
          'urgent': urgent,
          'requirements': requirements,
        },
      );
      final newJob = JobModel.fromJson(res.data as Map<String, dynamic>);

      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncValue.data([newJob, ...current]);
      } else {
        refresh();
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> toggleSaveJob(String jobId) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final idx = current.indexWhere((j) => j.id == jobId);
    if (idx == -1) return;

    final original = current[idx];
    final updated = original.copyWith(isSaved: !original.isSaved);
    final list = [...current]..[idx] = updated;
    state = AsyncValue.data(list);

    try {
      final nativeId = jobId.startsWith('COLLEGE:')
          ? jobId.substring('COLLEGE:'.length)
          : jobId;
      await DioClient.instance.client.post(
        '/careers/$nativeId/save',
        queryParameters: {if (collegeId != null) 'collegeId': collegeId},
      );
    } catch (e) {
      final rollback = [...current]..[idx] = original;
      state = AsyncValue.data(rollback);
      rethrow;
    }
  }

  Future<List<JobModel>> getSavedJobs() async {
    final res = await DioClient.instance.client.get(
      '/careers/saved',
      queryParameters: {if (collegeId != null) 'collegeId': collegeId},
    );
    final raw = (res.data as List?) ?? [];
    return raw.map((e) => JobModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Fetch applicants for a job (college admin only).
  Future<List<JobApplicant>> getApplicants(String jobId) async {
    final res = await DioClient.instance.client.get(
      '/careers/$jobId/applications',
      queryParameters: {if (collegeId != null) 'collegeId': collegeId},
    );
    final raw = (res.data?['applicants'] as List?) ?? [];
    return raw
        .map((e) => JobApplicant.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

final careersProvider =
    StateNotifierProvider.autoDispose.family<CareersNotifier, AsyncValue<List<JobModel>>,
        String?>((ref, collegeId) {
  return CareersNotifier(collegeId);
});
