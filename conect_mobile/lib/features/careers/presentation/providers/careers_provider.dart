import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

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
  final DateTime createdAt;
  final String schoolName;
  final String source;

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
    required this.createdAt,
    this.schoolName = '',
    this.source = 'SCHOOL',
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
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'].toString())
            : DateTime.now(),
        schoolName: (json['schoolName'] ?? json['collegeName'] ?? json['institutionName'])?.toString() ?? '',
        source: json['source']?.toString().toUpperCase() ?? 'SCHOOL',
      );

  JobModel copyWith({bool? isSaved}) {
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
      createdAt: createdAt,
      schoolName: schoolName,
      source: source,
    );
  }

  String get sourceKey {
    final separator = id.indexOf(':');
    if (separator > 0) {
      final prefix = id.substring(0, separator).toUpperCase();
      if (prefix == 'SCHOOL' || prefix == 'COLLEGE') return prefix;
    }
    return source.toUpperCase();
  }

  String get databaseId {
    final separator = id.indexOf(':');
    if (separator > 0) {
      final prefix = id.substring(0, separator).toUpperCase();
      if (prefix == 'SCHOOL' || prefix == 'COLLEGE') {
        return id.substring(separator + 1);
      }
    }
    return id;
  }
}

class CareersNotifier extends StateNotifier<AsyncValue<List<JobModel>>> {
  CareersNotifier() : super(const AsyncValue.loading()) {
    refresh();
  }

  String _source = 'ALL';

  Future<void> refresh({String source = 'ALL'}) async {
    _source = source;
    if (state is! AsyncData) state = const AsyncValue.loading();
    try {
      final res = await DioClient.instance.client.get(
        '/community/careers',
        queryParameters: {if (source != 'ALL') 'source': source},
      );
      final raw = (res.data as List?) ?? [];
      final jobs =
          raw.map((e) => JobModel.fromJson(e as Map<String, dynamic>)).toList();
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
        refresh(source: _source);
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
      final job = current[idx];
      final path = job.sourceKey == 'COLLEGE'
          ? '/community/careers/COLLEGE/${Uri.encodeComponent(job.databaseId)}/save'
          : '/careers/${Uri.encodeComponent(job.databaseId)}/save';
      await DioClient.instance.client.post(path);
    } catch (e) {
      final rollback = [...current]..[idx] = original;
      state = AsyncValue.data(rollback);
      rethrow;
    }
  }

  Future<List<JobModel>> getSavedJobs() async {
    final res = await DioClient.instance.client.get('/careers/saved');
    final raw = (res.data as List?) ?? [];
    return raw
        .map((e) => JobModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

final careersProvider =
    StateNotifierProvider<CareersNotifier, AsyncValue<List<JobModel>>>(
  (ref) => CareersNotifier(),
);
