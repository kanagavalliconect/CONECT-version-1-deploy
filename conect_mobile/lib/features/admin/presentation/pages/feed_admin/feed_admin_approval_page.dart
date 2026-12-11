import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/feed_admin_provider.dart';
import 'feed_admin_posts_page.dart';

class FeedAdminApprovalPage extends ConsumerWidget {
  const FeedAdminApprovalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reuses FeedAdminPostsPage but pre-set to PENDING_APPROVAL status
    return const FeedAdminPostsPage(
      initialStatus: 'PENDING_APPROVAL',
      pageTitle: 'Approval Queue',
    );
  }
}
