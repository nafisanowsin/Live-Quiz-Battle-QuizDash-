import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/exceptions.dart';
import '../models/quiz.dart';

class QuizProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<List<Quiz>> myQuizzes(String uid) =>
      _db.collection('quizzes').where('ownerId', isEqualTo: uid).snapshots().map(
            (s) => _sorted(s.docs),
          );

  Stream<List<Quiz>> publicQuizzes() =>
      _db.collection('quizzes').where('isPublic', isEqualTo: true).snapshots().map(
            (s) => _sorted(s.docs),
          );

  List<Quiz> _sorted(List<DocumentSnapshot<Map<String, dynamic>>> docs) {
    final list = docs.map(Quiz.fromDoc).toList();
    list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return list;
  }

  Future<List<Question>> loadQuestions(String quizId) async {
    final snap = await _db
        .collection('quizzes')
        .doc(quizId)
        .collection('questions')
        .get();
    final list = snap.docs.map(Question.fromDoc).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  /// Throws [QuizValidationException] when the quiz is not publishable.
  void validate({
    required String title,
    required String category,
    required List<Question> questions,
  }) {
    if (title.trim().isEmpty) {
      throw QuizValidationException('Give the quiz a title.');
    }
    if (category.trim().isEmpty) {
      throw QuizValidationException('Pick a category.');
    }
    if (questions.length < 5 || questions.length > 20) {
      throw QuizValidationException('A quiz needs between 5 and 20 questions.');
    }
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final label = 'Question ${i + 1}';
      if (q.text.trim().isEmpty) {
        throw QuizValidationException('$label has no text.');
      }
      if (q.options.length != 4) {
        throw QuizValidationException('$label must have exactly 4 options.');
      }
      final normalised = q.options.map((o) => o.trim().toLowerCase()).toList();
      if (normalised.any((o) => o.isEmpty)) {
        throw QuizValidationException('$label has an empty option.');
      }
      if (normalised.toSet().length != 4) {
        throw QuizValidationException('$label has duplicated options.');
      }
      if (q.correctIndex < 0 || q.correctIndex > 3) {
        throw QuizValidationException('$label has no correct option selected.');
      }
      if (!const {10, 20, 30}.contains(q.timeLimitSec)) {
        throw QuizValidationException('$label has an invalid time limit.');
      }
    }
  }

  Future<String> createQuiz({
    required String ownerId,
    required String title,
    required String category,
    required bool isPublic,
    required List<Question> questions,
  }) async {
    validate(title: title, category: category, questions: questions);

    final quizRef = _db.collection('quizzes').doc();
    final batch = _db.batch();
    batch.set(quizRef, {
      'title': title.trim(),
      'category': category.trim(),
      'ownerId': ownerId,
      'isPublic': isPublic,
      'questionCount': questions.length,
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (var i = 0; i < questions.length; i++) {
      batch.set(
        quizRef.collection('questions').doc('q${i.toString().padLeft(2, '0')}'),
        questions[i].copyWith().toMap()..['order'] = i,
      );
    }
    await batch.commit();
    return quizRef.id;
  }

  Future<void> updateQuiz({
    required String quizId,
    required String title,
    required String category,
    required bool isPublic,
    required List<Question> questions,
  }) async {
    validate(title: title, category: category, questions: questions);

    final quizRef = _db.collection('quizzes').doc(quizId);
    final existing = await quizRef.collection('questions').get();
    final batch = _db.batch();
    batch.update(quizRef, {
      'title': title.trim(),
      'category': category.trim(),
      'isPublic': isPublic,
      'questionCount': questions.length,
    });
    for (final doc in existing.docs) {
      batch.delete(doc.reference);
    }
    for (var i = 0; i < questions.length; i++) {
      batch.set(
        quizRef.collection('questions').doc('q${i.toString().padLeft(2, '0')}'),
        questions[i].toMap()..['order'] = i,
      );
    }
    await batch.commit();
  }

  Future<void> deleteQuiz(String quizId) async {
    final quizRef = _db.collection('quizzes').doc(quizId);
    final questions = await quizRef.collection('questions').get();
    final batch = _db.batch();
    for (final doc in questions.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(quizRef);
    await batch.commit();
  }
}