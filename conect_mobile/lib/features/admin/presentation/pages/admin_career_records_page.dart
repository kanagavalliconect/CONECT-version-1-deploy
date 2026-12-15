import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/network/dio_client.dart';

class AdminCareerRecordsPage extends StatefulWidget {
  const AdminCareerRecordsPage({super.key, required this.savedJobs});

  final bool savedJobs;

  @override
  State<AdminCareerRecordsPage> createState() => _AdminCareerRecordsPageState();
}

class _AdminCareerRecordsPageState extends State<AdminCareerRecordsPage> {
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final endpoint = widget.savedJobs
          ? '/careers/admin/saved'
          : '/careers/admin/applications';
      final response = await DioClient.instance.client.get(endpoint);
      final data = response.data;
      final rows = data is List ? data : (data is Map ? data['data'] : null);
      if (!mounted) return;
      setState(() {
        _records = rows is List
            ? rows
                .whereType<Map>()
                .map((row) => Map<String, dynamic>.from(row))
                .toList()
            : [];
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = DioClient.handleError(error).toString();
        _loading = false;
      });
    }
  }

  Future<void> _viewResume(String applicationId) async {
    try {
      final response = await DioClient.instance.client.get(
        '/careers/admin/applications/' +
            Uri.encodeComponent(applicationId) +
            '/resume',
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data)
          : <String, dynamic>{};
      final resumeUrl = data['resumeUrl']?.toString() ?? '';
      var fileName = data['resumeFileName']?.toString().trim() ?? '';
      Uint8List bytes;
      String extension;

      if (resumeUrl.startsWith('data:')) {
        final separator = resumeUrl.indexOf(',');
        if (separator < 0) throw const FormatException('Invalid resume data');
        final mime = resumeUrl.substring(5, resumeUrl.indexOf(';'));
        bytes = base64Decode(resumeUrl.substring(separator + 1));
        extension = mime == 'application/pdf'
            ? 'pdf'
            : mime == 'application/msword'
                ? 'doc'
                : mime.endsWith('wordprocessingml.document')
                    ? 'docx'
                    : 'bin';
      } else {
        final uri = Uri.tryParse(resumeUrl);
        if (uri == null || !uri.hasScheme) {
          throw const FormatException('Resume link is invalid');
        }
        if (uri.scheme != 'https' && uri.scheme != 'http') {
          throw const FormatException('Resume link is invalid');
        }
        final apiHost = Uri.tryParse(
          DioClient.instance.client.options.baseUrl,
        )?.host;
        if (apiHost != null && uri.host != apiHost) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          return;
        }
        final download = await DioClient.instance.client.get<List<int>>(
          resumeUrl,
          options: Options(responseType: ResponseType.bytes),
        );
        bytes = Uint8List.fromList(download.data ?? <int>[]);
        extension =
            uri.pathSegments.isEmpty || !uri.pathSegments.last.contains('.')
                ? 'pdf'
                : uri.pathSegments.last.split('.').last;
      }

      if (bytes.isEmpty) throw const FormatException('Resume file is empty');
      if (fileName.isEmpty) fileName = 'applicant_resume.' + extension;
      if (extension.toLowerCase() == 'pdf') {
        await Printing.layoutPdf(
          name: fileName,
          onLayout: (_) async => bytes,
        );
      } else {
        final dot = fileName.lastIndexOf('.');
        final name = dot > 0 ? fileName.substring(0, dot) : fileName;
        await FileSaver.instance.saveFile(
          name: name,
          bytes: bytes,
          fileExtension: extension,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Resume saved: ' + fileName)),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('Could not open applicant resume: ' + error.toString())),
      );
    }
  }

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return 'Date unavailable';
    final local = parsed.toLocal();
    return local.day.toString().padLeft(2, '0') +
        '/' +
        local.month.toString().padLeft(2, '0') +
        '/' +
        local.year.toString();
  }

  Widget _detail(String label, dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(label + ': ' + text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.savedJobs ? 'Saved Jobs' : 'Job Applications';
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              : _records.isEmpty
                  ? Center(child: Text('No ' + title + ' to show yet.'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _records.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final record = _records[index];
                          final job = record['job'] is Map
                              ? Map<String, dynamic>.from(record['job'])
                              : <String, dynamic>{};
                          final personKey =
                              widget.savedJobs ? 'savedBy' : 'applicant';
                          final person = record[personKey] is Map
                              ? Map<String, dynamic>.from(record[personKey])
                              : <String, dynamic>{};
                          final school = job['school'] is Map
                              ? Map<String, dynamic>.from(job['school'])
                              : <String, dynamic>{};
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    job['title']?.toString() ?? 'Job',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  _detail('School', school['name']),
                                  _detail(
                                    widget.savedJobs ? 'Saved by' : 'Applicant',
                                    person['name'],
                                  ),
                                  _detail('Email', person['email']),
                                  if (!widget.savedJobs) ...[
                                    _detail('Phone', person['phone']),
                                    _detail('Experience', person['experience']),
                                    _detail('LinkedIn', person['linkedin']),
                                    if (record['hasResume'] == true)
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: TextButton.icon(
                                          onPressed: () => _viewResume(
                                            record['id']?.toString() ?? '',
                                          ),
                                          icon: const Icon(
                                              Icons.description_outlined),
                                          label: Text(
                                            (record['resumeFileName']
                                                        ?.toString()
                                                        .isNotEmpty ??
                                                    false)
                                                ? 'View resume: ' +
                                                    record['resumeFileName']
                                                        .toString()
                                                : 'View resume',
                                          ),
                                        ),
                                      ),
                                  ],
                                  _detail(
                                    widget.savedJobs
                                        ? 'Saved on'
                                        : 'Applied on',
                                    _date(record['createdAt']),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
