import 'package:cloud_firestore/cloud_firestore.dart';

class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.quizTitle,
    required this.rank,
    required this.score,
    required this.totalPlayers,
    this.playedAt,
  });

  final String id;
  final String quizTitle;
  final int rank;
  final int score;
  final int totalPlayers;
  final DateTime? playedAt;

  factory HistoryEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return HistoryEntry(
      id: doc.id,
      quizTitle: (d['quizTitle'] as String?) ?? 'Quiz',
      rank: (d['rank'] as num?)?.toInt() ?? 0,
      score: (d['score'] as num?)?.toInt() ?? 0,
      totalPlayers: (d['totalPlayers'] as num?)?.toInt() ?? 0,
      playedAt: (d['playedAt'] as Timestamp?)?.toDate(),
    );
  }
}