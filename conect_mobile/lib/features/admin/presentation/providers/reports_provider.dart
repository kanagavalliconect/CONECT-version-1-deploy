import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_saver/file_saver.dart';
import '../../../../../core/network/dio_client.dart';
import '../../data/models/report_models.dart';
import '../../data/repositories/reports_repository.dart';

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepository();
});

class ReportFilter {
  final String? from, to, classRoomId, academicYear, search;
  const ReportFilter(
      {this.from, this.to, this.classRoomId, this.academicYear, this.search});

  Map<String, dynamic> toQuery() => {
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (classRoomId != null) 'classRoomId': classRoomId,
        if (academicYear != null) 'academicYear': academicYear,
        if (search != null && search!.isNotEmpty) 'search': search,
      };

  ReportFilter copyWith({
    String? from,
    String? to,
    String? classRoomId,
    String? academicYear,
    String? search,
  }) =>
      ReportFilter(
        from: from ?? this.from,
        to: to ?? this.to,
        classRoomId: classRoomId ?? this.classRoomId,
        academicYear: academicYear ?? this.academicYear,
        search: search ?? this.search,
      );
}

final reportFilterProvider =
    StateProvider<ReportFilter>((_) => const ReportFilter());

final reportResultProvider = FutureProvider.autoDispose
    .family<ReportResult, String>((ref, reportKey) async {
  final filter = ref.watch(reportFilterProvider);
  return ref.watch(reportsRepositoryProvider).run(
        reportKey: reportKey,
        from: filter.from,
        to: filter.to,
        classRoomId: filter.classRoomId,
        academicYear: filter.academicYear,
        search: filter.search,
      );
});

final reportDownloadingProvider = StateProvider<bool>((_) => false);

class ReportDownloader {
  static Future<void> downloadAndShare({
    required String endpoint,
    required String filename,
    Map<String, dynamic>? queryParameters,
  }) async {
    final dio = DioClient.instance.client;
    final res = await dio.get<List<int>>(
      endpoint,
      queryParameters: queryParameters,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = res.data!;

    final dot = filename.lastIndexOf('.');
    final name = dot > 0 ? filename.substring(0, dot) : filename;
    final extension = dot > 0 ? filename.substring(dot + 1) : 'xlsx';
    await FileSaver.instance.saveFile(
      name: name,
      bytes: Uint8List.fromList(bytes),
      fileExtension: extension,
    );
  }
}
