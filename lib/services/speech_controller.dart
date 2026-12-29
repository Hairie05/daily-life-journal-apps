import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Wraps flutter_tts. Each page creates one and must call dispose().
class SpeechController extends ChangeNotifier {
  final FlutterTts _tts = FlutterTts();

  bool _disposed = false;
  bool _speaking = false;
  double _rate = 0.5; // 0.5 is normal speed on Android
  int _request = 0; // changes on every speak/stop, so old requests are dropped
  String _lastText = '';
  String? _error;

  bool get isSpeaking => _speaking;
  double get rate => _rate;
  String? get error => _error;

  SpeechController() {
    _tts.setStartHandler(() => _update(speaking: true));
    _tts.setCompletionHandler(() => _update(speaking: false));
    _tts.setCancelHandler(() => _update(speaking: false));
    _tts.setErrorHandler((_) => _fail());
  }

  Future<void> speak(String text) async {
    if (_disposed || text.trim().isEmpty) return;
    final request = ++_request;
    _lastText = text;
    _error = null;
    _update(speaking: true);
    try {
      await _tts.stop();
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(_rate);
      // Stop was pressed, or the page closed, while we were waiting.
      if (request != _request) return;
      await _tts.speak(text);
    } catch (_) {
      _fail();
    }
  }

  Future<void> stop() async {
    _request++;
    _update(speaking: false);
    try {
      await _tts.stop();
    } catch (_) {
      // Nothing was playing, so there is nothing to stop.
    }
  }

  /// Moves the slider without touching the audio yet.
  void previewRate(double value) {
    _rate = value;
    _update();
  }

  /// Applies the new speed. If audio is playing, it restarts at that speed.
  Future<void> applyRate() async {
    if (_speaking) await speak(_lastText);
  }

  void _fail() {
    _error = 'Could not play audio. Check the text-to-speech settings.';
    _update(speaking: false);
  }

  void _update({bool? speaking}) {
    if (_disposed) return;
    _speaking = speaking ?? _speaking;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stop(); // audio stops when the page closes
    super.dispose();
  }
}