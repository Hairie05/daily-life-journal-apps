import 'package:flutter/material.dart';

import '../models/quiz.dart';
import '../services/speech_controller.dart';

class QuizPage extends StatefulWidget {
  const QuizPage({super.key});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  final _quiz = QuizEngine(flutterQuestions);
  final _speech = SpeechController();

  @override
  void dispose() {
    _speech.dispose(); // stops the audio when leaving this page
    super.dispose();
  }

  void _next() {
    _speech.stop();
    setState(_quiz.next);
  }

  void _retake() {
    _speech.stop();
    setState(_quiz.reset);
  }

  void _toggleSpeech() {
    if (_speech.isSpeaking) {
      _speech.stop();
      return;
    }
    final q = _quiz.current;
    final options = [
      for (var i = 0; i < q.options.length; i++)
        'Option ${i + 1}. ${q.options[i]}.',
    ].join(' ');
    _speech.speak('${q.text} $options');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Flutter Quiz'), centerTitle: true),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _quiz.isFinished ? _summary() : _question(),
        ),
      ),
    );
  }

  Widget _question() {
    final q = _quiz.current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Question ${_quiz.index + 1} of ${_quiz.total}'),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (_quiz.index + 1) / _quiz.total),
        const SizedBox(height: 16),
        Text(q.text, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: _speech,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: _toggleSpeech,
                icon: Icon(_speech.isSpeaking ? Icons.stop : Icons.volume_up),
                label: Text(_speech.isSpeaking ? 'Stop' : 'Read aloud'),
              ),
              if (_speech.error != null) Text(_speech.error!),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < q.options.length; i++) _option(q, i),
        if (_quiz.isAnswered) ...[
          const SizedBox(height: 8),
          Text(
            _quiz.isCorrect
                ? 'Correct!'
                : 'Not quite. The answer is ${q.correctAnswer}.',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _next,
            child: Text(_quiz.isLastQuestion ? 'See Result' : 'Next'),
          ),
        ],
      ],
    );
  }

  Widget _option(Question q, int i) {
    Color? color;
    if (_quiz.isAnswered) {
      if (i == q.correctIndex) {
        color = Colors.green.shade100;
      } else if (i == _quiz.selected) {
        color = Colors.red.shade100;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: color,
          disabledForegroundColor: Colors.black87,
          padding: const EdgeInsets.all(14),
        ),
        onPressed: _quiz.isAnswered
            ? null
            : () => setState(() => _quiz.select(i)),
        child: Text(q.options[i]),
      ),
    );
  }

  Widget _summary() {
    final percent = (_quiz.score * 100 / _quiz.total).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Quiz complete',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Score: ${_quiz.score} / ${_quiz.total} ($percent%)',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < _quiz.total; i++) _resultRow(i),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _retake, child: const Text('Retake Quiz')),
      ],
    );
  }

  Widget _resultRow(int i) {
    final q = _quiz.questions[i];
    final answer = _quiz.answerAt(i);
    final correct = answer == q.correctIndex;
    return ListTile(
      leading: Icon(
        correct ? Icons.check_circle : Icons.cancel,
        color: correct ? Colors.green : Colors.red,
      ),
      title: Text(q.text),
      subtitle: Text(
        correct
            ? q.correctAnswer
            : 'You chose: ${answer == null ? '-' : q.options[answer]}\n'
            'Answer: ${q.correctAnswer}',
      ),
    );
  }
}