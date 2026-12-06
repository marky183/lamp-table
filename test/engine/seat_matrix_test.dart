import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/ai.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/scoring.dart';

/// Product seating — 2–8 chairs, any mix of humans + Lamp.
///
/// | Mix | Seats | Supported |
/// | all-human pass | 2–8 | yes |
/// | You vs Lamp (1H+1AI) | 2 | yes · Cozy/Steady/Sharp |
/// | 1H + (n−1) AI | 3–8 | yes · Fill rest with Lamp |
/// | 2H+2AI / 3H+3AI / 4H+4AI | 4 / 6 / 8 | yes |
/// | other mixes (2H+1AI, …) | 3–8 | yes · tap chairs |
/// Seat 0 stays You. Friend · async stays two humans, no Lamp.

class _DriveLog {
  int banks = 0;
  int rolls = 0;
  int handoffs = 0;
  final List<int> bankPendings = [];
  final List<int> handoffSeats = [];
}

HouseRules _mix({
  required int seats,
  required List<int> ai,
  AiTemper temper = AiTemper.steady,
  HouseRules from = HouseRules.official,
}) {
  final lamps = (ai.toSet().where((i) => i > 0 && i < seats).toList()..sort());
  if (seats == 2 && lamps.length == 1 && lamps.single == 1) {
    return from.copyWith(
      mode: PlayMode.soloVsAi,
      humanCount: 1,
      aiSeats: const [1],
      aiTemper: temper,
    );
  }
  return from.copyWith(
    mode: PlayMode.passAndPlay,
    humanCount: seats,
    aiSeats: lamps,
    aiTemper: temper,
  );
}

/// Last [aiCount] chairs are Lamp (You never is).
HouseRules _tailLamp(int seats, int aiCount, {AiTemper temper = AiTemper.steady}) {
  final start = (seats - aiCount).clamp(1, seats);
  return _mix(
    seats: seats,
    ai: [for (var i = start; i < seats; i++) i],
    temper: temper,
  );
}

_DriveLog _drive(FarkleMatch match, FarkleAi ai, {int maxSteps = 24000}) {
  final log = _DriveLog();
  var n = 0;
  while (!match.isOver && n < maxSteps) {
    n++;
    expect(match.liveTossIsDead, isFalse, reason: 'dead toss at $n');
    if (match.phase == TurnPhase.handingOff) {
      expect(match.actor.isAi, isFalse, reason: 'Hand to must land on a human');
      log.handoffs++;
      log.handoffSeats.add(match.currentPlayer);
    }
    final pending = match.pendingTurnTotal;
    final act = ai.step(match);
    if (act == AiAct.banked) {
      log.banks++;
      log.bankPendings.add(pending);
    }
    if (act == AiAct.rolled) log.rolls++;
    if (act == AiAct.none) {
      fail('stuck in ${match.phase} after $n steps');
    }
  }
  expect(match.isOver, isTrue, reason: 'did not finish in $n');
  return log;
}

void _assertStands(FarkleMatch match, HouseRules rules) {
  final names = rules.playerNames;
  expect(match.players.length, names.length);
  expect(match.players.map((p) => p.name).toList(), names);
  for (var i = 0; i < match.players.length; i++) {
    final p = match.players[i];
    expect(p.isAi, rules.seatIsAi(i), reason: p.name);
    expect(p.score, greaterThanOrEqualTo(0), reason: p.name);
    expect(p.consecutiveFarkles, greaterThanOrEqualTo(0));
  }
  final winner = match.players.firstWhere((p) => p.id == match.winnerId);
  expect(winner.score, greaterThanOrEqualTo(match.rules.playTo));
}

void _holdScorers(FarkleMatch match) {
  for (final die in match.liveDice) {
    if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
  }
}

void _assertDealLegal(FarkleMatch match) {
  expect(match.phase, TurnPhase.awaitingRoll);
  expect(match.isOver, isFalse);
  expect(match.canRoll, isTrue);
  expect(match.canBank, isFalse);
  expect(match.players, isNotEmpty);
}

