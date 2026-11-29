import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/exceptions.dart';
import '../core/server_clock.dart';
import '../models/answer.dart';
import '../models/game.dart';
import '../models/player.dart';
import '../models/quiz.dart';
import '../providers/auth_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/leaderboard_list.dart';
import '../widgets/option_tile.dart';
import '../widgets/podium.dart';

class PlayerRoomScreen extends StatefulWidget {
  const PlayerRoomScreen({super.key, required this.roomCode});

  final String roomCode;

  @override
  State<PlayerRoomScreen> createState() => _PlayerRoomScreenState();
}

class _PlayerRoomScreenState extends State<PlayerRoomScreen> {
  late final String _uid;
  late final Stream<Game?> _gameStream;

  @override
  void initState() {
    super.initState();
    _uid = context.read<AuthProvider>().user!.uid;
    _gameStream = context.read<PlayerProvider>().watchGame(widget.roomCode);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Game?>(
      stream: _gameStream,
      builder: (context, snapshot) {
        final game = snapshot.data;

        if (game == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Room closed')),
            body: const Center(
              child: Text('The host closed this room.'),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(game.quizTitle),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: 'Leave',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          body: Column(
            children: [
              if (!game.hostAlive)
                Container(
                  width: double.infinity,
                  color: Colors.orange.shade700,
                  padding: const EdgeInsets.all(8),
                  child: const Text(
                    'Host disconnected — waiting for the host to return…',
                    style: TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ),
              Expanded(
                child: switch (game.phase) {
                  GamePhase.lobby => _PlayerLobbyView(
                      roomCode: widget.roomCode,
                      uid: _uid,
                    ),
                  GamePhase.question => _PlayerQuestionView(
                      key: ValueKey('q${game.currentIndex}'),
                      game: game,
                      uid: _uid,
                    ),
                  GamePhase.reveal => _PlayerRevealView(
                      key: ValueKey('r${game.currentIndex}'),
                      game: game,
                      uid: _uid,
                    ),
                  GamePhase.finished => _PlayerFinishedView(
                      roomCode: widget.roomCode,
                      uid: _uid,
                    ),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ lobby

class _PlayerLobbyView extends StatelessWidget {
  const _PlayerLobbyView({required this.roomCode, required this.uid});

  final String roomCode;
  final String uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Player>>(
      stream: context.read<PlayerProvider>().watchPlayers(roomCode),
      builder: (context, snapshot) {
        final players = snapshot.data ?? const <Player>[];
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 16),
              const Text('You are in!'),
              const Text('Waiting for the host to start…'),
              const SizedBox(height: 24),
              Text('Players: ${players.length}'),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: players.length,
                  itemBuilder: (context, i) => ListTile(
                    leading: CircleAvatar(child: Text('${i + 1}')),
                    title: Text(players[i].name),
                    trailing: players[i].id == uid
                        ? const Icon(Icons.person)
                        : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// --------------------------------------------------------------- question

class _PlayerQuestionView extends StatefulWidget {
  const _PlayerQuestionView({
    super.key,
    required this.game,
    required this.uid,
  });

  final Game game;
  final String uid;

  @override
  State<_PlayerQuestionView> createState() => _PlayerQuestionViewState();
}

class _PlayerQuestionViewState extends State<_PlayerQuestionView> {
  late final Stream<GameQuestion?> _questionStream;
  int? _lockedIndex;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _questionStream = context.read<PlayerProvider>().watchGameQuestion(
          widget.game.roomCode,
          widget.game.currentIndex,
        );
  }

  bool get _timeUp {
    final deadline = widget.game.questionDeadline;
    return deadline == null || ServerClock.now.isAfter(deadline);
  }

  Future<void> _answer(int optionIndex) async {
    if (_submitting || _lockedIndex != null || _timeUp) return;

    setState(() {
      _lockedIndex = optionIndex;
      _submitting = true;
    });

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<PlayerProvider>().submitAnswer(
            code: widget.game.roomCode,
            uid: widget.uid,
            questionIndex: widget.game.currentIndex,
            selectedIndex: optionIndex,
          );
    } on AnswerException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _lockedIndex = null);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not submit: $e')));
      if (mounted) setState(() => _lockedIndex = null);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<GameQuestion?>(
      stream: _questionStream,
      builder: (context, snapshot) {
        final question = snapshot.data;
        if (question == null) {
          return const Center(child: CircularProgressIndicator());
        }

        // Rebuild every 250 ms so buttons disable when the timer runs out.
        return StreamBuilder<int>(
          stream: Stream<int>.periodic(
            const Duration(milliseconds: 250),
            (i) => i,
          ),
          builder: (context, _) {
            final timeUp = _timeUp;
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Question ${widget.game.currentIndex + 1} / '
                        '${widget.game.totalQuestions}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      CountdownRing(
                        startedAt: widget.game.questionStartedAt,
                        limitSec: widget.game.questionTimeLimitSec,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    question.text,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < question.options.length; i++)
                    OptionTile(
                      index: i,
                      text: question.options[i],
                      state: _lockedIndex == i
                          ? OptionState.selected
                          : OptionState.idle,
                      onTap: (timeUp || _lockedIndex != null)
                          ? null
                          : () => _answer(i),
                    ),
                  const Spacer(),
                  Center(
                    child: _lockedIndex != null
                        ? const Text('Answer locked in ✓')
                        : Text(timeUp ? "Time's up!" : 'Tap an answer'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ----------------------------------------------------------------- reveal

class _PlayerRevealView extends StatelessWidget {
  const _PlayerRevealView({
    super.key,
    required this.game,
    required this.uid,
  });

  final Game game;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<PlayerProvider>();

    return StreamBuilder<GameQuestion?>(
      stream: provider.watchGameQuestion(game.roomCode, game.currentIndex),
      builder: (context, questionSnapshot) {
        final question = questionSnapshot.data;

        return StreamBuilder<Answer?>(
          stream: provider.watchMyAnswer(game.roomCode, game.currentIndex, uid),
          builder: (context, answerSnapshot) {
            final answer = answerSnapshot.data;

            return StreamBuilder<List<Player>>(
              stream: provider.watchPlayers(game.roomCode),
              builder: (context, playersSnapshot) {
                final players = playersSnapshot.data ?? const <Player>[];
                final myIndex = players.indexWhere((p) => p.id == uid);
                final myRank = myIndex < 0 ? null : myIndex + 1;

                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (question != null)
                        ...List.generate(question.options.length, (i) {
                          final isCorrect = i == game.revealCorrectIndex;
                          final isMine = answer?.selectedIndex == i;
                          return OptionTile(
                            index: i,
                            text: question.options[i],
                            state: isCorrect
                                ? OptionState.correct
                                : (isMine ? OptionState.wrong : OptionState.dimmed),
                          );
                        }),
                      const SizedBox(height: 16),
                      if (game.revealCorrectIndex < 0)
                        const Text('Question skipped by the host.')
                      else if (answer == null)
                        const Text('You did not answer this question.')
                      else
                        Text(
                          answer.correct == true
                              ? 'Correct! +${answer.pointsEarned ?? 0} points'
                              : 'Wrong answer. +0 points',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      const SizedBox(height: 8),
                      if (myRank != null) Text('Your rank: #$myRank'),
                      const Divider(height: 32),
                      const Text('Leaderboard'),
                      Expanded(child: LeaderboardList(players: players, highlightPlayerId: uid)),
                      const Center(
                        child: Text('Waiting for the host…'),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

// --------------------------------------------------------------- finished

class _PlayerFinishedView extends StatelessWidget {
  const _PlayerFinishedView({required this.roomCode, required this.uid});

  final String roomCode;
  final String uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Player>>(
      stream: context.read<PlayerProvider>().watchPlayers(roomCode),
      builder: (context, snapshot) {
        final players = snapshot.data ?? const <Player>[];
        final myIndex = players.indexWhere((p) => p.id == uid);
        final me = myIndex < 0 ? null : players[myIndex];

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 8),
              Text(
                'Final results',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              Podium(players: players),
              const SizedBox(height: 24),
              if (me != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _Stat(label: 'Your rank', value: '#${myIndex + 1}'),
                        _Stat(label: 'Score', value: '${me.score}'),
                      ],
                    ),
                  ),
                ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}