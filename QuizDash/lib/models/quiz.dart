import 'package:cloud_firestore/cloud_firestore.dart';

class Quiz {
  const Quiz({
    required this.id,
    required this.title,
    required this.category,
    required this.ownerId,
    required this.isPublic,
    required this.questionCount,
  });

  final String id;
  final String title;
  final String category;
  final String ownerId;
  final bool isPublic;
  final int questionCount;

  factory Quiz.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Quiz(
      id: doc.id,
      title: (d['title'] as String?) ?? 'Untitled quiz',
      category: (d['category'] as String?) ?? 'General',
      ownerId: (d['ownerId'] as String?) ?? '',
      isPublic: (d['isPublic'] as bool?) ?? false,
      questionCount: (d['questionCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A question as stored inside the quiz (contains the answer key).
class Question {
  const Question({
    this.id = '',
    required this.order,
    required this.text,
    required this.options,
    required this.correctIndex,
    required this.timeLimitSec,
  });

  final String id;
  final int order;
  final String text;
  final List<String> options;
  final int correctIndex;
  final int timeLimitSec;

  factory Question.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Question(
      id: doc.id,
      order: (d['order'] as num?)?.toInt() ?? 0,
      text: (d['text'] as String?) ?? '',
      options: ((d['options'] as List?) ?? const []).map((e) => '$e').toList(),
      correctIndex: (d['correctIndex'] as num?)?.toInt() ?? 0,
      timeLimitSec: (d['timeLimitSec'] as num?)?.toInt() ?? 20,
    );
  }

  Map<String, dynamic> toMap() => {
        'order': order,
        'text': text,
        'options': options,
        'correctIndex': correctIndex,
        'timeLimitSec': timeLimitSec,
      };

  Question copyWith({
    String? text,
    List<String>? options,
    int? correctIndex,
    int? timeLimitSec,
  }) =>
      Question(
        id: id,
        order: order,
        text: text ?? this.text,
        options: options ?? this.options,
        correctIndex: correctIndex ?? this.correctIndex,
        timeLimitSec: timeLimitSec ?? this.timeLimitSec,
      );
}

/// A question mirrored into the game room **without** the answer key.
/// Players read these; only the host reads the real answer from the quiz.
class GameQuestion {
  const GameQuestion({
    required this.index,
    required this.text,
    required this.options,
    required this.timeLimitSec,
  });

  final int index;
  final String text;
  final List<String> options;
  final int timeLimitSec;

  factory GameQuestion.fromDoc(int index, DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return GameQuestion(
      index: index,
      text: (d['text'] as String?) ?? '',
      options: ((d['options'] as List?) ?? const []).map((e) => '$e').toList(),
      timeLimitSec: (d['timeLimitSec'] as num?)?.toInt() ?? 20,
    );
  }
}