import 'house_rules.dart';
import 'match.dart';
import 'scoring.dart';

enum AiAct { none, rolled, held, banked, passed, busted }

/// A competent family-table Farkle AI. Picks a hold, then banks or rolls.
///
/// [AiTemper] changes bank and hold thresholds. Steady is the old Official-ish
/// policy. Cozy banks earlier. Sharp presses leftover dice.
class FarkleAi {
  const FarkleAi({this.temper = AiTemper.steady});

  final AiTemper temper;

  /// Indices into the live (unlocked) dice that should be selected.
  List<int> chooseHold(FarkleMatch match) {
    final live = match.liveDice;
    final faces = live.map((d) => d.face).whereType<int>().toList();
    if (faces.isEmpty) return const [];

    final holds = match.scoring.legalHolds(faces);
    if (holds.isEmpty) return const [];

    (List<int> indices, ScoreBreakdown score)? best;
    var bestValue = -1e9;

    for (final hold in holds) {
      final remaining = faces.length - hold.$1.length;
      final turnIfHeld = match.turnScore + hold.$2.points;
      final ev = _holdValue(
        match: match,
        hold: hold.$2,
        remaining: remaining,
        turnIfHeld: turnIfHeld,
      );
      if (ev > bestValue) {
        bestValue = ev;
        best = hold;
      }
    }
    return best?.$1 ?? holds.first.$1;
  }

  bool shouldBank(FarkleMatch match) {
    if (match.phase == TurnPhase.mustBank) return true;
    if (!match.canBank) return false;
    if (match.canBank &&
        match.pendingTurnTotal + match.actor.score >= match.rules.playTo) {
      return true;
    }

    final remaining = match.remainingAfterHold;
    if (remaining == 0) {
      return !match.rules.hotDiceEnabled;
    }

    final turn = match.pendingTurnTotal;
    if (match.needsOpening && turn < match.rules.onTheBoard) {
      return false;
    }

    final risk = _farkleRisk(remaining);
    final pressure = _trailingPressure(match);
    final line = _bankLine(remaining);

    if (remaining == 1 && turn >= line) return true;
    if (remaining == 2 && turn >= line) return true;
    if (remaining == 3 && turn >= line && pressure < _threeDiePressureCap) {
      return true;
    }
    if (remaining == 4 && turn >= line) return true;
    if (remaining >= 5 && turn >= line && pressure < _hotPressureCap) {
      return true;
    }

    if (pressure > _forcePressure &&
        turn >= _forceTurn &&
        remaining <= _forceRemain) {
      return true;
    }
    if (risk > _riskGate && turn >= _riskTurn) return true;
    return false;
  }

  /// One atomic policy action. Never a no-op while the seat can still move.
  AiAct step(FarkleMatch match) {
    if (match.isOver) return AiAct.none;
    switch (match.phase) {
      case TurnPhase.gameOver:
        return AiAct.none;
      case TurnPhase.handingOff:
        return match.acknowledgeHandoff() ? AiAct.passed : AiAct.none;
      case TurnPhase.farkled:
        return match.acknowledgeFarkle() ? AiAct.passed : AiAct.none;
      case TurnPhase.mustBank:
        return match.bank() ? AiAct.banked : AiAct.none;
      case TurnPhase.awaitingRoll:
        return match.roll() ? AiAct.rolled : AiAct.none;
      case TurnPhase.selecting:
        if (match.liveTossIsDead) {
          return match.bust() ? AiAct.busted : AiAct.none;
        }
        if (match.selectedLive.isEmpty) {
          _applyHold(match);
          if (match.selectedLive.isEmpty) {
            return match.bust() ? AiAct.busted : AiAct.none;
          }
          return AiAct.held;
        }
        if (shouldBank(match) && match.canBank) {
          return match.bank() ? AiAct.banked : AiAct.none;
        }
        if (match.canRoll) {
          return match.roll() ? AiAct.rolled : AiAct.none;
        }
        if (match.canBank) {
          return match.bank() ? AiAct.banked : AiAct.none;
        }
        return match.bust() ? AiAct.busted : AiAct.none;
    }
  }

  /// Drive any seating (human or Lamp) until the match is over.
  /// Used by tests and as the last-resort AI finish.
  int driveToEnd(FarkleMatch match, {int maxSteps = 20000}) {
    var n = 0;
    while (!match.isOver && n < maxSteps) {
      n++;
      final act = step(match);
      if (act != AiAct.none) continue;
      if (!_forceProgress(match)) break;
    }
    return n;
  }

  /// Play the current AI seat until a human must act or the pad closes.
  int finishSeat(FarkleMatch match, {int maxSteps = 80}) {
    var n = 0;
    while (match.actor.isAi &&
        !match.isOver &&
        match.phase != TurnPhase.handingOff &&
        n < maxSteps) {
      n++;
      final act = step(match);
      if (act != AiAct.none) continue;
      if (!_forceProgress(match)) break;
    }
    var extra = 0;
    while (match.actor.isAi &&
        !match.isOver &&
        match.phase != TurnPhase.handingOff &&
        extra < 200) {
      extra++;
      if (!_forceProgress(match)) break;
    }
    return n;
  }

