import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/night_talk.dart';

void main() {
  test('copy stays short, family-table, and never names the boxed game', () {
    expect(NightTalk.bank('Blair', 1050), contains('1,050'));
    expect(NightTalk.opened('You', 500), contains('on the board'));
    expect(NightTalk.hotDice('Lamp'), contains('Hot dice'));
    expect(
      NightTalk.farkle('Lamp', sixDie: true),
      contains('Six-die Farkle'),
    );
    expect(NightTalk.farkle('Alex', sixDie: false), contains('Farkled'));
    expect(NightTalk.lastRound('Blair'), contains('One more pour'));
    expect(NightTalk.win(['Blair', 'Alex']), contains('share the pad'));
    final lines = [
      'Nice bank.',
      NightTalk.bank('Blair', 350),
      NightTalk.opened('You', 500),
      NightTalk.hotDice('Lamp'),
      NightTalk.farkle('Sam', sixDie: false, streak: 3),
      NightTalk.lastRound('Jordan'),
      NightTalk.win(['You']),
    ];
    for (final line in lines) {
      expect(line.toLowerCase(), isNot(contains('poker')));
      expect(line, isNot(contains('Sequence')));
      expect(line.length, lessThan(90));
    }
  });

  test('recap names the winner, chase, biggest bank, and most Farkles', () {
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 3,
      ),
      rng: ScriptedDiceRng([1, 1, 1, 1, 1, 1]),
    );
    match.players[0].score = 10200;
    match.players[0].onBoard = true;
    match.players[0].bestBankThisGame = 1400;
    match.players[1].score = 9800;
    match.players[1].onBoard = true;
    match.players[1].bestBankThisGame = 800;
    match.players[1].farklesThisGame = 4;
    match.players[2].score = 2100;
    match.players[2].farklesThisGame = 1;
    match.winnerId = match.players[0].id;
    match.winnerIds = [match.players[0].id];
    match.phase = TurnPhase.gameOver;

    final note = NightTalk.recap(match, (p) => p.name);
    expect(note, contains('take the pad'));
    expect(note, contains('Alex closest'));
    expect(note, contains('You biggest bank'));
    expect(note, contains('Alex most Farkles'));
    expect(note, isNot(contains('Sequence')));
    expect(NightTalk.midLeave(match, (p) => p.name), contains('Parked'));
  });
}
