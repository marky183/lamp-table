import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/ai.dart';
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
  group('turn flow', () {
    test('must hold a scoring die before banking', () {
      final m = deal(HouseRules.official, [1, 2, 3, 4, 6, 2]);
      expect(m.roll(), isTrue);
      expect(m.phase, TurnPhase.selecting);
      expect(m.canBank, isFalse);
      holdFaces(m, [1]);
      expect(m.selectionScore.points, 100);
      expect(m.canBank, isFalse, reason: '100 is under the 500 opening');
      expect(m.canRoll, isTrue);
    });

    test('500 opening then bank gets you on the board', () {
      final m = deal(HouseRules.official, [1, 1, 1, 5, 2, 3]);
      m.roll();
      holdFaces(m, [1, 1, 1, 5]);
      expect(m.pendingTurnTotal, 1050);
      expect(m.canBank, isTrue);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 1050);
      expect(m.players.first.onBoard, isTrue);
      expect(m.currentPlayer, 1);
    });

    test('kids / on-board 0 can bank a single 50', () {
      final m = deal(HouseRules.kids, [5, 2, 3, 4, 6, 2]);
      m.roll();
      holdFaces(m, [5]);
      expect(m.canBank, isTrue);
      m.bank();
      expect(m.players.first.score, 50);
    });

    test('kids and our house bank 350 under the Official 500', () {
      for (final rules in [HouseRules.kids, HouseRules.ourHouse]) {
        final m = deal(rules, [3, 3, 3, 5, 2, 4]);
        expect(m.rules.onTheBoard, 0);
        m.roll();
        holdFaces(m, [3, 3, 3, 5]);
        expect(m.pendingTurnTotal, 350);
        expect(m.canBank, isTrue, reason: '${rules.playTo} / opening 0');
      }
    });

    test('Farkle wipes the unbanked turn', () {
      final m = deal(HouseRules.official, [1, 1, 1, 2, 3, 4, 2, 3, 4, 6]);
      m.roll();
      holdFaces(m, [1, 1, 1]);
      expect(m.pendingTurnTotal, 1000);
      expect(m.roll(), isTrue);
      expect(m.phase, TurnPhase.farkled);
      expect(m.turnScore, 0);
      expect(m.players.first.score, 0);
      m.acknowledgeFarkle();
      expect(m.currentPlayer, 1);
    });

    test('a dead remaining toss of 4-6-4 is a Farkle', () {
      final m = deal(HouseRules.official, [1, 5, 1, 2, 3, 6, 4, 6, 4]);
      m.roll();
      holdFaces(m, [1, 1, 5]);
      expect(m.pendingTurnTotal, 250);
      expect(m.canBank, isFalse);
      expect(m.scoring.rollHasScore(const [4, 6, 4]), isFalse);
      expect(m.roll(), isTrue);
      expect(m.phase, TurnPhase.farkled);
      expect(m.turnScore, 0);
      expect(
        m.canRoll,
        isFalse,
        reason: 'must not sit on a live ROLL after a leftover Farkle',
      );
      expect(m.canBank, isFalse);
    });

    test('dead leftover tosses never leave a live ROLL', () {
      const cases = <({List<int> first, List<int> hold, List<int> leftover})>[
        (first: [1, 1, 1, 5, 5, 2], hold: [1, 1, 1, 5, 5], leftover: [2]),
        (first: [1, 1, 5, 5, 3, 4], hold: [1, 1, 5, 5], leftover: [3, 4]),
        (first: [1, 1, 5, 2, 3, 4], hold: [1, 1, 5], leftover: [2, 3, 4]),
        (first: [1, 5, 2, 3, 4, 6], hold: [1, 5], leftover: [2, 3, 4, 6]),
        (first: [1, 1, 5, 2, 3, 6], hold: [1, 1, 5], leftover: [4, 6, 4]),
        (first: [1, 5, 2, 3, 4, 6], hold: [1, 5], leftover: [2, 2, 3, 3]),
        (first: [1, 2, 3, 4, 6, 2], hold: [1], leftover: [6, 4, 2, 3, 6]),
      ];
      for (final c in cases) {
        final m = deal(HouseRules.official, [...c.first, ...c.leftover]);
        m.roll();
        holdFaces(m, c.hold);
        expect(
          m.remainingAfterHold,
          c.leftover.length,
          reason: '${c.leftover}',
        );
        expect(m.selectionScore.valid, isTrue, reason: '${c.leftover}');
        expect(m.roll(), isTrue, reason: '${c.leftover}');
        expect(m.phase, TurnPhase.farkled, reason: '${c.leftover}');
        expect(m.canRoll, isFalse, reason: '${c.leftover}');
        expect(m.liveTossIsDead, isFalse, reason: '${c.leftover}');
        expect(m.bank(), isFalse);
        expect(m.toggleDie(0), isFalse);
      }
    });

    test('a 1 then a 5 on the next toss is 150, not a reused 1', () {
      final m = deal(HouseRules.official, [1, 2, 3, 4, 6, 6, 5, 2, 3, 4, 6]);
      m.roll();
      holdFaces(m, [1]);
      expect(m.thisTossPoints, 100);
      expect(m.pendingTurnTotal, 100);
      expect(m.turnScore, 0);
      expect(m.roll(), isTrue);
      expect(m.phase, TurnPhase.selecting);
      expect(m.turnScore, 100);
      expect(m.thisTossPoints, 0);
      expect(m.pendingTurnTotal, 100);
      expect(m.dice.where((d) => d.locked).length, 1);
      expect(m.liveDice.map((d) => d.face).toList(), [5, 2, 3, 4, 6]);
      holdFaces(m, [5]);
      expect(m.thisTossPoints, 50);
      expect(m.pendingTurnTotal, 150);
      expect(m.turnScore, 100);
      expect(m.bank(), isFalse, reason: '150 is under the 500 opening');
    });

    test('locked 5s cannot make a triple with a 5 on the next toss', () {
      final m = deal(HouseRules.official, [5, 5, 2, 3, 4, 6, 5, 2, 3, 4]);
      m.roll();
      holdFaces(m, [5, 5]);
      expect(m.thisTossPoints, 100);
      expect(m.roll(), isTrue);
      expect(m.turnScore, 100);
      expect(m.liveDice.map((d) => d.face).toList(), [5, 2, 3, 4]);
      expect(
        m.scoring.bestHold(m.liveDice.map((d) => d.face!).toList()).points,
        50,
      );
      holdFaces(m, [5]);
      expect(m.thisTossPoints, 50);
      expect(m.pendingTurnTotal, 150, reason: 'not 500 for three 5s across tosses');
      expect(m.selectionScore.labels.join(), isNot(contains('three')));
    });

    test('bank posts pending once after two scoring tosses', () {
      final m = deal(HouseRules.kids, [1, 2, 3, 4, 6, 6, 5, 2, 3, 4, 6]);
      m.roll();
      holdFaces(m, [1]);
      m.roll();
      holdFaces(m, [5]);
      expect(m.pendingTurnTotal, 150);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 150);
      expect(m.turnScore, 0);
      expect(m.bank(), isFalse);
      expect(m.players.first.score, 150);
    });

    test('double bank cannot post the hold twice', () {
      final m = deal(HouseRules.official, [1, 1, 1, 5, 2, 3]);
      m.roll();
      holdFaces(m, [1, 1, 1, 5]);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 1050);
      expect(m.bank(), isFalse);
      expect(m.players.first.score, 1050);
    });

    test('official opening is 500; 450 stays off the board', () {
      final shy = deal(HouseRules.official, [2, 2, 2, 2, 5, 3]);
      shy.roll();
      holdFaces(shy, [2, 2, 2, 2, 5]);
      expect(shy.pendingTurnTotal, 450);
      expect(shy.canBank, isFalse);

      final open = deal(HouseRules.official, [5, 5, 5, 2, 3, 4]);
      open.roll();
      holdFaces(open, [5, 5, 5]);
      expect(open.pendingTurnTotal, 500);
      expect(open.canBank, isTrue);
      open.bank();
      expect(open.players.first.score, 500);
      expect(open.players.first.onBoard, isTrue);
    });

    test('on-board 350 banks 350 and rejects 300', () {
      final rules = HouseRules.official.copyWith(onTheBoard: 350);
      final shy = deal(rules, [3, 3, 3, 2, 4, 6]);
      shy.roll();
      holdFaces(shy, [3, 3, 3]);
      expect(shy.pendingTurnTotal, 300);
      expect(shy.canBank, isFalse);

      final open = deal(rules, [3, 3, 3, 5, 2, 4]);
      open.roll();
      holdFaces(open, [3, 3, 3, 5]);
      expect(open.pendingTurnTotal, 350);
      expect(open.canBank, isTrue);
      open.bank();
      expect(open.players.first.onBoard, isTrue);
      expect(open.players.first.score, 350);
    });

    test('on-board 1000 rejects 800 even with all six held', () {
      final rules = HouseRules.official.copyWith(
        onTheBoard: 1000,
        hotDiceEnabled: false,
      );
      final m = deal(rules, [2, 2, 2, 2, 2, 2]);
      m.roll();
      holdFaces(m, [2, 2, 2, 2, 2, 2]);
      expect(m.pendingTurnTotal, 800);
      expect(m.canBank, isFalse);
      expect(m.holdCaption, contains('need 1,000 to open'));
      expect(m.holdCaption, isNot(contains('bank them')));
      expect(m.roll(), isTrue);
      expect(m.phase, TurnPhase.farkled);
    });

    test('after opening, a single 50 can bank', () {
      final m = deal(HouseRules.official, [5, 2, 3, 4, 6, 2]);
      m.players.first.onBoard = true;
      m.roll();
      holdFaces(m, [5]);
      expect(m.canBank, isTrue);
      m.bank();
      expect(m.players.first.score, 50);
    });

    test('hot dice points can be banked without rolling the fresh six', () {
      final m = deal(HouseRules.official, [1, 1, 1, 5, 5, 5]);
      m.roll();
      holdFaces(m, [1, 1, 1, 5, 5, 5]);
      expect(m.canBank, isTrue);
      expect(m.canRoll, isTrue);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 2500);
      expect(m.phase, isNot(TurnPhase.selecting));
    });

    test('kids play-to 5,000 opens the last round, not an instant close', () {
      final m = deal(HouseRules.kids, [1, 1, 1, 1, 1, 1]);
      m.players.first.score = 1200;
      m.roll();
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      m.bank();
      expect(m.players.first.score, 5200);
      expect(m.phase, isNot(TurnPhase.gameOver));
      expect(m.inFinalRound, isTrue);
      expect(m.currentPlayer, 1);
    });

    test('kids with last-round off still wins on the bank', () {
      final m = deal(
        HouseRules.kids.copyWith(lastRoundAfterGoal: false),
        [1, 1, 1, 1, 1, 1],
      );
      m.players.first.score = 1200;
      m.roll();
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      m.bank();
      expect(m.players.first.score, 5200);
      expect(m.phase, TurnPhase.gameOver);
    });

    test('rules cannot change after the first roll', () {
      final m = deal(HouseRules.official, [1, 2, 3, 4, 5, 6]);
      expect(m.applyUnlockedRules(HouseRules.kids), isTrue);
      expect(m.rules.onTheBoard, 0);
      expect(m.players.first.onBoard, isTrue);
      m.roll();
      expect(m.rulesLocked, isTrue);
      expect(m.applyUnlockedRules(HouseRules.official), isFalse);
      expect(m.rules.playTo, 5000);
      expect(m.scoring.scoreHold([1, 1, 1]).points, 1000);
    });

    test('a stuck leftover snapshot repairs to Farkle', () {
      final m = deal(HouseRules.official, [4, 6, 4, 2, 3, 6]);
      m.roll();
      expect(m.phase, TurnPhase.farkled);
      m.phase = TurnPhase.selecting;
      expect(m.liveTossIsDead, isTrue);
      expect(m.canRoll, isFalse);
      final copy = FarkleMatch.fromJson(m.toJson());
      expect(copy.phase, TurnPhase.farkled);
      expect(copy.canRoll, isFalse);
    });

    test('after a live toss ROLL waits on a hold, not a spinner', () {
      final m = deal(HouseRules.official, [5, 5, 2, 3, 4, 5]);
      m.roll();
      expect(m.phase, TurnPhase.selecting);
      expect(m.canRoll, isFalse);
      expect(m.rollLabel, 'ROLL');
      expect(m.holdCaption, contains('Tap dice that score'));
      expect(m.scoringLiveIds, isNotEmpty);
      holdFaces(m, [5, 5, 5]);
      expect(m.canRoll, isTrue);
      expect(m.canBank, isTrue);
      expect(m.rollLabel, 'ROLL REST');
    });

    test('a bad hold names the problem die and still lets you adjust', () {
      final m = deal(HouseRules.official, [1, 2, 3, 4, 6, 6]);
      m.roll();
      expect(m.scoringLiveIds, contains(0));
      holdFaces(m, [2]);
      expect(m.selectionScore.valid, isFalse);
      expect(m.problemHoldFaces, [2]);
      expect(m.canRoll, isFalse);
      expect(m.canBank, isFalse);
      expect(m.rollLabel, 'ROLL');
      expect(m.holdCaption, "The 2 doesn't score — tap it off");
      m.toggleDie(m.selectedLive.first.id);
      expect(m.selectedLive, isEmpty);
      expect(m.holdCaption, contains('Tap dice that score'));
      holdFaces(m, [1]);
      expect(m.selectionScore.valid, isTrue);
      expect(m.canRoll, isTrue);
      expect(m.canBank, isFalse);
      expect(m.openingShortfall, 400);
      expect(m.holdCaption, contains('400 more to open'));
      expect(m.rollLabel, 'ROLL REST');
    });

    test('two junk dice are named together', () {
      final m = deal(HouseRules.official, [1, 2, 4, 6, 3, 6]);
      m.roll();
      holdFaces(m, [1, 2, 4]);
      expect(m.problemHoldFaces, containsAll([2, 4]));
      expect(m.holdCaption, "The 2 and 4 don't score — tap them off");
      expect(m.canRoll, isFalse);
      holdFaces(m, [2, 4]);
      expect(m.selectionScore.valid, isTrue);
      expect(m.pendingTurnTotal, 100);
    });

    test('official opening 500 is completable on the first legal hold', () {
      final m = deal(HouseRules.official, [1, 1, 1, 5, 2, 3]);
      m.roll();
      expect(m.canBank, isFalse);
      expect(m.rollLabel, 'ROLL');
      holdFaces(m, [1, 1, 1, 5]);
      expect(m.pendingTurnTotal, 1050);
      expect(m.canBank, isTrue);
      expect(m.openingShortfall, 0);
      expect(m.rollLabel, 'ROLL REST');
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 1050);
      expect(m.players.first.onBoard, isTrue);
    });

    test('hot dice clears the tray and keeps the turn score', () {
      final m = deal(HouseRules.official, [1, 1, 1, 5, 5, 5, 1, 2, 3, 4, 6, 2]);
      m.roll();
      holdFaces(m, [1, 1, 1, 5, 5, 5]);
      expect(m.selectionScore.points, 2500);
      expect(m.canRoll, isTrue);
      m.roll();
      expect(m.turnScore, 2500);
      expect(m.dice.every((d) => !d.locked), isTrue);
      expect(m.phase, TurnPhase.selecting);
      expect(m.scoring.rollHasScore(m.liveDice.map((d) => d.face!)), isTrue);
    });

    test('hot dice off forces a bank when all six score', () {
      final rules = HouseRules.official.copyWith(hotDiceEnabled: false);
      final m = deal(rules, [1, 1, 1, 5, 5, 5]);
      m.roll();
      holdFaces(m, [1, 1, 1, 5, 5, 5]);
      expect(m.canRoll, isFalse);
      expect(m.canBank, isTrue);
      m.bank();
      expect(m.players.first.score, 2500);
    });

    test('all six under the opening with hot dice off is not a stuck ROLL', () {
      final rules = HouseRules.official.copyWith(
        hotDiceEnabled: false,
        onTheBoard: 1000,
      );
      final m = deal(rules, [2, 2, 2, 2, 2, 2]);
      m.roll();
      holdFaces(m, [2, 2, 2, 2, 2, 2]);
      expect(m.pendingTurnTotal, 800);
      expect(m.canBank, isFalse);
      expect(m.canRoll, isTrue);
      expect(m.roll(), isTrue);
      expect(m.phase, TurnPhase.farkled);
      expect(m.players.first.score, 0);
      expect(m.canRoll, isFalse);
    });

    test('rules lock on the first roll', () {
      final m = deal(HouseRules.official, [1, 2, 3, 4, 5, 6]);
      expect(m.rulesLocked, isFalse);
      m.roll();
      expect(m.rulesLocked, isTrue);
    });

    test('first to play-to opens Official last round', () {
      final m = deal(HouseRules.official, [1, 1, 1, 1, 1, 1]);
      m.players.first
        ..score = 7000
        ..onBoard = true;
      m.roll();
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      m.bank();
      expect(m.players.first.score, 11000);
      expect(m.phase, isNot(TurnPhase.gameOver));
      expect(m.inFinalRound, isTrue);
      expect(m.winnerId, isNull);
      expect(m.currentPlayer, 1);
    });

    test('first to play-to wins on the bank when last-round is off', () {
      final m = deal(
        HouseRules.official.copyWith(lastRoundAfterGoal: false),
        [1, 1, 1, 1, 1, 1],
      );
      m.players.first
        ..score = 7000
        ..onBoard = true;
      m.roll();
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      m.bank();
      expect(m.players.first.score, 11000);
      expect(m.phase, TurnPhase.gameOver);
      expect(m.winnerId, 'p0');
    });
  });

  group('farkle penalties', () {
    test('minus 500 comes off the pad', () {
      final rules = HouseRules.official.copyWith(
        farklePenalty: FarklePenalty.minus500,
      );
      final m = deal(rules, [2, 3, 4, 6, 2, 3]);
      m.players.first
        ..score = 800
        ..onBoard = true;
      m.roll();
      expect(m.phase, TurnPhase.farkled);
      expect(m.players.first.score, 300);
    });

    test('minus 500 never goes below zero', () {
      final rules = HouseRules.official.copyWith(
        farklePenalty: FarklePenalty.minus500,
      );
      final m = deal(rules, [2, 3, 4, 6, 2, 3]);
      m.players.first
        ..score = 200
        ..onBoard = true;
      m.roll();
      expect(m.players.first.score, 0);
    });

    test('a bank resets the consecutive-Farkle streak', () {
      final rules = HouseRules.official.copyWith(
        farklePenalty: FarklePenalty.thirdMinus1000,
      );
      final m = deal(rules, [
        2,
        3,
        4,
        6,
        2,
        3,
        1,
        1,
        1,
        5,
        2,
        3,
        2,
        3,
        4,
        6,
        2,
        3,
      ]);
      m.players.first
        ..score = 2000
        ..onBoard = true;
      m.roll();
      expect(m.players.first.consecutiveFarkles, 1);
      m.acknowledgeFarkle();
      m.currentPlayer = 0;
      m.phase = TurnPhase.awaitingRoll;
      for (final d in m.dice) {
        d
          ..locked = false
          ..selected = false
          ..face = null;
      }
      m.roll();
      holdFaces(m, [1, 1, 1, 5]);
      m.bank();
      expect(m.players.first.consecutiveFarkles, 0);
      expect(m.players.first.score, 3050);
    });

    test('third consecutive Farkle costs 1,000', () {
      final rules = HouseRules.official.copyWith(
        farklePenalty: FarklePenalty.thirdMinus1000,
      );
      final faces = List<int>.generate(18, (i) => [2, 3, 4, 6, 2, 3][i % 6]);
      final m = deal(rules, faces);
      m.players.first
        ..score = 2000
        ..onBoard = true;

      m.roll();
      expect(m.players.first.consecutiveFarkles, 1);
      expect(m.players.first.score, 2000);
      m.acknowledgeFarkle();

      // Skip Lamp/player 1 by forcing the seat back.
      m.currentPlayer = 0;
      m.phase = TurnPhase.awaitingRoll;
      m.roll();
      expect(m.players.first.consecutiveFarkles, 2);
      expect(m.players.first.score, 2000);
      m.acknowledgeFarkle();

      m.currentPlayer = 0;
      m.phase = TurnPhase.awaitingRoll;
      m.roll();
      expect(m.players.first.score, 1000);
      expect(m.players.first.consecutiveFarkles, 0);
    });
  });

  group('pass-and-play', () {
    test('hands the phone after a bank', () {
      final rules = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
      );
      final m = deal(rules, [1, 1, 1, 5, 2, 3]);
      m.roll();
      holdFaces(m, [1, 1, 1, 5]);
      m.bank();
      expect(m.phase, TurnPhase.handingOff);
      expect(m.currentPlayer, 1);
      expect(m.actor.name, 'Alex');
      expect(m.canRoll, isFalse);
      expect(m.canBank, isFalse);
      expect(m.toggleDie(0), isFalse);
      expect(m.roll(), isFalse);
      expect(m.bank(), isFalse);
      m.acknowledgeHandoff();
      expect(m.phase, TurnPhase.awaitingRoll);
      expect(m.dice.every((d) => d.face == null), isTrue);
    });

    test('three and four seats each get a handoff beat', () {
      for (final seats in [3, 4]) {
        final rules = HouseRules.official.copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: seats,
        );
        final m = deal(rules, [1, 1, 1, 5, 2, 3, 1, 1, 1, 5, 2, 3]);
        expect(m.players.length, seats);
        m.roll();
        holdFaces(m, [1, 1, 1, 5]);
        m.bank();
        expect(m.phase, TurnPhase.handingOff, reason: '$seats seats');
        m.acknowledgeHandoff();
        m.roll();
        holdFaces(m, [1, 1, 1, 5]);
        m.bank();
        expect(m.phase, TurnPhase.handingOff);
        expect(m.currentPlayer, 2);
      }
    });

    test('six and eight seats deal and hand the phone around the table', () {
      for (final seats in [6, 8]) {
        final rules = HouseRules.official.copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: seats,
        );
        expect(rules.playerNames.length, seats);
        expect(rules.playerNames, HouseRules.passSeatNames.take(seats));
        final script = [
          for (var i = 0; i < seats; i++) ...[1, 1, 1, 5, 2, 3],
        ];
        final m = deal(rules, script);
        expect(m.players.length, seats);
        expect(m.players.every((p) => !p.isAi), isTrue);
        for (var i = 0; i < seats; i++) {
          expect(m.currentPlayer, i, reason: '$seats seats, chair $i');
          expect(m.actor.name, HouseRules.passSeatNames[i]);
          m.roll();
          holdFaces(m, [1, 1, 1, 5]);
          expect(m.bank(), isTrue);
          expect(m.phase, TurnPhase.handingOff);
          expect(m.currentPlayer, (i + 1) % seats);
          m.acknowledgeHandoff();
        }
        expect(m.currentPlayer, 0);
        expect(m.players.every((p) => p.score == 1050), isTrue);
      }
    });

    test('more than eight pass names clamp instead of wrapping to Friend', () {
      final rules = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 20,
      );
      expect(rules.seatCount, 8);
      expect(rules.playerNames, HouseRules.passSeatNames);
    });

    test('farkle then pass still uses the handoff beat', () {
      final rules = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
      );
      final m = deal(rules, [2, 3, 4, 6, 2, 3]);
      m.roll();
      expect(m.phase, TurnPhase.farkled);
      m.acknowledgeFarkle();
      expect(m.phase, TurnPhase.handingOff);
      expect(m.actor.name, 'Alex');
    });
  });

  group('friend async', () {
    test('banks into the other chair with no handoff beat', () {
      final rules = HouseRules.official.copyWith(
        mode: PlayMode.friendAsync,
        humanCount: 2,
      );
      final m = deal(rules, [1, 1, 1, 5, 2, 3]);
      expect(m.players.map((p) => p.name).toList(), ['You', 'Friend']);
      expect(m.players.every((p) => !p.isAi), isTrue);
      m.roll();
      holdFaces(m, [1, 1, 1, 5]);
      m.bank();
      expect(m.phase, TurnPhase.awaitingRoll);
      expect(m.currentPlayer, 1);
      expect(m.actor.name, 'Friend');
      expect(m.canRoll, isTrue);
    });
  });

  group('persistence snapshot', () {
    test('round-trips mid-turn state', () {
      final m = deal(HouseRules.official, [5, 5, 5, 2, 3, 4]);
      m.roll();
      holdFaces(m, [5, 5, 5]);
      final copy = FarkleMatch.fromJson(m.toJson());
      expect(copy.turnScore, 0);
      expect(copy.pendingTurnTotal, 500);
      expect(copy.phase, TurnPhase.selecting);
      expect(copy.selectionScore.points, 500);
    });
  });

  group('AI', () {
    const ai = FarkleAi();

    test('holds the scoring dice from a mixed roll', () {
      final m = deal(HouseRules.official, [5, 5, 5, 2, 3, 4]);
      m.roll();
      final hold = ai.chooseHold(m);
      expect(hold, isNotEmpty);
      for (final i in hold) {
        m.toggleDie(m.liveDice[i].id);
      }
      expect(m.selectionScore.points, 500);
    });

    test('banks a winning hold', () {
      final m = deal(HouseRules.official, [1, 1, 1, 1, 1, 1]);
      m.players.first
        ..score = 9000
        ..onBoard = true;
      m.roll();
      for (final i in ai.chooseHold(m)) {
        m.toggleDie(m.liveDice[i].id);
      }
      expect(ai.shouldBank(m), isTrue);
    });

    test('busts instead of hanging when a leftover toss is dead', () {
      final m = deal(HouseRules.official, [1, 5, 1, 2, 3, 6, 4, 6, 4]);
      m.roll();
      expect(ai.step(m), AiAct.held);
      expect(m.selectionScore.valid, isTrue);
      expect(ai.step(m), AiAct.rolled);
      expect(m.phase, TurnPhase.farkled);
      expect(ai.step(m), AiAct.passed);
      expect(m.actor.isAi, isTrue);
    });

    test(
      'finishSeat does not Farkle a live scoring toss when the budget is tight',
      () {
        final m = deal(HouseRules.official, [1, 1, 1, 5, 2, 3]);
        m.currentPlayer = 1;
        m.players[1].onBoard = true;
        expect(m.actor.isAi, isTrue);
        ai.finishSeat(m, maxSteps: 1);
        expect(m.phase, isNot(TurnPhase.farkled));
        expect(m.liveTossIsDead, isFalse);
        expect(
          m.players[1].score == 1050 ||
              m.pendingTurnTotal == 1050 ||
              m.turnScore == 1050,
          isTrue,
          reason: 'Lamp must keep or bank the 1-1-1-5, not bust it',
        );
      },
    );
  });

  group('full official pass-and-play', () {
    test('You can close a 10,000 game in one hot-dice climb', () {
      // Six 1s twice: 4000 + 4000, then four 1s + 1 + 5 leftover ignored:
      // actually six 1s three times = 12,000.
      final faces = [
        ...List.filled(6, 1),
        ...List.filled(6, 1),
        ...List.filled(6, 1),
      ];
      final rules = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
      );
      final m = deal(rules, faces);
      m.roll();
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      expect(m.pendingTurnTotal, 4000);
      m.roll(); // hot dice
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      expect(m.pendingTurnTotal, 8000);
      m.roll();
      holdFaces(m, [1, 1, 1, 1, 1, 1]);
      expect(m.pendingTurnTotal, 12000);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 12000);
      expect(m.inFinalRound, isTrue);
      expect(m.phase, TurnPhase.handingOff);
      expect(m.currentPlayer, 1);
    });
  });
}
