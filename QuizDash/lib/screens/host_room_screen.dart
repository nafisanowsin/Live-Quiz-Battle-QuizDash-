import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game.dart';
import '../models/player.dart';   // FIXED: Player import
import '../models/quiz.dart';
import '../providers/game_provider.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/leaderboard_list.dart';
import '../widgets/option_tile.dart';
import '../widgets/podium.dart';

class HostRoomScreen extends StatefulWidget {
  const HostRoomScreen({super.key, required this.roomCode});
  final String roomCode;

  @override
  State<HostRoomScreen> createState() => _HostRoomScreenState();
}

class _HostRoomScreenState extends State<HostRoomScreen> {
  late final Stream<Game?> _gameStream;
  // FIXED: removed unused _noop field.

  @override
  void initState() {
    super.initState();
    final provider = context.read<GameProvider>();
    provider.attachHost(widget.roomCode);
    _gameStream = provider.watchGame(widget.roomCode);
  }

  @override
  void dispose() {
    context.read<GameProvider>().detachHost();
    super.dispose();
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave the game?'),
        content: const Text(
          'The game will end for everyone and results are stored.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('End game'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      await context.read<GameProvider>().endGameAsHost(widget.roomCode);
    }
    return leave ?? false;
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
            body: const Center(child: Text('This room no longer exists.')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(game.quizTitle),
            leading: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () async {
                if (await _confirmLeave() && context.mounted) {
                  Navigator.of(context).pop();
                }
              },
            ),
          ),
          body: switch (game.phase) {
            GamePhase.lobby => _HostLobbyView(game: game),
            GamePhase.question => _HostQuestionView(game: game),
            GamePhase.reveal => _HostRevealView(game: game),
            GamePhase.finished => _HostFinishedView(game: game),
          },
        );
      },
    );
  }
}

// ------------------------------------------------------------------ lobby

class _HostLobbyView extends StatelessWidget {
  const _HostLobbyView({required this.game});
  final Game game;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<GameProvider>();

    return StreamBuilder<List<Player>>(      // FIXED
      stream: provider.watchPlayers(game.roomCode),
      builder: (context, snapshot) {
        final players = snapshot.data ?? const <Player>[];   // FIXED
        final canStart = players.length >= 2;

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text('Room code'),
              Text(
                game.roomCode,
                style: const TextStyle(
                  fontSize: 44,
                  letterSpacing: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text('Players: ${players.length}'),
              const Divider(height: 32),
              Expanded(
                child: ListView.builder(
                  itemCount: players.length,
                  itemBuilder: (context, i) {
                    final p = players[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(p.name),
                      trailing: IconButton(
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () =>
                            provider.removePlayer(game.roomCode, p.id),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: canStart
                      ? () => provider.startGame(game.roomCode)
                      : null,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    canStart ? 'Start game' : 'Waiting for players (min 2)',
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

class _HostQuestionView extends StatelessWidget {
  const _HostQuestionView({required this.game});
  final Game game;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<GameProvider>();

    return StreamBuilder<GameQuestion?>(
      stream: provider.watchGameQuestion(game.roomCode, game.currentIndex),
      builder: (context, questionSnapshot) {
        final question = questionSnapshot.data;
        if (question == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Question ${game.currentIndex + 1} / ${game.totalQuestions}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  CountdownRing(
                    startedAt: game.questionStartedAt,
                    limitSec: game.questionTimeLimitSec,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(question.text,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              for (var i = 0; i < question.options.length; i++)
                OptionTile(index: i, text: question.options[i]),
              const Spacer(),
              StreamBuilder<int>(
                stream:
                    provider.watchAnswerCount(game.roomCode, game.currentIndex),
                builder: (context, countSnapshot) {
                  final count = countSnapshot.data ?? 0;
                  return Row(
                    children: [
                      Text('Answers received: $count'),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            provider.skipQuestion(game.roomCode),
                        child: const Text('Skip'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () =>
                            provider.revealAndScore(game.roomCode),
                        child: const Text('Reveal results'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// ----------------------------------------------------------------- reveal

class _HostRevealView extends StatelessWidget {
  const _HostRevealView({required this.game});
  final Game game;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<GameProvider>();

    return StreamBuilder<GameQuestion?>(
      stream: provider.watchGameQuestion(game.roomCode, game.currentIndex),
      builder: (context, questionSnapshot) {
        final question = questionSnapshot.data;
        return StreamBuilder<List<Player>>(   // FIXED
          stream: provider.watchPlayers(game.roomCode),
          builder: (context, playersSnapshot) {
            final players = playersSnapshot.data ?? const <Player>[];   // FIXED

            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Question ${game.currentIndex + 1} / ${game.totalQuestions}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (question != null)
                    ...List.generate(question.options.length, (i) {
                      final isCorrect = i == game.revealCorrectIndex;
                      return OptionTile(
                        index: i,
                        text: question.options[i],
                        state: isCorrect
                            ? OptionState.correct
                            : OptionState.dimmed,
                      );
                    }),
                  const SizedBox(height: 12),
                  if (game.revealCorrectIndex < 0)
                    const Text('Question skipped.'),
                  const SizedBox(height: 12),
                  const Text('Leaderboard'),
                  Expanded(child: LeaderboardList(players: players)),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => provider.nextQuestion(game.roomCode),
                      child: Text(
                        game.currentIndex + 1 >= game.totalQuestions
                            ? 'See final results'
                            : 'Next question',
                      ),
                    ),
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

// --------------------------------------------------------------- finished

class _HostFinishedView extends StatelessWidget {
  const _HostFinishedView({required this.game});
  final Game game;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<GameProvider>();

    return StreamBuilder<List<Player>>(   // FIXED
      stream: provider.watchPlayers(game.roomCode),
      builder: (context, snapshot) {
        final players = snapshot.data ?? const <Player>[];   // FIXED

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Text('Final results',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 24),
              Podium(players: players),
              const SizedBox(height: 24),
              Expanded(child: LeaderboardList(players: players)),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => provider.playAgain(game.roomCode),
                  icon: const Icon(Icons.replay),
                  label: const Text('Play again'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
