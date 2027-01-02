import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/feed_api.dart';
import '../../data/feed_models.dart';
import 'profile_page.dart';

class MemberSearchPage extends StatefulWidget {
  const MemberSearchPage({super.key});

  @override
  State<MemberSearchPage> createState() => _MemberSearchPageState();
}

class _MemberSearchPageState extends State<MemberSearchPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<FeedProfile> _profiles = [];
  bool _loading = true;
  String? _error;
  final Set<String> _busyProfiles = {};

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _search(value));
  }

  Future<void> _search(String value) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profiles = await FeedApi.instance.searchProfiles(value);
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _profiles = [];
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _toggleFollow(FeedProfile profile) async {
    if (_busyProfiles.contains(profile.id) || profile.isMe) return;
    final next = !(profile.isFollowing || profile.followStatus == 'PENDING');
    setState(() {
      _busyProfiles.add(profile.id);
      _replace(profile.copyWith(isFollowing: next));
    });
    try {
      final result = await FeedApi.instance.follow(profile.id, next);
      if (!mounted) return;
      setState(() {
        _replace(profile.copyWith(
          isFollowing: result['isFollowing'] == true,
          followStatus: result['followStatus']?.toString() ?? '',
          followers: (result['followersCount'] as num?)?.toInt() ?? profile.followers,
        ));
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _replace(profile.copyWith(
            isFollowing: profile.isFollowing,
            followStatus: profile.followStatus ?? '',
          )));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not ${next ? 'follow' : 'unfollow'} member: $error')),
      );
    } finally {
      if (mounted) setState(() => _busyProfiles.remove(profile.id));
    }
  }

  void _replace(FeedProfile profile) {
    final index = _profiles.indexWhere((item) => item.id == profile.id);
    if (index >= 0) _profiles[index] = profile;
  }

  String _memberType(FeedProfile profile) {
    final source = profile.id.split(':').first;
    final type = (profile.role ?? 'Member').replaceAll('_', ' ');
    return '$source · $type';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Find members',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearch,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search School, College, and public members',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    _search('');
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 10),
                            TextButton(onPressed: () => _search(_searchController.text), child: const Text('Retry')),
                          ],
                        ),
                      )
                    : _profiles.isEmpty
                        ? const Center(child: Text('No members found'))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: _profiles.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final profile = _profiles[index];
                              final initial = profile.name.trim().isEmpty
                                  ? '?'
                                  : profile.name.trim()[0].toUpperCase();
                              return Card(
                                color: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: AppColors.border),
                                ),
                                child: ListTile(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ProfilePage(userId: profile.id),
                                    ),
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.primary.withOpacity(.1),
                                    foregroundColor: AppColors.primary,
                                    child: Text(initial,
                                        style: const TextStyle(fontWeight: FontWeight.w800)),
                                  ),
                                  title: Text(profile.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w800)),
                                  subtitle: Text(_memberType(profile),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  trailing: profile.isMe
                                      ? const Text('You')
                                      : OutlinedButton(
                                          onPressed: _busyProfiles.contains(profile.id)
                                              ? null
                                              : () => _toggleFollow(profile),
                                          child: _busyProfiles.contains(profile.id)
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: CircularProgressIndicator(strokeWidth: 2),
                                                )
                                              : Text(profile.isFollowing ? 'Following' : 'Follow'),
                                        ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
