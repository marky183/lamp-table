import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/audio/table_audio.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('speaker mute and unmute share one persisted state', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store);
    await session.hydrate();
    expect(session.soundOn, isTrue);
    expect(session.sfxOn, isTrue);
    expect(session.musicOn, isTrue);
    expect(session.voiceOn, isTrue);

    session.toggleSpeaker();
    expect(session.soundOn, isFalse);
    expect(TableAudio.instance.sfxMuted, isTrue);
    expect(TableAudio.instance.muted, isTrue);
    expect(TableAudio.instance.voiceMuted, isTrue);

    session.toggleSpeaker();
    expect(session.sfxOn, isTrue);
    expect(session.musicOn, isTrue);
    expect(session.voiceOn, isTrue);
    expect(TableAudio.instance.sfxMuted, isFalse);
    expect(TableAudio.instance.muted, isFalse);

    session.setMusic(false);
    expect(session.musicOn, isFalse);
    expect(session.sfxOn, isTrue);
    expect(session.voiceOn, isTrue);
    expect(TableAudio.instance.muted, isTrue);
    expect(TableAudio.instance.sfxMuted, isFalse);
    expect(TableAudio.instance.voiceMuted, isFalse);
    session.setMusic(true);
    session.setSfx(false);
    expect(session.sfxOn, isFalse);
    expect(session.musicOn, isTrue);
    expect(TableAudio.instance.sfxMuted, isTrue);
    expect(TableAudio.instance.muted, isFalse);
    session.setSfx(true);
    session.setVoice(false);
    expect(session.voiceOn, isFalse);
    expect(session.sfxOn, isTrue);
    expect(TableAudio.instance.voiceMuted, isTrue);
    session.setVoice(true);

    session.setSfx(false);
    session.setMusic(true);
    final again = TableSession(store);
    await again.hydrate();
    expect(again.sfxOn, isFalse);
    expect(again.musicOn, isTrue);
    expect(again.voiceOn, isTrue);
    again.setSfx(true);
    expect(again.sfxOn, isTrue);
    expect(again.soundOn, isTrue);

    again.setVolumePercent(50);
    expect(again.volumePercent, 50);
    expect(TableAudio.instance.gain, 0.5);
    final quiet = TableSession(store);
    await quiet.hydrate();
    expect(quiet.volumePercent, 50);
    expect(quiet.sfxOn, isTrue);
    quiet.setVolumePercent(100);
    expect(TableAudio.instance.gain, 1);
  });
}
