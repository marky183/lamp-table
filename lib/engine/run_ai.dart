import 'house_rules.dart';
import 'run_board.dart';
import 'run_card.dart';
import 'run_match.dart';

enum RunAiAct { none, exchanged, placed, removed, passed, handed }

/// One local Lamp policy for Official Run. Completes and blocks; spends
/// jacks on purpose; trades a dead card when the seat can wait.
class RunAi {
  const RunAi({this.temper = AiTemper.steady});

  final AiTemper temper;

  /// One legal action. Never a no-op while the seat can still move.
  RunAiAct step(RunMatch match) {
    if (match.isOver) return RunAiAct.none;
    if (match.phase == RunPhase.gameOver) return RunAiAct.none;
    if (match.phase == RunPhase.handingOff) {
      return match.acknowledgeHandoff() ? RunAiAct.handed : RunAiAct.none;
    }
    if (match.phase != RunPhase.play) return RunAiAct.none;

    final threat = _bestMove(match);
    final shouldTrade = _shouldExchange(match, threat);
    if (shouldTrade) {
      final dead = match.actor.hand.where(match.isDead);
      for (final card in dead) {
        if (match.exchangeDead(card)) return RunAiAct.exchanged;
      }
    }

    final move = threat ?? _bestMove(match);
    if (move != null) {
      if (move.remove) {
        return match.removeChip(move.card, move.at)
            ? RunAiAct.removed
            : RunAiAct.none;
      }
      return match.playCard(move.card, move.at)
          ? RunAiAct.placed
          : RunAiAct.none;
    }

    if (match.hasDeadInHand) {
      for (final card in match.actor.hand) {
        if (match.exchangeDead(card)) return RunAiAct.exchanged;
      }
    }
    return match.passStuck() ? RunAiAct.passed : RunAiAct.none;
  }

  int finishSeat(RunMatch match, {int maxSteps = 24}) {
    var n = 0;
    while (match.actor.isAi &&
        !match.isOver &&
        match.phase != RunPhase.handingOff &&
        n < maxSteps) {
      n++;
      if (step(match) == RunAiAct.none) break;
    }
    return n;
  }

  int driveToEnd(RunMatch match, {int maxSteps = 8000}) {
    var n = 0;
    while (!match.isOver && n < maxSteps) {
      n++;
      if (step(match) == RunAiAct.none) {
        if (match.phase == RunPhase.handingOff) {
          match.acknowledgeHandoff();
          continue;
        }
        if (!match.passStuck()) break;
      }
    }
    return n;
  }

  bool _shouldExchange(RunMatch match, _RunMove? threat) {
    if (!match.hasDeadInHand) return false;
    if (!match.hasLegalPlay) return true;
    if (threat == null) return true;
    if (threat.completes) return false;
    return switch (temper) {
      AiTemper.cozy => !threat.almost,
      AiTemper.steady => !threat.almost && !threat.blocksFour,
      AiTemper.sharp =>
        !threat.almost && !threat.blocksFour && !threat.cutsFour,
    };
  }

  _RunMove? _bestMove(RunMatch match) {
    _RunMove? best;
    for (final card in match.actor.hand) {
      if (card.isOneEyed) {
        for (final at in match.legalRemoves(card)) {
          final move = _scoreRemove(match, card, at);
          if (best == null || move.score > best.score) best = move;
        }
        continue;
      }
      for (final at in match.legalPlaces(card)) {
        final move = _scorePlace(match, card, at);
        if (best == null || move.score > best.score) best = move;
      }
    }
    return best;
  }

