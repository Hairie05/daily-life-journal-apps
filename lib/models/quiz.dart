/// One multiple-choice question.
class Question {
  final String text;
  final List<String> options;
  final int correctIndex;

  const Question({
    required this.text,
    required this.options,
    required this.correctIndex,
  });

  String get correctAnswer => options[correctIndex];
}

/// Holds all quiz state. It has no UI code, so it can be unit tested.
class QuizEngine {
  final List<Question> questions;
  final List<int?> _answers;
  int _index = 0;

  QuizEngine(this.questions)
      : assert(questions.isNotEmpty),
        _answers = List<int?>.filled(questions.length, null);

  int get total => questions.length;
  bool get isFinished => _index >= total;

  /// Always a valid position, even after the last question.
  int get index => isFinished ? total - 1 : _index;

  Question get current => questions[index];
  int? get selected => _answers[index];
  bool get isAnswered => selected != null;
  bool get isCorrect => selected == current.correctIndex;
  bool get isLastQuestion => index == total - 1;

  int? answerAt(int i) => _answers[i];

  /// Calculated from the stored answers, so it cannot get out of step.
  int get score {
    var points = 0;
    for (var i = 0; i < total; i++) {
      if (_answers[i] == questions[i].correctIndex) points++;
    }
    return points;
  }

  /// Stores an answer. The first choice is final.
  void select(int option) {
    if (isFinished || isAnswered) return;
    if (option < 0 || option >= current.options.length) return;
    _answers[_index] = option;
  }

  /// Moves on only after answering, and never past the end.
  void next() {
    if (isFinished || !isAnswered) return;
    _index++;
  }

  void reset() {
    _index = 0;
    _answers.fillRange(0, total, null);
  }
}

const flutterQuestions = [
  Question(
    text: 'Which programming language is used to write Flutter apps?',
    options: ['Kotlin', 'Dart', 'Swift', 'Java'],
    correctIndex: 1,
  ),
  Question(
    text: 'Which widget arranges its children vertically?',
    options: ['Row', 'Stack', 'Column', 'Center'],
    correctIndex: 2,
  ),
  Question(
    text: 'Which method tells Flutter to rebuild a stateful widget?',
    options: ['setState', 'initState', 'dispose', 'runApp'],
    correctIndex: 0,
  ),
  Question(
    text: 'Which file lists the packages that a Flutter project uses?',
    options: [
      'main.dart',
      'AndroidManifest.xml',
      'README.md',
      'pubspec.yaml',
    ],
    correctIndex: 3,
  ),
  Question(
    text: 'What is the dispose method used for?',
    options: [
      'Drawing the screen',
      'Releasing resources when a screen closes',
      'Installing packages',
      'Opening a new page',
    ],
    correctIndex: 1,
  ),
];