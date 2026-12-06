import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';

FarkleMatch deal(HouseRules rules, List<int> faces) {
  return FarkleMatch.newGame(rules, rng: ScriptedDiceRng(faces));
}

void holdFaces(FarkleMatch match, List<int> faces) {
  final want = List<int>.from(faces);
  for (final die in match.liveDice) {
    if (die.face != null && want.contains(die.face)) {
      match.toggleDie(die.id);
      want.remove(die.face);
    }
  }
}

void main() {
  test('a bank records the turn total as this game’s best bank', () {
    final m = deal(HouseRules.official, [1, 1, 1, 5, 2, 3]);
    m.roll();
    holdFaces(m, [1, 1, 1, 5]);
    expect(m.bank(), isTrue);
    expect(m.players.first.score, 1050);
    expect(m.players.first.bestBankThisGame, 1050);
  });

  test('a Farkle and a six-die Farkle increment the living-room tally', () {
    final m = deal(
      HouseRules.official,
      [2, 3, 4, 6, 2, 3, 2, 3, 4, 6, 2, 4],
    );
    expect(m.roll(), isTrue);
    expect(m.phase, TurnPhase.farkled);
    expect(m.sixDieFarkle, isTrue);
    expect(m.players.first.farklesThisGame, 1);
    expect(m.players.first.sixDieFarklesThisGame, 1);
  });

  test('hot dice bump the streak counter', () {
    final m = deal(HouseRules.official, [1, 1, 1, 5, 5, 5, 2, 3, 4, 6, 2, 3]);
    m.roll();
    holdFaces(m, [1, 1, 1, 5, 5, 5]);
    expect(m.canRoll, isTrue);
    expect(m.holdCaption.toLowerCase(), contains('hot dice'));
    expect(m.roll(), isTrue);
    expect(m.players.first.hotDiceThisGame, 1);
  });

  test('biggest comeback is the largest deficit the winner faced', () {
    final m = FarkleMatch.newGame(
      HouseRules.official.copyWith(
        lastRoundAfterGoal: false,
        playTo: 2000,
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        aiSeats: const [],
        onTheBoard: 0,
      ),
    );
    m.players[0].score = 1500;
    m.players[0].onBoard = true;
    noteLiveDeficits(m.players);
    expect(m.players[1].maxDeficitThisGame, 1500);
    m.currentPlayer = 1;
    m.players[1].score = 2100;
    m.players[1].onBoard = true;
    m.players[1].bestBankThisGame = 2100;
    noteLiveDeficits(m.players);
    m.winnerId = 'p1';
    m.winnerIds = const ['p1'];
    m.phase = TurnPhase.gameOver;
    expect(m.players[1].maxDeficitThisGame, 1500);
  });
}
