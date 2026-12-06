import 'match.dart';
import 'score_copy.dart';

/// Living-room short notes. One breath. Name the chair. Family table.
/// Not a chat app, not a stadium. Never the boxed-game brand.
///
/// Tone: witty, brief, warm. The table remarks; it does not commentate.
class NightTalk {
  NightTalk._();

  static String bank(String who, int amount) {
    return '${_who(who)} banks ${ScoreCopy.comma(amount)}. The pad nods.';
  }

  static String opened(String who, int amount) {
    return '${_who(who)} is on the board · ${ScoreCopy.comma(amount)}.';
  }

  static String hotDice(String who) {
    return 'Hot dice · ${_who(who)} keeps the cup.';
  }

  static String farkle(String who, {required bool sixDie, int streak = 1}) {
    if (sixDie) {
      return 'Six-die Farkle · ${_who(who)} found the rare one.';
    }
    if (streak >= 3) {
      return '${_who(who)} Farkled again. The cup is cooling.';
    }
    return '${_who(who)} Farkled. The turn walked off.';
  }

  static String lastRound(String who) {
    return '${_who(who)} hit the line. One more pour around the table.';
  }

  static String win(List<String> names) {
    final who = names.map(_who).toList();
    if (who.length >= 2) {
      return '${who.join(' and ')} share the pad';
    }
    final one = who.isEmpty ? 'This chair' : who.first;
    if (one == 'You') return 'You take the pad';
    return '$one takes the pad';
  }

  /// End-of-night / leave. One short match note. Local only.
  static String recap(
    FarkleMatch match,
    String Function(FarklePlayer) labelFor,
  ) {
    if (match.players.isEmpty) return 'The pad is closed.';
    final winners = _winners(match);
    final winLine = win([for (final p in winners) labelFor(p)]);
    final bits = <String>[winLine];

    final chase = _closestChase(match, winners);
    if (chase != null) {
      bits.add('${labelFor(chase)} closest');
    }

    FarklePlayer? bank;
    var bankPts = 0;
    for (final p in match.players) {
      if (p.bestBankThisGame > bankPts) {
        bankPts = p.bestBankThisGame;
        bank = p;
      }
    }
    if (bank != null && bankPts > 0) {
      bits.add('${labelFor(bank)} biggest bank');
    }

    FarklePlayer? miss;
    var missN = 0;
    for (final p in match.players) {
      if (p.farklesThisGame > missN) {
        missN = p.farklesThisGame;
        miss = p;
      }
    }
    if (miss != null && missN > 0) {
      bits.add('${labelFor(miss)} most Farkles');
    }

    return bits.join(' · ');
  }

  /// Mid-night leave / park. The tray still remembers.
  static String midLeave(
    FarkleMatch match,
    String Function(FarklePlayer) labelFor,
  ) {
    if (match.players.isEmpty) return 'The tray remembers this sitting.';
    FarklePlayer lead = match.players.first;
    for (final p in match.players) {
      if (p.score > lead.score) lead = p;
    }
    FarklePlayer? chase;
    for (final p in match.players) {
      if (p.id == lead.id) continue;
      if (chase == null || p.score > chase.score) chase = p;
    }
    if (chase == null || lead.score == chase.score) {
      return 'The tray remembers · still even.';
    }
    return 'Parked · ${labelFor(lead)} leads by ${ScoreCopy.comma(lead.score - chase.score)}.';
  }

  static String _who(String raw) {
    final n = raw.trim();
    if (n.isEmpty) return 'This chair';
    if (n.toLowerCase() == 'you') return 'You';
    return n;
  }

  static List<FarklePlayer> _winners(FarkleMatch match) {
    final ids = match.winnerIds.isEmpty && match.winnerId != null
        ? [match.winnerId!]
        : match.winnerIds;
    final out = <FarklePlayer>[
      for (final id in ids)
        for (final p in match.players)
          if (p.id == id) p,
    ];
    if (out.isNotEmpty) return out;
    var best = -1;
    for (final p in match.players) {
      if (p.score > best) best = p.score;
    }
    return [
      for (final p in match.players)
        if (p.score == best) p,
    ];
  }

  static FarklePlayer? _closestChase(
    FarkleMatch match,
    List<FarklePlayer> winners,
  ) {
    final winIds = {for (final w in winners) w.id};
    FarklePlayer? chase;
    for (final p in match.players) {
      if (winIds.contains(p.id)) continue;
      if (chase == null || p.score > chase.score) chase = p;
    }
    return chase;
  }
}

/// Snapshot so the session can speak once per beat, not every hold.
class TalkSnap {
  TalkSnap.of(FarkleMatch m)
    : scores = {for (final p in m.players) p.id: p.score},
      onBoard = {for (final p in m.players) p.id: p.onBoard},
      lastRound = m.inFinalRound,
      over = m.isOver,
      phase = m.phase,
      actorId = m.actor.id,
      turnScore = m.turnScore,
      sixDie = m.sixDieFarkle,
      streak = m.actor.consecutiveFarkles,
      hotTray =
          m.phase == TurnPhase.awaitingRoll &&
          m.turnScore > 0 &&
          m.dice.every((d) => !d.locked && d.face == null);

  final Map<String, int> scores;
  final Map<String, bool> onBoard;
  final bool lastRound;
  final bool over;
  final TurnPhase phase;
  final String actorId;
  final int turnScore;
  final bool sixDie;
  final int streak;
  final bool hotTray;

  String? bankerId(TalkSnap after) {
    for (final id in after.scores.keys) {
      final was = scores[id] ?? 0;
      final now = after.scores[id] ?? 0;
      if (now > was) return id;
    }
    return null;
  }

  int gained(TalkSnap after, String id) {
    return (after.scores[id] ?? 0) - (scores[id] ?? 0);
  }

  bool justOpened(TalkSnap after, String id) {
    return onBoard[id] != true && after.onBoard[id] == true;
  }
}
