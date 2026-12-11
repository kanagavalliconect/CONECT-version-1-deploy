import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/network/dio_client.dart';
import '../models/report_models.dart';

class ReportsRepository {
  Future<ReportResult> run({
    required String reportKey,
    String? from,
    String? to,
    String? classRoomId,
    String? academicYear,
    String? search,
  }) async {
    final res = await DioClient.instance.client.get(
      '/admin/reports/v3/$reportKey',
      queryParameters: {
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (classRoomId != null) 'classRoomId': classRoomId,
        if (academicYear != null) 'academicYear': academicYear,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );

    return ReportResult.fromJson(
      res.data as Map<String, dynamic>,
    );
  }

  Future<void> exportAndShare({
    required String reportKey,
    required String format,
    String? from,
    String? to,
    String? classRoomId,
    String? academicYear,
  }) async {
    final res = await DioClient.instance.client.get(
      '/admin/reports/v3/$reportKey/export',
      queryParameters: {
        'format': format,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (classRoomId != null) 'classRoomId': classRoomId,
        if (academicYear != null) 'academicYear': academicYear,
      },
      options: Options(responseType: ResponseType.bytes),
    );

    final ts = DateTime.now().millisecondsSinceEpoch;
    final ext = format == 'pdf' ? 'pdf' : 'xlsx';
    final safeName = reportKey.replaceAll('-', '_');
    final fileName = '$safeName-$ts.$ext';

    final mimeType = format == 'pdf'
        ? 'application/pdf'
        : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

    final bytes = Uint8List.fromList(
      List<int>.from(res.data as List),
    );

    final file = XFile.fromData(
      bytes,
      mimeType: mimeType,
      name: fileName,
    );

    await Share.shareXFiles([file]);
  }
}