  _RunMove _scorePlace(RunMatch match, RunCard card, BoardCoord at) {
    final team = match.actorTeam;
    var completes = 0;
    var almost = 0;
    var build = 0;
    var block4 = 0;
    var block3 = 0;
    for (final window in OfficialBoard.fiveWindows) {
      if (!_contains(window, at)) continue;
      final mine = _fill(match, team, window, extra: at);
      if (mine >= 5) completes++;
      if (mine == 4) almost++;
      if (mine == 3) build += 3;
      if (mine == 2) build += 1;
      for (final other in _rivals(match, team)) {
        final theirs = _fill(match, other, window);
        if (theirs >= 4) block4++;
        if (theirs == 3) block3++;
      }
    }
    var score =
        completes * _completeW +
        almost * _almostW +
        build * _buildW +
        block4 * _block4W +
        block3 * _block3W;
    if (card.isJack) score -= _jackTax;
    return _RunMove(
      card: card,
      at: at,
      remove: false,
      score: score,
      completes: completes > 0,
      almost: almost > 0,
      blocksFour: block4 > 0,
    );
  }

  _RunMove _scoreRemove(RunMatch match, RunCard card, BoardCoord at) {
    final victim = match.chipAt(at);
    var cuts4 = 0;
    var cuts3 = 0;
    if (victim != null) {
      for (final window in OfficialBoard.fiveWindows) {
        if (!_contains(window, at)) continue;
        final theirs = _fill(match, victim, window);
        if (theirs >= 4) cuts4++;
        if (theirs == 3) cuts3++;
      }
    }
    var score = cuts4 * _remove4W + cuts3 * _remove3W + _removeBase;
    score -= _jackTax;
    return _RunMove(
      card: card,
      at: at,
      remove: true,
      score: score,
      cutsFour: cuts4 > 0,
    );
  }

  static bool _contains(List<BoardCoord> window, BoardCoord at) {
    for (final c in window) {
      if (c == at) return true;
    }
    return false;
  }

  static int _fill(
    RunMatch match,
    int team,
    List<BoardCoord> window, {
    BoardCoord? extra,
  }) {
    var n = 0;
    for (final c in window) {
      if (extra != null && c == extra) {
        n++;
        continue;
      }
      if (match.ownedBy(c, team)) n++;
    }
    return n;
  }

  static Iterable<int> _rivals(RunMatch match, int team) {
    final seen = <int>{};
    return [
      for (final p in match.players)
        if (p.teamId != team && seen.add(p.teamId)) p.teamId,
    ];
  }

  double get _completeW => 24000;
  double get _almostW => switch (temper) {
    AiTemper.cozy => 900,
    AiTemper.steady => 1100,
    AiTemper.sharp => 850,
  };
  double get _buildW => switch (temper) {
    AiTemper.cozy => 55,
    AiTemper.steady => 40,
    AiTemper.sharp => 28,
  };
  double get _block4W => switch (temper) {
    AiTemper.cozy => 2800,
    AiTemper.steady => 7000,
    AiTemper.sharp => 14000,
  };
  double get _block3W => switch (temper) {
    AiTemper.cozy => 90,
    AiTemper.steady => 380,
    AiTemper.sharp => 980,
  };
  double get _jackTax => switch (temper) {
    AiTemper.cozy => 1400,
    AiTemper.steady => 520,
    AiTemper.sharp => 60,
  };
  double get _remove4W => switch (temper) {
    AiTemper.cozy => 2200,
    AiTemper.steady => 6200,
    AiTemper.sharp => 13000,
  };
  double get _remove3W => switch (temper) {
    AiTemper.cozy => 50,
    AiTemper.steady => 320,
    AiTemper.sharp => 860,
  };
  double get _removeBase => switch (temper) {
    AiTemper.cozy => 4,
    AiTemper.steady => 20,
    AiTemper.sharp => 80,
  };
}

class _RunMove {
  const _RunMove({
    required this.card,
    required this.at,
    required this.remove,
    required this.score,
    this.completes = false,
    this.almost = false,
    this.blocksFour = false,
    this.cutsFour = false,
  });

  final RunCard card;
  final BoardCoord at;
  final bool remove;
  final double score;
  final bool completes;
  final bool almost;
  final bool blocksFour;
  final bool cutsFour;
}
