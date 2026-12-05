import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/server_clock.dart';

enum GamePhase { lobby, question, reveal, finished }

GamePhase phaseFromWire(Object? raw) => switch (raw) {
      'question' => GamePhase.question,
      'reveal' => GamePhase.reveal,
      'finished' => GamePhase.finished,
      _ => GamePhase.lobby,
    };

class Game {
  const Game({
    required this.roomCode,
    required this.quizId,
    required this.quizTitle,
    required this.hostId,
    required this.phase,
    required this.currentIndex,
    required this.totalQuestions,
    required this.questionTimeLimitSec,
    required this.revealCorrectIndex,
    this.questionStartedAt,
    this.hostHeartbeat,
  });

  final String roomCode;
  final String quizId;
  final String quizTitle;
  final String hostId;
  final GamePhase phase;
  final int currentIndex;
  final int totalQuestions;
  final int questionTimeLimitSec;
  final int revealCorrectIndex; // -1 = not revealed yet
  final DateTime? questionStartedAt;
  final DateTime? hostHeartbeat;

  factory Game.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Game(
      roomCode: doc.id,
      quizId: (d['quizId'] as String?) ?? '',
      quizTitle: (d['quizTitle'] as String?) ?? 'Quiz',
      hostId: (d['hostId'] as String?) ?? '',
      phase: phaseFromWire(d['phase']),
      currentIndex: (d['currentIndex'] as num?)?.toInt() ?? 0,
      totalQuestions: (d['totalQuestions'] as num?)?.toInt() ?? 0,
      questionTimeLimitSec: (d['questionTimeLimitSec'] as num?)?.toInt() ?? 0,
      revealCorrectIndex: (d['revealCorrectIndex'] as num?)?.toInt() ?? -1,
      questionStartedAt: (d['questionStartedAt'] as Timestamp?)?.toDate(),
      hostHeartbeat: (d['hostHeartbeat'] as Timestamp?)?.toDate(),
    );
  }

  DateTime? get questionDeadline => questionStartedAt
      ?.add(Duration(seconds: questionTimeLimitSec));

  /// Host is considered gone if its heartbeat is older than 30 s.
  bool get hostAlive {
    final beat = hostHeartbeat;
    if (beat == null) return true;
    return ServerClock.now.difference(beat).inSeconds < 30;
  }
}