void main() {
  group('house pad mix helpers', () {
    test('You + Lamp, fill rest, toggle, seat 0 stays human', () {
      final solo = HouseRules.official;
      expect(solo.resolvedAiSeats, [1]);
      expect(solo.playersKnobLabel, 'You + Lamp');
      expect(solo.playerNames, ['You', 'Lamp']);
      expect(solo.isFillRestLamp, isTrue);
      expect(solo.temperForSeat(1), AiTemper.steady);

      final pass2 = solo.withAllHuman();
      expect(pass2.mode, PlayMode.passAndPlay);
      expect(pass2.seatCount, 2);
      expect(pass2.lampCount, 0);
      expect(pass2.playersKnobLabel, '2 · pass');

      expect(HouseRules.official.withSeatTotal(4).resolvedAiSeats, [1]);
      final four = HouseRules.official.withAllHuman().withSeatTotal(4);
      expect(four.seatCount, 4);
      expect(four.lampCount, 0);
      final fill = four.withFillRestLamp();
      expect(fill.resolvedAiSeats, [1, 2, 3]);
      expect(fill.tableHumans, 1);
      expect(fill.playersKnobLabel, '4 · fill Lamp');
      expect(fill.playerNames, ['You', 'Lamp 1', 'Lamp 2', 'Lamp 3']);

      final mixed = fill.toggleChairAi(2);
      expect(mixed.resolvedAiSeats, [1, 3]);
      expect(mixed.playersKnobLabel, '4 · 2 Lamp');
      expect(mixed.toggleChairAi(0), mixed);
      expect(mixed.seatIsAi(0), isFalse);
    });

    test('Friend · async never seats Lamp', () {
      final friend = HouseRules.official.copyWith(
        mode: PlayMode.friendAsync,
        humanCount: 2,
        aiSeats: const [1],
      );
      expect(friend.resolvedAiSeats, isEmpty);
      expect(friend.hasLamp, isFalse);
      expect(friend.toggleChairAi(1), friend);
    });
  });

  group('all-human pass-and-play 2–8', () {
    for (var seats = 2; seats <= 8; seats++) {
      test('Official $seats-human deal, Hand to, stands, finish', () {
        final rules = _mix(seats: seats, ai: const []);
        expect(rules.seatCount, seats);
        expect(rules.lampCount, 0);

        final scripted = FarkleMatch.newGame(
          rules,
          rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
        );
        expect(scripted.players.every((p) => !p.isAi), isTrue);
        _assertDealLegal(scripted);
        expect(scripted.roll(), isTrue);
        expect(scripted.canBank, isFalse, reason: 'no hold yet');
        _holdScorers(scripted);
        expect(scripted.pendingTurnTotal, 1050);
        expect(scripted.canBank, isTrue, reason: 'Official 500 met');
        expect(scripted.rollLabel, 'ROLL REST');
        expect(scripted.bank(), isTrue);
        expect(scripted.players.first.score, 1050);
        expect(scripted.phase, TurnPhase.handingOff);
        expect(scripted.actor.name, HouseRules.passSeatNames[1]);
        expect(scripted.acknowledgeHandoff(), isTrue);
        expect(scripted.phase, TurnPhase.awaitingRoll);
        expect(scripted.currentPlayer, 1);

        for (final seed in [2, 5]) {
          final m = FarkleMatch.newGame(
            rules,
            rng: RandomDiceRng(Random(seed * 10 + seats)),
          );
          _drive(m, const FarkleAi());
          _assertStands(m, rules);
          expect(m.canRoll, isFalse);
        }
      });
    }

    test('opening 0 spot-check: 4-human Our house banks 50', () {
      final rules = HouseRules.ourHouse.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 4,
      );
      final m = FarkleMatch.newGame(
        rules,
        rng: ScriptedDiceRng([5, 2, 3, 4, 6, 2]),
      );
      expect(m.rules.onTheBoard, 0);
      expect(m.players.every((p) => p.onBoard), isTrue);
      m.roll();
      _holdScorers(m);
      expect(m.pendingTurnTotal, 50);
      expect(m.canBank, isTrue);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 50);
      expect(m.phase, TurnPhase.handingOff);
    });
  });

  group('1 human + (n−1) Lamp, seats 2–8', () {
    for (var seats = 2; seats <= 8; seats++) {
      test('Official 1H+${seats - 1}AI fill-rest deals and finishes', () {
        final rules = HouseRules.official.withSeatTotal(seats).withFillRestLamp();
        expect(rules.tableHumans, 1);
        expect(rules.lampCount, seats - 1);
        expect(rules.isFillRestLamp, isTrue);
        expect(rules.seatIsAi(0), isFalse);

        final scripted = FarkleMatch.newGame(
          rules,
          rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
        );
        _assertDealLegal(scripted);
        expect(scripted.players.where((p) => p.isAi).length, seats - 1);
        expect(scripted.roll(), isTrue);
        _holdScorers(scripted);
        expect(scripted.bank(), isTrue);
        expect(scripted.phase, isNot(TurnPhase.handingOff));
        expect(scripted.currentPlayer, 1);
        expect(scripted.actor.isAi, isTrue);

        final m = FarkleMatch.newGame(
          rules,
          rng: RandomDiceRng(Random(70 + seats)),
        );
        final log = _drive(m, FarkleAi(temper: rules.aiTemper));
        expect(log.handoffs, 0, reason: 'one human — no Hand to');
        _assertStands(m, rules);
      });
    }
  });

  group('half / half even tables', () {
    for (final seats in [2, 4, 6, 8]) {
      test('Official ${seats ~/ 2}H+${seats ~/ 2}AI finishes, Hand to humans', () {
        final rules = _tailLamp(seats, seats ~/ 2);
        expect(rules.tableHumans, seats ~/ 2);
        expect(rules.lampCount, seats ~/ 2);

        final scripted = FarkleMatch.newGame(
          rules,
          rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
        );
        expect(scripted.roll(), isTrue);
        _holdScorers(scripted);
        expect(scripted.bank(), isTrue);
        if (rules.seatIsAi(1)) {
          expect(scripted.phase, isNot(TurnPhase.handingOff));
          expect(scripted.actor.isAi, isTrue);
        } else {
          expect(scripted.phase, TurnPhase.handingOff);
          expect(scripted.actor.isAi, isFalse);
        }

        final m = FarkleMatch.newGame(
          rules,
          rng: RandomDiceRng(Random(80 + seats)),
        );
        final log = _drive(m, const FarkleAi());
        _assertStands(m, rules);
        if (rules.tableHumans > 1) {
          expect(log.handoffs, greaterThan(0));
          for (final seat in log.handoffSeats) {
            expect(rules.seatIsAi(seat), isFalse);
          }
        }
      });
    }
  });

  group('other sensible mixes', () {
    final cases = <(String, HouseRules)>[
      ('2H+1AI', _mix(seats: 3, ai: const [2])),
      ('3H+1AI', _mix(seats: 4, ai: const [3])),
      ('3H+2AI', _mix(seats: 5, ai: const [3, 4])),
      ('2H+3AI', _mix(seats: 5, ai: const [1, 3, 4])),
      ('5H+3AI', _mix(seats: 8, ai: const [5, 6, 7])),
      ('2H+6AI', _mix(seats: 8, ai: const [1, 3, 4, 5, 6, 7])),
      ('6H+2AI', _mix(seats: 8, ai: const [3, 6])),
    ];

    for (final (label, rules) in cases) {
      test('Official $label deals, Hand to humans, finishes', () {
        expect(rules.seatIsAi(0), isFalse);
        expect(rules.lampCount, greaterThan(0));
        expect(rules.tableHumans, greaterThan(0));

        final scripted = FarkleMatch.newGame(
          rules,
          rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
        );
        _assertDealLegal(scripted);
        expect(scripted.roll(), isTrue);
        _holdScorers(scripted);
        expect(scripted.bank(), isTrue);
        if (rules.seatIsAi(1)) {
          expect(scripted.phase, isNot(TurnPhase.handingOff));
          expect(scripted.actor.isAi, isTrue);
        } else if (rules.tableHumans > 1) {
          expect(scripted.phase, TurnPhase.handingOff);
          expect(scripted.actor.isAi, isFalse);
        } else {
          expect(scripted.phase, isNot(TurnPhase.handingOff));
        }

        final m = FarkleMatch.newGame(
          rules,
          rng: RandomDiceRng(Random(label.hashCode & 0xffff)),
        );
        final log = _drive(m, const FarkleAi());
        _assertStands(m, rules);
        if (rules.tableHumans == 1) {
          expect(log.handoffs, 0);
        } else {
          for (final seat in log.handoffSeats) {
            expect(rules.seatIsAi(seat), isFalse);
          }
        }
      });
    }
  });

  group('You vs Lamp · Cozy / Steady / Sharp', () {
    for (final temper in AiTemper.values) {
      test('Official 1H+1AI $temper deals, Lamp plays, pad closes', () {
        final rules = HouseRules.official.copyWith(aiTemper: temper);
        final m = FarkleMatch.newGame(
          rules,
          rng: RandomDiceRng(Random(20 + temper.index)),
        );
        expect(m.players.map((p) => (p.name, p.isAi)).toList(), [
          ('You', false),
          ('Lamp', true),
        ]);
        _assertDealLegal(m);
        final log = _drive(m, FarkleAi(temper: temper));
        _assertStands(m, rules);
        expect(log.banks + log.rolls, greaterThan(0));
      });
    }

    test('Cozy banks earlier than Sharp on the same hold', () {
      final pad = HouseRules.ourHouse;
      final m = FarkleMatch(
        rules: pad,
        players: [
          FarklePlayer(id: 'p0', name: 'You', isAi: false, onBoard: true),
          FarklePlayer(id: 'p1', name: 'Lamp', isAi: true, onBoard: true),
        ],
        scoring: FarkleScoring(pad),
        phase: TurnPhase.selecting,
        turnScore: 150,
        rulesLocked: true,
      );
      final spec = const [
        (1, true, false),
        (5, true, false),
        (5, true, false),
        (1, false, true),
        (2, false, false),
        (3, false, false),
      ];
      for (var i = 0; i < spec.length; i++) {
        m.dice[i].face = spec[i].$1;
        m.dice[i].locked = spec[i].$2;
        m.dice[i].selected = spec[i].$3;
      }
      expect(m.pendingTurnTotal, 250);
      expect(m.remainingAfterHold, 2);
      expect(m.canBank, isTrue);
      expect(const FarkleAi(temper: AiTemper.cozy).shouldBank(m), isTrue);
      expect(const FarkleAi(temper: AiTemper.steady).shouldBank(m), isFalse);
      expect(const FarkleAi(temper: AiTemper.sharp).shouldBank(m), isFalse);
    });

    test('same seeds: Cozy posts more / cheaper banks than Sharp', () {
      var cozyBanks = 0;
      var sharpBanks = 0;
      var cozyPending = 0;
      var sharpPending = 0;
      for (var seed = 1; seed <= 6; seed++) {
        for (final temper in [AiTemper.cozy, AiTemper.sharp]) {
          final m = FarkleMatch.newGame(
            HouseRules.official.copyWith(aiTemper: temper),
            rng: RandomDiceRng(Random(seed + 40)),
          );
          final log = _drive(m, FarkleAi(temper: temper));
          if (temper == AiTemper.cozy) {
            cozyBanks += log.banks;
            cozyPending += log.bankPendings.fold<int>(0, (a, b) => a + b);
          } else {
            sharpBanks += log.banks;
            sharpPending += log.bankPendings.fold<int>(0, (a, b) => a + b);
          }
        }
      }
      final cozyAvg = cozyPending / cozyBanks;
      final sharpAvg = sharpPending / sharpBanks;
      expect(
        cozyAvg < sharpAvg || cozyBanks > sharpBanks,
        isTrue,
        reason:
            'Cozy avg $cozyAvg / $cozyBanks banks vs Sharp $sharpAvg / $sharpBanks',
      );
    });

    test('opening 0: Cozy You vs Lamp can bank a 50', () {
      final m = FarkleMatch.newGame(
        HouseRules.ourHouse.copyWith(aiTemper: AiTemper.cozy),
        rng: ScriptedDiceRng([5, 2, 3, 4, 6, 2]),
      );
      expect(m.canBank, isFalse);
      m.roll();
      _holdScorers(m);
      expect(m.canBank, isTrue);
      expect(m.bank(), isTrue);
      expect(m.players.first.score, 50);
    });

    test('mixed 4-seat table uses the shared table mood', () {
      final rules = _mix(
        seats: 4,
        ai: const [2, 3],
        temper: AiTemper.sharp,
      );
      expect(rules.temperForSeat(2), AiTemper.sharp);
      expect(rules.temperForSeat(3), AiTemper.sharp);
      final m = FarkleMatch.newGame(
        rules,
        rng: RandomDiceRng(Random(91)),
      );
      _drive(m, FarkleAi(temper: AiTemper.sharp));
      _assertStands(m, rules);
    });
  });

  group('Hand to · stands at 8 with a mix', () {
    test('2H+2AI: Hand to only the human chairs', () {
      final rules = _mix(seats: 4, ai: const [1, 3]);
      final m = FarkleMatch.newGame(
        rules,
        rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
      );
      expect(m.players.map((p) => p.isAi).toList(), [false, true, false, true]);
      m.roll();
      _holdScorers(m);
      expect(m.bank(), isTrue);
      expect(m.phase, isNot(TurnPhase.handingOff));
      expect(m.currentPlayer, 1);
      const FarkleAi().finishSeat(m);
      if (!m.isOver) {
        expect(m.phase, TurnPhase.handingOff);
        expect(m.currentPlayer, 2);
        expect(m.actor.isAi, isFalse);
        expect(m.acknowledgeHandoff(), isTrue);
      }
    });

    test('8-seat 4H+4AI: eight stands and Hand to humans only', () {
      final rules = _tailLamp(8, 4);
      expect(rules.playerNames.length, 8);
      final m = FarkleMatch.newGame(
        rules,
        rng: RandomDiceRng(Random(108)),
      );
      final log = _drive(m, const FarkleAi());
      _assertStands(m, rules);
      expect(m.players.length, 8);
      expect(log.handoffs, greaterThan(0));
      for (final seat in log.handoffSeats) {
        expect(seat, lessThan(4), reason: 'tail lamps are 4–7');
        expect(rules.seatIsAi(seat), isFalse);
      }
    });
  });
}
