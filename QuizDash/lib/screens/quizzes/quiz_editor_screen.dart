import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/exceptions.dart';
import '../../models/quiz.dart';
import '../../providers/auth_provider.dart';
import '../../providers/quiz_provider.dart';

class QuizEditorScreen extends StatefulWidget {
  const QuizEditorScreen({super.key, this.quizId});

  final String? quizId;

  @override
  State<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

class _QuestionDraft {
  _QuestionDraft({Question? from})
      : text = TextEditingController(text: from?.text ?? ''),
        options = List.generate(
          4,
          (i) => TextEditingController(
            text: from != null && i < from.options.length ? from.options[i] : '',
          ),
        ),
        correctIndex = from?.correctIndex ?? 0,
        timeLimitSec = from?.timeLimitSec ?? 20;

  final TextEditingController text;
  final List<TextEditingController> options;
  int correctIndex;
  int timeLimitSec;

  void dispose() {
    text.dispose();
    for (final o in options) {
      o.dispose();
    }
  }
}

class _QuizEditorScreenState extends State<QuizEditorScreen> {
  final _title = TextEditingController();
  final _category = TextEditingController();
  final List<_QuestionDraft> _drafts = [];
  bool _isPublic = false;
  bool _loading = false;
  bool _saving = false;

  bool get _isEditing => widget.quizId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _load();
    } else {
      _drafts.add(_QuestionDraft());
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final provider = context.read<QuizProvider>();
    final questions = await provider.loadQuestions(widget.quizId!);
    final quizDoc = await provider.publicQuizzes().first; // just to warm
    // Load quiz meta directly (small, safe).
    // ignore: unused_local_variable
    final _ = quizDoc;

    setState(() {
      for (final q in questions) {
        _drafts.add(_QuestionDraft(from: q));
      }
      if (_drafts.isEmpty) _drafts.add(_QuestionDraft());
      _loading = false;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final questions = <Question>[
      for (var i = 0; i < _drafts.length; i++)
        Question(
          order: i,
          text: _drafts[i].text.text,
          options: _drafts[i].options.map((c) => c.text).toList(),
          correctIndex: _drafts[i].correctIndex,
          timeLimitSec: _drafts[i].timeLimitSec,
        ),
    ];

    final provider = context.read<QuizProvider>();
    final uid = context.read<AuthProvider>().user!.uid;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await provider.updateQuiz(
          quizId: widget.quizId!,
          title: _title.text,
          category: _category.text,
          isPublic: _isPublic,
          questions: questions,
        );
      } else {
        await provider.createQuiz(
          ownerId: uid,
          title: _title.text,
          category: _category.text,
          isPublic: _isPublic,
          questions: questions,
        );
      }
      navigator.pop();
    } on QuizValidationException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit quiz' : 'New quiz'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Share in the public library'),
                  value: _isPublic,
                  onChanged: (v) => setState(() => _isPublic = v),
                ),
                const Divider(height: 32),
                for (var i = 0; i < _drafts.length; i++) _buildQuestion(i),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _drafts.length >= 20
                      ? null
                      : () => setState(() => _drafts.add(_QuestionDraft())),
                  icon: const Icon(Icons.add),
                  label: Text('Add question (${_drafts.length}/20)'),
                ),
                const SizedBox(height: 24),
                Text(
                  'A quiz needs 5 to 20 questions. Every question needs 4 '
                  'distinct options and a correct answer.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }

  Widget _buildQuestion(int i) {
    final draft = _drafts[i];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Question ${i + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DropdownButton<int>(
                  value: draft.timeLimitSec,
                  items: const [
                    DropdownMenuItem(value: 10, child: Text('10s')),
                    DropdownMenuItem(value: 20, child: Text('20s')),
                    DropdownMenuItem(value: 30, child: Text('30s')),
                  ],
                  onChanged: (v) =>
                      setState(() => draft.timeLimitSec = v ?? 20),
                ),
                IconButton(
                  onPressed: _drafts.length <= 1
                      ? null
                      : () => setState(() {
                            _drafts.removeAt(i).dispose();
                          }),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            TextField(
              controller: draft.text,
              decoration: const InputDecoration(labelText: 'Question text'),
            ),
            const SizedBox(height: 8),
            RadioGroup<int>(
              groupValue: draft.correctIndex,
              onChanged: (v) => setState(() => draft.correctIndex = v ?? 0),
              child: Column(
                children: [
                  for (var o = 0; o < 4; o++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Radio<int>(value: o),
                          Expanded(
                            child: TextField(
                              controller: draft.options[o],
                              decoration: InputDecoration(
                                labelText: 'Option ${String.fromCharCode(65 + o)}',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Text(
              'Radio button marks the correct option.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}