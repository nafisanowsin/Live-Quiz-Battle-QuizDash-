import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/exceptions.dart';
import '../core/server_clock.dart';
import '../models/answer.dart';
import '../models/app_user.dart';
import '../models/game.dart';
import '../models/player.dart';
import '../models/quiz.dart';

class PlayerProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<Game?> watchGame(String code) => _db
      .collection('games')
      .doc(code)
      .snapshots()
      .map((s) => s.exists ? Game.fromDoc(s) : null);

  Stream<List<Player>> watchPlayers(String code) =>
      _db.collection('games').doc(code).collection('players').snapshots().map((s) {
        final list = s.docs.map(Player.fromDoc).toList()..sort(Player.compare);
        return list;
      });

  Stream<GameQuestion?> watchGameQuestion(String code, int index) => _db
    .collection('games')
    .doc(code)
    .collection('questions')
    .doc('$index')
    .snapshots()
    .map((s) => s.exists ? GameQuestion.fromDoc(index, s) : null);

  Stream<Answer?> watchMyAnswer(String code, int index, String uid) => _db
      .collection('games')
      .doc(code)
      .collection('answers')
      .doc('${index}_$uid')
      .snapshots()
      .map((s) => s.exists ? Answer.fromDoc(s) : null);

  /// Joins the lobby. Blocked once the game leaves the lobby phase.
  /// The player document id is the user id, so joining twice / from two
  /// devices still produces a single player entry.
  Future<void> joinRoom({required String code, required AppUser user}) async {
    final gameRef = _db.collection('games').doc(code);

    await _db.runTransaction((tx) async {
      final gameSnap = await tx.get(gameRef);
      if (!gameSnap.exists) {
        throw JoinException('No room found with that code.');
      }

      final phase = phaseFromWire(gameSnap.data()!['phase']);
      if (phase == GamePhase.finished) {
        throw JoinException('That game has already finished.');
      }
      if (phase != GamePhase.lobby) {
        throw JoinException('That game has already started.');
      }

      final playerRef = gameRef.collection('players').doc(user.uid);
      final playerSnap = await tx.get(playerRef);
      if (!playerSnap.exists) {
        tx.set(playerRef, {
          'name': user.name,
          'score': 0,
          'totalAnswerMs': 0,
          'joinedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  /// Submits the first answer for the current question.
  /// Double taps and late answers throw [AnswerException].
  Future<void> submitAnswer({
    required String code,
    required String uid,
    required int questionIndex,
    required int selectedIndex,
  }) async {
    final gameRef = _db.collection('games').doc(code);
    final answerRef =
        gameRef.collection('answers').doc('${questionIndex}_$uid');

    await _db.runTransaction((tx) async {
      final gameSnap = await tx.get(gameRef);
      if (!gameSnap.exists) {
        throw AnswerException('This room no longer exists.');
      }

      final game = Game.fromDoc(gameSnap);
      if (game.phase != GamePhase.question ||
          game.currentIndex != questionIndex) {
        throw AnswerException('That question is closed.');
      }

      final startedAt = game.questionStartedAt;
      if (startedAt == null) {
        throw AnswerException('The question has not started yet.');
      }

      final elapsedMs = ServerClock.now.difference(startedAt).inMilliseconds;
      // 250 ms grace so a genuine last-millisecond tap isn't thrown away by
      // network latency.
      if (elapsedMs > game.questionTimeLimitSec * 1000 + 250) {
        throw AnswerException("Time's up!");
      }

      final existing = await tx.get(answerRef);
      if (existing.exists) {
        throw AnswerException('You already answered this question.');
      }

      tx.set(answerRef, {
        'questionIndex': questionIndex,
        'playerId': uid,
        'selectedIndex': selectedIndex,
        'answeredAt': FieldValue.serverTimestamp(),
      });
    });
  }
}