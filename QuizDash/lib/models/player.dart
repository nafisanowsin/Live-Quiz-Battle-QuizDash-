import 'package:cloud_firestore/cloud_firestore.dart';

class Player {
  const Player({
    required this.id,
    required this.name,
    required this.score,
    required this.totalAnswerMs,
  });

  final String id;
  final String name;
  final int score;
  final int totalAnswerMs;

  factory Player.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Player(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Player',
      score: (d['score'] as num?)?.toInt() ?? 0,
      totalAnswerMs: (d['totalAnswerMs'] as num?)?.toInt() ?? 0,
    );
  }

  /// The single source of truth for ranking:
  /// score ↓, then total answer time ↑, then name ↑.
  static int compare(Player a, Player b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byTime = a.totalAnswerMs.compareTo(b.totalAnswerMs);
    if (byTime != 0) return byTime;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}