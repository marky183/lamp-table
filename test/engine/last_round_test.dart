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

void bankSixOnes(FarkleMatch m) {
  m.roll();
  holdFaces(m, [1, 1, 1, 1, 1, 1]);
  expect(m.bank(), isTrue);
}

void main() {
  test('Official last-round is on by default', () {
    expect(HouseRules.official.lastRoundAfterGoal, isTrue);
    expect(HouseRules.kids.lastRoundAfterGoal, isTrue);
    final old = HouseRules.fromJson({
      ...HouseRules.official.toJson()..remove('lastRoundAfterGoal'),
    });
    expect(old.lastRoundAfterGoal, isTrue);
  });

  test('You vs Lamp: first to 10k, Lamp gets one rebuttal, then highest', () {
    final m = deal(HouseRules.official, [
      ...List.filled(6, 1),
      5, 2, 3, 4, 6, 2,
    ]);
    m.players.first
      ..score = 7000
      ..onBoard = true;
    m.players[1]
      ..score = 800
      ..onBoard = true;
    bankSixOnes(m);
    expect(m.players.first.score, 11000);
    expect(m.isOver, isFalse);
    expect(m.inFinalRound, isTrue);
    expect(m.currentPlayer, 1);
    m.roll();
    holdFaces(m, [5]);
    expect(m.bank(), isTrue);
    expect(m.isOver, isTrue);
    expect(m.winnerId, 'p0');
    expect(m.winnerIds, ['p0']);
    expect(m.players[1].score, 850);
  });

  test('pass-and-play 4: every other seat gets exactly one turn', () {
    final rules = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 4,
      aiSeats: const [],
    );
    final m = deal(rules, [
      ...List.filled(6, 1),
      5, 2, 3, 4, 6, 2,
      5, 2, 3, 4, 6, 2,
      5, 2, 3, 4, 6, 2,
    ]);
    for (final p in m.players) {
      p.onBoard = true;
    }
    m.players[2].score = 9000;
    m.currentPlayer = 2;
    bankSixOnes(m);
    expect(m.inFinalRound, isTrue);
    expect(m.finalCloserSeat, 1);
    expect(m.currentPlayer, 3);
    expect(m.phase, TurnPhase.handingOff);
    m.acknowledgeHandoff();
    m.roll();
    holdFaces(m, [5]);
    m.bank();
    expect(m.isOver, isFalse);
    expect(m.currentPlayer, 0);
    m.acknowledgeHandoff();
    m.roll();
    holdFaces(m, [5]);
    m.bank();
    expect(m.isOver, isFalse);
    expect(m.currentPlayer, 1);
    m.acknowledgeHandoff();
    m.roll();
    holdFaces(m, [5]);
    m.bank();
    expect(m.isOver, isTrue);
    expect(m.winnerId, 'p2');
    expect(m.players[2].score, 13000);
  });

  test('rebuttal can steal the pad; ties share', () {
    final rules = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 2,
      lastRoundAfterGoal: true,
    );
    final steal = deal(rules, [
      ...List.filled(6, 1),
      ...List.filled(6, 1),
    ]);
    steal.players[0]
      ..score = 6000
      ..onBoard = true;
    steal.players[1]
      ..score = 8000
      ..onBoard = true;
    bankSixOnes(steal);
    expect(steal.inFinalRound, isTrue);
    steal.acknowledgeHandoff();
    steal.roll();
    holdFaces(steal, [1, 1, 1, 1, 1, 1]);
    steal.bank();
    expect(steal.isOver, isTrue);
    expect(steal.winnerId, 'p1');
    expect(steal.players[1].score, 12000);

    final tie = deal(rules, [
      ...List.filled(6, 1),
      ...List.filled(6, 1),
    ]);
    tie.players[0]
      ..score = 6000
      ..onBoard = true;
    tie.players[1]
      ..score = 7000
      ..onBoard = true;
    bankSixOnes(tie);
    tie.acknowledgeHandoff();
    tie.roll();
    holdFaces(tie, [1, 1, 1, 1, 1, 1]);
    tie.bank();
    expect(tie.isOver, isTrue);
    expect(tie.players[0].score, 10000);
    expect(tie.players[1].score, 11000);
    expect(tie.winnerId, 'p1');
  });

  test('six-die Farkle is flagged and worded', () {
    final m = deal(HouseRules.official, [2, 3, 4, 6, 2, 3]);
    expect(m.roll(), isTrue);
    expect(m.phase, TurnPhase.farkled);
    expect(m.sixDieFarkle, isTrue);
    expect(m.farkleNote, contains('rarest of all Farkles'));
    expect(m.holdCaption, contains('rarest of all Farkles'));
  });

  test('leftover Farkle is not a six-die Farkle', () {
    final m = deal(HouseRules.official, [1, 2, 3, 4, 6, 2, 2, 3, 4, 6, 2]);
    m.roll();
    holdFaces(m, [1]);
    m.roll();
    expect(m.phase, TurnPhase.farkled);
    expect(m.sixDieFarkle, isFalse);
  });
}
