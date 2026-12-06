import 'package:flutter_tts/flutter_tts.dart';

import '../../audio/table_audio.dart';

/// Spoken Go Fish lines. Quiet when the needle is up, and quiet in tests
/// where the plugin is missing.
class FishVoice {
  static var enabled = true;

  static Future<void> say(String line) async {
    if (!enabled || line.trim().isEmpty) return;
    if (TableAudio.instance.voiceMuted || TableAudio.instance.hushed) return;
    try {
      final tts = FlutterTts();
      await tts.setSpeechRate(0.46);
      await tts.speak(line);
    } catch (_) {}
  }
}
