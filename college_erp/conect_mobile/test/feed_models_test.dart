import 'package:flutter_test/flutter_test.dart';
import 'package:conect_mobile/features/feeds/data/feed_models.dart';

void main() {
  group('FeedPost.fromJson', () {
    test('parses counts, flags and nested college name', () {
      final p = FeedPost.fromJson({
        'id': 'p1',
        'collegeId': 'c1',
        'authorId': 'u1',
        'title': 'Hello',
        'clapCount': 3,
        'commentCount': 2,
        'repostCount': 1,
        'clapped': true,
        'reposted': false,
        'college': {'name': 'SM College'},
        'author': {'id': 'u1', 'name': 'Ab'},
      });

      expect(p.id, 'p1');
      expect(p.clapCount, 3);
      expect(p.commentCount, 2);
      expect(p.repostCount, 1);
      expect(p.clapped, isTrue);
      expect(p.reposted, isFalse);
      expect(p.collegeName, 'SM College');
      expect(p.author?.name, 'Ab');
    });

    test('falls back to collegeName key when college object absent', () {
      final p = FeedPost.fromJson({'id': 'p2', 'collegeName': 'GK College'});
      expect(p.collegeName, 'GK College');
    });
  });

  group('FeedProfile.fromJson', () {
    test('parses follow stats and isFollowing', () {
      final prof = FeedProfile.fromJson({
        'id': 'u1',
        'name': 'Ab',
        'isFollowing': true,
        'isMe': false,
        'stats': {'posts': 5, 'followers': 12, 'following': 4},
      });

      expect(prof.isFollowing, isTrue);
      expect(prof.isMe, isFalse);
      expect(prof.posts, 5);
      expect(prof.followers, 12);
      expect(prof.following, 4);
    });

    test('defaults are safe when fields missing', () {
      final prof = FeedProfile.fromJson({'id': 'u2', 'name': 'X'});
      expect(prof.isFollowing, isFalse);
      expect(prof.followers, 0);
      expect(prof.following, 0);
      expect(prof.posts, 0);
    });
  });
}