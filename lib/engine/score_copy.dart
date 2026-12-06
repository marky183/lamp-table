import 'house_rules.dart';
import 'match.dart';
import 'scoring.dart';

/// Human-readable score copy for the table. Pure Dart — the UI only paints it.
class ScoreCopy {
  ScoreCopy._();

  static String comma(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  static String playToLine(FarkleMatch match) =>
      'First to ${comma(match.rules.playTo)}';

  /// Race from [from]'s banked pad. Pending this-roll is not counted.
  static String raceLine(
    FarkleMatch match,
    FarklePlayer from,
    String Function(FarklePlayer) labelFor,
  ) {
    if (match.isOver) {
      if (match.winnerIds.length > 1) {
        final names = [
          for (final id in match.winnerIds)
            for (final p in match.players)
              if (p.id == id) labelFor(p),
        ];
        if (names.length >= 2) {
          return '${names.join(' and ')} share the pad';
        }
      }
      FarklePlayer? winner;
      for (final p in match.players) {
        if (p.id == match.winnerId) winner = p;
      }
      winner ??= from;
      return '${labelFor(winner)} takes the pad';
    }
    if (match.inFinalRound) {
      return 'Last round · first to ${comma(match.rules.playTo)} already hit';
    }
    if (!from.onBoard && match.rules.onTheBoard > 0) {
      return 'Opening: need ${comma(match.rules.onTheBoard)}';
    }
    FarklePlayer? rival;
    for (final p in match.players) {
      if (p.id == from.id) continue;
      if (rival == null || p.score > rival.score) rival = p;
    }
    if (rival == null) return playToLine(match);
    final gap = from.score - rival.score;
    if (gap > 0) return 'Up ${comma(gap)}';
    if (gap < 0) {
      return 'Need ${comma(-gap)} to catch ${labelFor(rival)}';
    }
    return 'Even with ${labelFor(rival)}';
  }

  /// You vs opponent banked pads — shown on the SCORE pad from first open.
  static String standingsLine(
    FarkleMatch match,
    String Function(FarklePlayer) labelFor,
  ) {
    return match.players
        .map((p) => '${labelFor(p)} ${comma(p.score)}')
        .join('  ·  ');
  }

  static List<(String, String)> cheatRows(HouseRules rules) {
    final rows = <(String, String)>[
      ('Single 1', '100'),
      ('Single 5', '50'),
      ('Three 1s', comma(rules.threeOnes)),
      ('Three of a kind', 'face × 100'),
      ('Four / five / six', '2× / 3× / 4× the triple'),
    ];
    if (rules.straightEnabled) {
      rows.add(('Straight 1–6', comma(HouseRules.straightScore)));
    }
    if (rules.threePairsEnabled) {
      rows.add(('Three pairs', comma(HouseRules.threePairsScore)));
    }
    rows.add(('Two triples', comma(HouseRules.twoTriplesScore)));
    rows.add(('Hot dice', rules.hotDiceEnabled ? 'On' : 'Off'));
    rows.add((
      'Opening',
      rules.onTheBoard <= 0
          ? 'Already on'
          : '${comma(rules.onTheBoard)} to get on',
    ));
    rows.add(('Play to', comma(rules.playTo)));
    rows.add((
      'Last round',
      rules.lastRoundAfterGoal
          ? 'On · every other chair gets one turn'
          : 'Off · first to the line wins',
    ));
    return rows;
  }

  static List<int> liveFaces(FarkleMatch match) {
    final out = <int>[];
    for (final d in match.liveDice) {
      if (d.face != null) out.add(d.face!);
    }
    return out;
  }

  static List<int> scoringFaces(FarkleMatch match) {
    final ids = match.scoringLiveIds;
    final out = <int>[];
    for (final d in match.liveDice) {
      if (ids.contains(d.id) && d.face != null) out.add(d.face!);
    }
    return out;
  }

  static List<String> suggestedHolds(FarkleMatch match) {
    if (match.phase != TurnPhase.selecting) return const [];
    final faces = liveFaces(match);
    if (faces.isEmpty) return const [];
    final holds = match.scoring.legalHolds(faces);
    holds.sort((a, b) => b.$2.points.compareTo(a.$2.points));
    final out = <String>[];
    final seen = <String>{};
    for (final hold in holds) {
      final labels = _holdOnce(hold.$2);
      if (labels.isEmpty || !seen.add(labels)) continue;
      out.add(labels);
      if (out.length == 3) break;
    }
    return out;
  }

  /// Labels already carry the points (`1 · 100`). Never append the total again.
  static String _holdOnce(ScoreBreakdown hold) => hold.labels.join(' · ');

  static String bankNowLine(FarkleMatch match) {
    if (match.canBank) {
      return 'Bank now · ${comma(match.pendingTurnTotal)}';
    }
    if (!match.actor.onBoard && match.rules.onTheBoard > 0) {
      final short = match.openingShortfall;
      if (short > 0 && match.pendingTurnTotal > 0) {
        return 'Cannot bank yet · ${comma(short)} more to open ${comma(match.rules.onTheBoard)}';
      }
      return 'Cannot bank yet · opening ${comma(match.rules.onTheBoard)}';
    }
    if (match.phase == TurnPhase.selecting && !match.selectionScore.valid) {
      return 'Hold scoring dice before you bank';
    }
    return 'Nothing to bank';
  }

  /// Stand subtitle: this toss is only the live hold, never sitting points.
  static String standTurnLine({required int sitting, required int toss}) {
    if (toss > 0 && sitting > 0) {
      return '+${comma(toss)} this toss · ${comma(sitting)} sitting';
    }
    if (toss > 0) return '+${comma(toss)} this toss';
    if (sitting > 0) return '${comma(sitting)} sitting';
    return 'this toss —';
  }

  static String heldNowLine(FarkleMatch match) {
    final sitting = match.turnScore;
    final hold = match.selectionScore;
    final holdPts = hold.valid ? hold.points : 0;
    if (sitting == 0 && holdPts == 0) {
      return 'Nothing held';
    }
    if (holdPts == 0) {
      return '${comma(sitting)} sitting from earlier holds';
    }
    if (sitting == 0) {
      final labels = _holdOnce(hold);
      return labels.isEmpty ? '${comma(holdPts)} in this hold' : labels;
    }
    return '${comma(sitting)} sitting + ${comma(holdPts)} this hold = ${comma(match.pendingTurnTotal)}';
  }

  static ScoreBreakdown bestOnToss(FarkleMatch match) {
    final faces = liveFaces(match);
    if (faces.isEmpty) return const ScoreBreakdown.none();
    return match.scoring.bestHold(faces);
  }
}
