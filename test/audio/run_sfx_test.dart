import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/audio/table_audio.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/engine/run_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Run table hits are original variants on disk', () {
    const files = [
      'assets/audio/sfx/card_1.ogg',
      'assets/audio/sfx/card_4.ogg',
      'assets/audio/sfx/chip_1.ogg',
      'assets/audio/sfx/chip_3.ogg',
      'assets/audio/sfx/lift_1.ogg',
      'assets/audio/sfx/lift_3.ogg',
      'assets/audio/sfx/lock_1.ogg',
      'assets/audio/sfx/lock_3.ogg',
      'assets/audio/sfx/dead_1.ogg',
      'assets/audio/sfx/dead_3.ogg',
      'assets/audio/sfx/book_1.ogg',
      'assets/audio/sfx/tap_1.ogg',
      'assets/audio/music/parlor.ogg',
      'assets/audio/music/sunday.ogg',
      'assets/audio/music/kitchen.ogg',
      'assets/audio/music/lowlight.ogg',
      'assets/audio/sfx/cup_1.ogg',
      'assets/audio/sfx/deal_1.ogg',
      'assets/audio/sfx/flip_1.ogg',
      'assets/audio/sfx/draw_1.ogg',
      'assets/audio/sfx/shelf_1.ogg',
    ];
    for (final path in files) {
      final f = File(path);
      expect(f.existsSync(), isTrue, reason: path);
      expect(f.lengthSync(), greaterThan(2000), reason: path);
    }
  });

  test('debug pick stays inside the Run packs, not Farkle banks', () {
    final audio = TableAudio.instance;
    expect(audio.debugAsset(TableSfx.cardPlay), contains('card_'));
    expect(audio.debugAsset(TableSfx.chipPlace), contains('chip_'));
    expect(audio.debugAsset(TableSfx.chipLift), contains('lift_'));
    expect(audio.debugAsset(TableSfx.runLock), contains('lock_'));
    expect(audio.debugAsset(TableSfx.deadTrade), contains('dead_'));
    expect(audio.debugAsset(TableSfx.bank), contains('bank_'));
    expect(audio.debugAsset(TableSfx.handoff), contains('hand_'));
    expect(audio.debugAsset(TableSfx.win), contains('win_'));
    expect(audio.debugAsset(TableSfx.book), contains('book_'));
    expect(audio.debugAsset(TableSfx.tap), contains('tap_'));
    expect(audio.debugAsset(TableSfx.pour), contains('.ogg'));
  });

  test('Run heat follows the lead run, late when the board is close', () {
    final early = RunMatch.newGame(RunRules.official2);
    expect(TableAudio.heatOfRun(early), TableHeat.slog);
    early.runs.add(
      const RunLine(teamId: 0, cells: [
        BoardCoord(0, 1),
        BoardCoord(0, 2),
        BoardCoord(0, 3),
        BoardCoord(0, 4),
        BoardCoord(0, 5),
      ]),
    );
    expect(TableAudio.heatOfRun(early), TableHeat.late);
  });

  test('cue records kinds in tests and stays silent', () async {
    final audio = TableAudio.instance;
    audio.debugCues.clear();
    audio.muted = false;
    audio.hushed = false;
    await audio.cue(TableSfx.chipPlace);
    await audio.layer(TableSfx.cardPlay);
    expect(audio.debugCues, [TableSfx.chipPlace, TableSfx.cardPlay]);
  });

  test('NEEDLE mute and hush still record, never throw', () async {
    final audio = TableAudio.instance;
    audio.debugCues.clear();
    audio.muted = true;
    audio.sfxMuted = false;
    audio.hushed = false;
    await audio.cue(TableSfx.runLock);
    await audio.cue(TableSfx.win);
    expect(audio.debugCues, [TableSfx.runLock, TableSfx.win]);
    expect(TableAudio.voiceCount, 4);
    audio.muted = false;

    audio.debugCues.clear();
    audio.muted = false;
    audio.hushed = true;
    await audio.cue(TableSfx.cardPlay);
    await audio.layer(TableSfx.chipPlace);
    await audio.cue(TableSfx.deadTrade);
    expect(audio.debugCues, [
      TableSfx.cardPlay,
      TableSfx.chipPlace,
      TableSfx.deadTrade,
    ]);
    audio.hushed = false;
  });
}