  /// Always a legal action. Never Farkle a toss that still has a hold or bank.
  bool _forceProgress(FarkleMatch match) {
    if (match.isOver) return false;
    switch (match.phase) {
      case TurnPhase.gameOver:
        return false;
      case TurnPhase.handingOff:
        return match.acknowledgeHandoff();
      case TurnPhase.farkled:
        return match.acknowledgeFarkle();
      case TurnPhase.mustBank:
        return match.bank();
      case TurnPhase.awaitingRoll:
        return match.roll();
      case TurnPhase.selecting:
        if (match.liveTossIsDead) {
          return match.bust();
        }
        if (match.selectedLive.isEmpty) {
          _applyHold(match);
          if (match.selectedLive.isEmpty) {
            return match.bust();
          }
          return true;
        }
        if (match.canBank && shouldBank(match)) {
          return match.bank();
        }
        if (match.canRoll) {
          return match.roll();
        }
        if (match.canBank) {
          return match.bank();
        }
        return match.bust();
    }
  }

  void _applyHold(FarkleMatch match) {
    final live = match.liveDice;
    final picks = chooseHold(match);
    for (final index in picks) {
      if (index >= 0 && index < live.length) {
        match.toggleDie(live[index].id);
      }
    }
  }

  double _holdValue({
    required FarkleMatch match,
    required ScoreBreakdown hold,
    required int remaining,
    required int turnIfHeld,
  }) {
    var value = hold.points.toDouble();

    if (remaining == 0 && match.rules.hotDiceEnabled) {
      value += switch (temper) {
        AiTemper.cozy => 240,
        AiTemper.steady => 180,
        AiTemper.sharp => 120,
      };
    }
    if (remaining >= 3) {
      value +=
          remaining *
          switch (temper) {
            AiTemper.cozy => 16,
            AiTemper.steady => 12,
            AiTemper.sharp => 8,
          };
    }
    if (remaining == 1) {
      value -= switch (temper) {
        AiTemper.cozy => 80,
        AiTemper.steady => 40,
        AiTemper.sharp => 10,
      };
    }
    if (remaining >= 5) {
      value += switch (temper) {
        AiTemper.cozy => -30,
        AiTemper.steady => 0,
        AiTemper.sharp => 120,
      };
    }

    if (match.needsOpening && turnIfHeld >= match.rules.onTheBoard) {
      value += switch (temper) {
        AiTemper.cozy => 140,
        AiTemper.steady => 80,
        AiTemper.sharp => 40,
      };
    }
    if (match.actor.score + turnIfHeld >= match.rules.playTo) {
      value += 5000;
    }

    if (hold.twoTriples || hold.straight || hold.threePairs) {
      value += 200;
    }
    return value;
  }

  int _bankLine(int remaining) {
    return switch (temper) {
      AiTemper.cozy => switch (remaining) {
        1 => 150,
        2 => 200,
        3 => 300,
        4 => 450,
        _ => 700,
      },
      AiTemper.steady => switch (remaining) {
        1 => 250,
        2 => 350,
        3 => 500,
        4 => 850,
        _ => 1400,
      },
      AiTemper.sharp => switch (remaining) {
        1 => 400,
        2 => 550,
        3 => 800,
        4 => 1200,
        _ => 2000,
      },
    };
  }

  double get _threeDiePressureCap => switch (temper) {
    AiTemper.cozy => 0.95,
    AiTemper.steady => 0.7,
    AiTemper.sharp => 0.45,
  };

  double get _hotPressureCap => switch (temper) {
    AiTemper.cozy => 1.0,
    AiTemper.steady => 0.8,
    AiTemper.sharp => 0.55,
  };

  double get _forcePressure => switch (temper) {
    AiTemper.cozy => 0.4,
    AiTemper.steady => 0.85,
    AiTemper.sharp => 0.95,
  };

  int get _forceTurn => switch (temper) {
    AiTemper.cozy => 150,
    AiTemper.steady => 300,
    AiTemper.sharp => 500,
  };

  int get _forceRemain => switch (temper) {
    AiTemper.cozy => 4,
    AiTemper.steady => 3,
    AiTemper.sharp => 2,
  };

  double get _riskGate => switch (temper) {
    AiTemper.cozy => 0.35,
    AiTemper.steady => 0.45,
    AiTemper.sharp => 0.92,
  };

  int get _riskTurn => switch (temper) {
    AiTemper.cozy => 150,
    AiTemper.steady => 400,
    AiTemper.sharp => 600,
  };

  double _trailingPressure(FarkleMatch match) {
    final you = match.actor.score;
    var bestOther = 0;
    for (final p in match.players) {
      if (p.id == match.actor.id) continue;
      if (p.score > bestOther) bestOther = p.score;
    }
    final target = match.rules.playTo;
    final theirLead = (bestOther - you) / target;
    final theyAreClose = bestOther / target;
    return (theirLead + theyAreClose).clamp(0.0, 1.2);
  }

  /// Rough Farkle chance with n dice under official scoring.
  static double _farkleRisk(int n) {
    switch (n) {
      case 1:
        return 0.67;
      case 2:
        return 0.44;
      case 3:
        return 0.28;
      case 4:
        return 0.16;
      case 5:
        return 0.08;
      default:
        return 0.03;
    }
  }
}
