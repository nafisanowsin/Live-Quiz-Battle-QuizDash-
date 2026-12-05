import 'package:cloud_firestore/cloud_firestore.dart';

class Answer {
  const Answer({
    required this.questionIndex,
    required this.playerId,
    required this.selectedIndex,
    this.correct,
    this.pointsEarned,
  });

  final int questionIndex;
  final String playerId;
  final int selectedIndex;
  final bool? correct;
  final int? pointsEarned;

  factory Answer.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Answer(
      questionIndex: (d['questionIndex'] as num?)?.toInt() ?? 0,
      playerId: (d['playerId'] as String?) ?? '',
      selectedIndex: (d['selectedIndex'] as num?)?.toInt() ?? -1,
      correct: d['correct'] as bool?,
      pointsEarned: (d['pointsEarned'] as num?)?.toInt(),
    );
  }
}