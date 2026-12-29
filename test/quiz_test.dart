import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task1/models/quiz.dart';
import 'package:task1/pages/quiz_page.dart';
import 'package:task1/pages/reader_page.dart';

void main() {
  group('Quiz logic', () {
    late QuizEngine quiz;
    setUp(() => quiz = QuizEngine(flutterQuestions));

    void finish({required bool correct}) {
      while (!quiz.isFinished) {
        final right = quiz.current.correctIndex;
        quiz.select(correct ? right : (right + 1) % 4);
        quiz.next();
      }
    }

    test('every question has 4 options and a valid answer', () {
      for (final q in flutterQuestions) {
        expect(q.options.length, 4);
        expect(q.correctIndex, inInclusiveRange(0, 3));
      }
    });

    test('cannot go next without answering', () {
      quiz.next();
      expect(quiz.index, 0);
    });

    test('the first answer is final', () {
      quiz.select(0);
      quiz.select(1);
      expect(quiz.selected, 0);
    });

    test('ignores an option that does not exist', () {
      quiz.select(-1);
      quiz.select(99);
      expect(quiz.isAnswered, isFalse);
    });

    test('all correct gives full marks', () {
      finish(correct: true);
      expect(quiz.score, quiz.total);
    });

    test('all wrong gives zero', () {
      finish(correct: false);
      expect(quiz.score, 0);
    });

    test('stays in bounds after the last question', () {
      finish(correct: true);
      quiz.next();
      quiz.select(0);
      expect(quiz.isFinished, isTrue);
      expect(quiz.index, quiz.total - 1);
      expect(quiz.score, quiz.total);
    });

    test('reset clears everything', () {
      finish(correct: true);
      quiz.reset();
      expect(quiz.index, 0);
      expect(quiz.score, 0);
      expect(quiz.isFinished, isFalse);
      for (var i = 0; i < quiz.total; i++) {
        expect(quiz.answerAt(i), isNull);
      }
    });
  });

  group('Pages', () {
    // A stand-in for the phone's speech engine that records each call.
    final calls = <String>[];
    const channel = MethodChannel('flutter_tts');

    setUp(() {
      calls.clear();
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return 1;
      });
    });

    Future<void> tapText(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets('full quiz, then retake', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: QuizPage()));
      for (final q in flutterQuestions) {
        await tapText(tester, q.correctAnswer);
        expect(find.text('Correct!'), findsOneWidget);
        await tapText(
            tester, q == flutterQuestions.last ? 'See Result' : 'Next');
      }
      expect(find.text('Score: 5 / 5 (100%)'), findsOneWidget);

      await tapText(tester, 'Retake Quiz');
      expect(find.text('Question 1 of 5'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
    });

    testWidgets('audio stops when leaving the Reader', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ReaderPage()));
      await tapText(tester, 'Play');
      expect(calls, contains('speak'));

      calls.clear();
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();
      expect(calls, contains('stop'));
    });
  });
}