import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';
import 'package:go_router/go_router.dart';

class AdminPanelPage extends ConsumerStatefulWidget {
  const AdminPanelPage({super.key});
  @override
  ConsumerState<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends ConsumerState<AdminPanelPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        title: const Text('Admin Panel'),
        actions: [
          IconButton(
            icon: const Icon(Icons.school_outlined),
            tooltip: 'Add Institution',
            onPressed: () => context.push('/admin/schools/create'),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textMuted,
          tabs: const [
            Tab(text: 'Schools'),
            Tab(text: 'Jobs'),
            Tab(text: 'Events'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _SchoolsTab(),
          _CreateJobForm(),
          _CreateEventForm(),
        ],
      ),
    );
  }
}

class _CreateJobForm extends ConsumerStatefulWidget {
  const _CreateJobForm();
  @override
  ConsumerState<_CreateJobForm> createState() => _CreateJobFormState();
}

class _CreateJobFormState extends ConsumerState<_CreateJobForm> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _salaryRange = TextEditingController();
  final _experience = TextEditingController();
  final _type = TextEditingController(text: 'Full-time');
  bool _urgent = false;
  bool _loading = false;

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      await DioClient.instance.client.post('/careers', data: {
        'title': _title.text,
        'description': _desc.text,
        'salaryMin': 40000,
        'salaryMax': 60000,
        'salaryRange': _salaryRange.text,
        'experience': _experience.text,
        'type': _type.text,
        'urgent': _urgent,
        'requirements': ['Auto-generated'],
      });
      Fluttertoast.showToast(msg: '✅ Job created');
      _title.clear();
      _desc.clear();
    } catch (e) {
      Fluttertoast.showToast(msg: '❌ Failed: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(_title, 'Job Title', Icons.work),
          _field(_desc, 'Description', Icons.description, maxLines: 3),
          _field(_salaryRange, 'Salary Range', Icons.currency_rupee),
          _field(_experience, 'Experience', Icons.timeline),
          SwitchListTile(
            title: const Text('Urgent Hiring'),
            value: _urgent,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _urgent = v),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _submit,
              child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Create Job'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label, IconData icon, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(hintText: label, prefixIcon: Icon(icon)),
      ),
    );
  }
}

class _CreateEventForm extends ConsumerStatefulWidget {
  const _CreateEventForm();
  @override
  ConsumerState<_CreateEventForm> createState() => _CreateEventFormState();
}

class _SchoolsTab extends ConsumerWidget {
  const _SchoolsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 40,
                ),
                SizedBox(height: 12),
                Text(
                  'Affiliated Institutions',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage all schools in your network',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          // Add below the existing buttons in _SchoolsTab's Column:
const SizedBox(height: 12),
ElevatedButton.icon(
  onPressed: () => context.push('/events/create'),
  icon: const Icon(Icons.event),
  label: const Text('Create Event'),
  style: ElevatedButton.styleFrom(
    backgroundColor: AppColors.accent,
    minimumSize: const Size(double.infinity, 50),
  ),
),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => context.push('/admin/schools'),
            icon: const Icon(Icons.list),
            label: const Text('All Institutions'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => context.push('/admin/schools/create'),
            icon: const Icon(Icons.add),
            label: const Text('Add New Institution'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              minimumSize: const Size(double.infinity, 50),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateEventFormState extends ConsumerState<_CreateEventForm> {
  final _title = TextEditingController();
  final _category = TextEditingController(text: 'Academic');
  final _location = TextEditingController();
  final _desc = TextEditingController();
  bool _loading = false;

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final start = DateTime.now().add(const Duration(days: 7));
      await DioClient.instance.client.post('/events', data: {
        'title': _title.text,
        'category': _category.text,
        'description': _desc.text,
        'location': _location.text,
        'startAt': start.toIso8601String(),
        'endAt': start.add(const Duration(hours: 4)).toIso8601String(),
      });
      Fluttertoast.showToast(msg: '✅ Event created');
    } catch (e) {
      Fluttertoast.showToast(msg: '❌ Failed: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _field(_title, 'Event Title', Icons.event),
          _field(_category, 'Category', Icons.category),
          _field(_location, 'Location', Icons.location_on),
          _field(_desc, 'Description', Icons.description, maxLines: 3),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _submit,
              child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Create Event'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label, IconData icon, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(hintText: label, prefixIcon: Icon(icon)),
      ),
    );
  }
}