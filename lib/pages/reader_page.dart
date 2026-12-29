import 'package:flutter/material.dart';

import '../services/speech_controller.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final _speech = SpeechController();
  final _text = TextEditingController(
    text: 'Flutter builds apps for many platforms from one codebase. '
        'Everything on the screen is a widget, and widgets are combined '
        'to make a full page.',
  );

  @override
  void dispose() {
    _speech.dispose(); // stops the audio when leaving this page
    _text.dispose();
    super.dispose();
  }

  void _play() {
    if (_text.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type something to read first.')),
      );
      return;
    }
    _speech.speak(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reader'), centerTitle: true),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ListenableBuilder(
            listenable: _speech,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _text,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Text to read',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _speech.isSpeaking ? null : _play,
                        child: const Text('Play'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _speech.isSpeaking ? _speech.stop : null,
                        child: const Text('Stop'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Speed: ${(_speech.rate * 2).toStringAsFixed(1)}x'),
                Slider(
                  min: 0.2,
                  max: 1.0,
                  divisions: 8,
                  value: _speech.rate,
                  onChanged: _speech.previewRate,
                  onChangeEnd: (_) => _speech.applyRate(),
                ),
                if (_speech.error != null) Text(_speech.error!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}