import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../providers/careers_provider.dart';

class SavedJobsPage extends StatefulWidget {
  const SavedJobsPage({super.key});

  @override
  State<SavedJobsPage> createState() => _SavedJobsPageState();
}

class _SavedJobsPageState extends State<SavedJobsPage> {
  List<JobModel> _jobs = [];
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
      final response = await DioClient.instance.client.get('/careers/saved');
      final data = response.data;
      final rows = data is List ? data : (data is Map ? data['data'] : null);
      if (!mounted) return;
      setState(() {
        _jobs = rows is List
            ? rows
                .whereType<Map>()
                .map((row) => JobModel.fromJson(Map<String, dynamic>.from(row)))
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

  Future<void> _remove(JobModel job) async {
    final endpoint = job.sourceKey == 'COLLEGE'
        ? '/community/careers/COLLEGE/' +
            Uri.encodeComponent(job.databaseId) +
            '/save'
        : '/careers/' + Uri.encodeComponent(job.databaseId) + '/save';
    try {
      await DioClient.instance.client.post(endpoint);
      await _load();
    } on DioException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(DioClient.handleError(error).toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Jobs'),
        leading: IconButton(
          tooltip: 'Back to Careers',
          onPressed: () => context.go('/careers'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(
                children: [
                  SizedBox(height: 280),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _error != null
                ? ListView(
                    children: [
                      const SizedBox(height: 100),
                      Center(child: Text(_error!)),
                      Center(
                        child: TextButton(
                          onPressed: _load,
                          child: const Text('Try again'),
                        ),
                      ),
                    ],
                  )
                : _jobs.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 140),
                          Icon(Icons.bookmark_border, size: 48),
                          SizedBox(height: 12),
                          Center(child: Text('No saved jobs yet')),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _jobs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final job = _jobs[index];
                          return Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.work_outline),
                              ),
                              title: Text(job.title),
                              subtitle: Text(
                                [
                                  if (job.schoolName.isNotEmpty) job.schoolName,
                                  job.type,
                                  job.salaryRange,
                                ]
                                    .where((value) => value.isNotEmpty)
                                    .join(' • '),
                              ),
                              onTap: () => context.push(
                                '/careers/' + Uri.encodeComponent(job.id),
                              ),
                              trailing: IconButton(
                                tooltip: 'Remove saved job',
                                icon:
                                    const Icon(Icons.bookmark_remove_outlined),
                                onPressed: () => _remove(job),
                              ),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
