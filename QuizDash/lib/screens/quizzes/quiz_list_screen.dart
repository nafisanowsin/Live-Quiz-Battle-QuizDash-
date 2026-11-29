import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/quiz.dart';
import '../../providers/auth_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/quiz_provider.dart';
import '../host_room_screen.dart';
import 'quiz_editor_screen.dart';

class QuizListScreen extends StatelessWidget {
  const QuizListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user!.uid;
    final quizzes = context.read<QuizProvider>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quizzes'),
          bottom: const TabBar(
            tabs: [Tab(text: 'My quizzes'), Tab(text: 'Public')],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const QuizEditorScreen()),
          ),
          icon: const Icon(Icons.add),
          label: const Text('New quiz'),
        ),
        body: TabBarView(
          children: [
            _QuizListView(
              stream: quizzes.myQuizzes(uid),
              emptyText: 'You have no quizzes yet.',
            ),
            _QuizListView(
              stream: quizzes.publicQuizzes(),
              emptyText: 'No public quizzes available.',
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizListView extends StatelessWidget {
  const _QuizListView({required this.stream, required this.emptyText});

  final Stream<List<Quiz>> stream;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Quiz>>(
      stream: stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return Center(child: Text(emptyText));
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: items.length,
          itemBuilder: (context, i) => _QuizCard(quiz: items[i]),
        );
      },
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.quiz});

  final Quiz quiz;

  Future<void> _startGame(BuildContext context) async {
    final uid = context.read<AuthProvider>().user!.uid;
    final gameProvider = context.read<GameProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final code = await gameProvider.createRoom(quiz: quiz, hostId: uid);
      navigator.push(
        MaterialPageRoute(builder: (_) => HostRoomScreen(roomCode: code)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not start: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    final isMine = quiz.ownerId == uid;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        title: Text(quiz.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${quiz.category} · ${quiz.questionCount} questions'),
        trailing: PopupMenuButton<String>(
          onSelected: (value) async {
            if (value == 'start') {
              await _startGame(context);
            } else if (value == 'edit') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QuizEditorScreen(quizId: quiz.id),
                ),
              );
            } else if (value == 'delete') {
              await context.read<QuizProvider>().deleteQuiz(quiz.id);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'start', child: Text('Start game')),
            if (isMine) ...[
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ],
        ),
      ),
    );
  }
}