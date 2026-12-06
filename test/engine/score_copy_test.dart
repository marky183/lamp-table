import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/score_copy.dart';

void main() {
  String nameOf(FarklePlayer p) => p.name;

  test('opening race until you are on the board', () {
    final m = FarkleMatch.newGame(HouseRules.official);
    expect(ScoreCopy.playToLine(m), 'First to 10,000');
    expect(
      ScoreCopy.raceLine(m, m.players.first, nameOf),
      'Opening: need 500',
    );
    expect(ScoreCopy.standingsLine(m, nameOf), 'You 0  ·  Lamp 0');
  });

  test('ahead is Up, behind is Need to catch', () {
    final m = FarkleMatch.newGame(HouseRules.official);
    m.players[0].score = 1600;
    m.players[0].onBoard = true;
    m.players[1].score = 1200;
    m.players[1].onBoard = true;
    expect(ScoreCopy.raceLine(m, m.players.first, nameOf), 'Up 400');
    expect(
      ScoreCopy.raceLine(m, m.players.last, nameOf),
      'Need 400 to catch You',
    );
  });

  test('official cheat lists 1s, 5s, triples, and the opening', () {
    final rows = ScoreCopy.cheatRows(HouseRules.official);
    expect(rows, contains(('Single 1', '100')));
    expect(rows, contains(('Single 5', '50')));
    expect(rows, contains(('Three 1s', '1,000')));
    expect(rows, contains(('Straight 1–6', '1,500')));
    expect(rows, contains(('Three pairs', '1,500')));
    expect(rows, contains(('Hot dice', 'On')));
    expect(rows, contains(('Opening', '500 to get on')));
  });

  test('this toss names scoring dice and a suggested hold', () {
    final m = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    m.roll();
    expect(ScoreCopy.liveFaces(m), [1, 1, 1, 5, 2, 3]);
    expect(ScoreCopy.scoringFaces(m), containsAll([1, 1, 1, 5]));
    final holds = ScoreCopy.suggestedHolds(m);
    expect(holds, isNotEmpty);
    expect(holds.first, 'three 1s · 1,000 · 5 · 50');
    expect(holds.any((h) => h.contains('1 · 100 · 100')), isFalse);
    expect(holds.any((h) => h.contains('1,000 · 1,050')), isFalse);
    expect(ScoreCopy.bankNowLine(m), 'Cannot bank yet · opening 500');
    m.toggleDie(0);
    expect(ScoreCopy.bankNowLine(m), 'Cannot bank yet · 400 more to open 500');
    m.toggleDie(1);
    m.toggleDie(2);
    m.toggleDie(3);
    expect(ScoreCopy.heldNowLine(m), 'three 1s · 1,000 · 5 · 50');
    expect(ScoreCopy.bankNowLine(m), 'Bank now · 1,050');
  });

  test('a single 1 is 1 · 100, not 1 · 100 · 100', () {
    final m = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 6, 6]),
    );
    m.roll();
    final holds = ScoreCopy.suggestedHolds(m);
    expect(holds, contains('1 · 100'));
    expect(holds, isNot(contains('1 · 100 · 100')));
    m.toggleDie(0);
    expect(ScoreCopy.heldNowLine(m), '1 · 100');
  });

  test('stand line is this toss, not sitting plus this toss', () {
    expect(ScoreCopy.standTurnLine(sitting: 0, toss: 0), 'this toss —');
    expect(ScoreCopy.standTurnLine(sitting: 100, toss: 0), '100 sitting');
    expect(ScoreCopy.standTurnLine(sitting: 0, toss: 50), '+50 this toss');
    expect(
      ScoreCopy.standTurnLine(sitting: 100, toss: 50),
      '+50 this toss · 100 sitting',
    );
  });

  test('kids opening is already on', () {
    final rows = ScoreCopy.cheatRows(HouseRules.kids);
    expect(rows, contains(('Opening', 'Already on')));
    expect(rows, contains(('Play to', '5,000')));
  });
}
