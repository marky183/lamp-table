import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/card_rng.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/engine/run_card.dart';

void main() {
  void expectLegal(RunBoard board, {required RunLayout layout}) {
    expect(board.layout, layout);
    expect(board.codes.length, 100);
    expect(board.isLegal, isTrue, reason: layout.name);
    expect(board.codes[0], isNull);
    expect(board.codes[9], isNull);
    expect(board.codes[90], isNull);
    expect(board.codes[99], isNull);
    expect(RunBoard.isFree(0, 0), isTrue);
    expect(RunBoard.isFree(1, 1), isFalse);
  }

  test('Official codes stay the Path 2 sheet', () {
    expect(OfficialBoard.codes.length, 100);
    expect(OfficialBoard.codes[1], '2S');
    expect(OfficialBoard.codes[8], '9S');
    expect(OfficialBoard.codes[10], '6C');
    expect(OfficialBoard.codes[91], 'AH');
    expect(RunBoard.official.codes, OfficialBoard.codes);
    expectLegal(RunBoard.official, layout: RunLayout.official);
  });

  test('shuffle is legal, two of each, no jacks, and can differ', () {
    final a = RunBoard.shuffle(ScriptedCardRng([0, 1, 2, 3]));
    final b = RunBoard.shuffle(ScriptedCardRng([7, 11, 3, 19, 2]));
    expectLegal(a, layout: RunLayout.shuffle);
    expectLegal(b, layout: RunLayout.shuffle);
    expect(a.codes, isNot(OfficialBoard.codes));
    expect(a.codes, isNot(b.codes));
    for (final code in a.codes) {
      if (code == null) continue;
      expect(RunCard.parse(code).isJack, isFalse);
    }
  });

  test('mirror and rotate Official stay legal and are not Official', () {
    expectLegal(RunBoard.mirror, layout: RunLayout.mirror);
    expectLegal(RunBoard.rotate, layout: RunLayout.rotate);
    expect(RunBoard.mirror.codes, isNot(OfficialBoard.codes));
    expect(RunBoard.rotate.codes, isNot(OfficialBoard.codes));
    expect(RunBoard.mirror.codes, isNot(RunBoard.rotate.codes));
    expect(RunBoard.mirror.at(0, 8).card?.code, '2S');
    expect(RunBoard.rotate.at(1, 9).card?.code, '2S');
  });

  test('Lantern preset is a legal DIY alternate', () {
    expectLegal(RunBoard.lantern, layout: RunLayout.lantern);
    expect(RunBoard.lantern.codes, isNot(OfficialBoard.codes));
    expect(RunBoard.lantern.at(0, 1).card?.code, 'AC');
    expect(RunBoard.lantern.at(0, 2).card?.code, 'AC');
  });

  test('custom codes round-trip; illegal custom falls back to Official', () {
    final kept = RunBoard.fromCodes(RunBoard.lantern.codes);
    expectLegal(kept, layout: RunLayout.custom);
    final json = kept.toJson();
    final back = RunBoard.fromJson(json);
    expect(back.codes, kept.codes);
    expect(back.layout, RunLayout.custom);

    final bad = RunBoard.fromLayout(
      RunLayout.custom,
      custom: List<String?>.filled(100, '2S'),
    );
    expect(bad.layout, RunLayout.official);
    expect(bad.codes, OfficialBoard.codes);
  });

  test('fromLayout builds each house picture', () {
    expect(
      RunBoard.fromLayout(RunLayout.official).codes,
      OfficialBoard.codes,
    );
    expect(
      RunBoard.fromLayout(RunLayout.mirror).codes,
      RunBoard.mirror.codes,
    );
    expect(
      RunBoard.fromLayout(RunLayout.rotate).codes,
      RunBoard.rotate.codes,
    );
    expect(
      RunBoard.fromLayout(RunLayout.lantern).codes,
      RunBoard.lantern.codes,
    );
    expect(
      RunBoard.fromLayout(
        RunLayout.shuffle,
        rng: ScriptedCardRng([4, 8, 15, 16]),
      ).isLegal,
      isTrue,
    );
  });
}
