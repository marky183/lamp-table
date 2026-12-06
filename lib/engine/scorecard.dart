import 'house_rules.dart';
import 'match.dart';

enum ScorecardMark { bank, farkle }

/// One posted chair on a physical-dice night.
class ScorecardTurn {
  const ScorecardTurn({
    required this.seat,
    required this.name,
    required this.points,
    required this.runningTotal,
    required this.mark,
    this.atMs = 0,
    this.sixDie = false,
  });

  final int seat;
  final String name;
  final int points;
  final int runningTotal;
  final ScorecardMark mark;
  final int atMs;
  final bool sixDie;

  Map<String, Object?> toJson() => {
    'seat': seat,
    'name': name,
    'points': points,
    'runningTotal': runningTotal,
    'mark': mark.name,
    'atMs': atMs,
    'sixDie': sixDie,
  };

  factory ScorecardTurn.fromJson(Map<String, dynamic> json) {
    return ScorecardTurn(
      seat: json['seat'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      points: json['points'] as int? ?? 0,
      runningTotal: json['runningTotal'] as int? ?? 0,
      mark:
          ScorecardMark.values.asNameMap()[json['mark'] as String?] ??
          ScorecardMark.bank,
      atMs: json['atMs'] as int? ?? 0,
      sixDie: json['sixDie'] as bool? ?? false,
    );
  }
}

/// A named physical-dice table. Points are typed; there is no pour here.
class ScorecardMatch {
  ScorecardMatch({
    required this.rules,
    required this.players,
    this.currentPlayer = 0,
    this.phase = TurnPhase.awaitingRoll,
    this.rulesLocked = false,
    this.winnerId,
    this.winnerIds = const [],
    this.finalCloserSeat,
    List<ScorecardTurn>? log,
  }) : log = List.of(log ?? const []);

  factory ScorecardMatch.newGame(HouseRules rules) {
    final named = rules.copyWith(
      scorecardOnly: true,
      mode: rules.mode == PlayMode.friendAsync
          ? PlayMode.passAndPlay
          : rules.mode,
    );
    final seats = named.seatCount.clamp(
      HouseRules.minPassSeats,
      HouseRules.maxPassSeats,
    );
    final names = named.playerNames;
    return ScorecardMatch(
      rules: named.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: seats,
        aiSeats: const [],
        scorecardOnly: true,
      ),
      players: [
        for (var i = 0; i < seats; i++)
          FarklePlayer(
            id: 'p$i',
            name: names[i],
            isAi: false,
            onBoard: named.alreadyOnTheBoard,
          ),
      ],
    );
  }

  HouseRules rules;
  final List<FarklePlayer> players;
  int currentPlayer;
  TurnPhase phase;
  bool rulesLocked;
  String? winnerId;
  List<String> winnerIds;
  int? finalCloserSeat;
  final List<ScorecardTurn> log;

  FarklePlayer get actor => players[currentPlayer];

  bool get isOver => phase == TurnPhase.gameOver;

  bool get inFinalRound =>
      finalCloserSeat != null && phase != TurnPhase.gameOver;

  bool get isTie => winnerIds.length > 1;

  bool get canUndo => log.isNotEmpty;

  /// Drop the last posted turn and rebuild the pad from what remains.
  bool undo() {
    if (log.isEmpty) return false;
    _replay(log.sublist(0, log.length - 1));
    return true;
  }

  bool deleteTurn(int index) {
    if (index < 0 || index >= log.length) return false;
    final next = [...log]..removeAt(index);
    _replay(next);
    return true;
  }

  /// Replace a posted bank. Farkle rows stay a delete, not a rewritten number.
  bool editTurn(int index, int points) {
    if (index < 0 || index >= log.length || points <= 0) return false;
    final turn = log[index];
    if (turn.mark != ScorecardMark.bank) return false;
    final next = [...log];
    next[index] = ScorecardTurn(
      seat: turn.seat,
      name: players[turn.seat].name,
      points: points,
      runningTotal: turn.runningTotal,
      mark: ScorecardMark.bank,
      atMs: turn.atMs,
    );
    _replay(next);
    return true;
  }

  void renameSeat(int index, String name) {
    final trimmed = name.trim();
    if (index < 0 || index >= players.length || trimmed.isEmpty) return;
    players[index].name = trimmed;
    for (var i = 0; i < log.length; i++) {
      final turn = log[i];
      if (turn.seat != index) continue;
      log[i] = ScorecardTurn(
        seat: turn.seat,
        name: trimmed,
        points: turn.points,
        runningTotal: turn.runningTotal,
        mark: turn.mark,
        atMs: turn.atMs,
        sixDie: turn.sixDie,
      );
    }
  }

  void _replay(List<ScorecardTurn> turns) {
    for (final p in players) {
      p.score = 0;
      p.onBoard = rules.alreadyOnTheBoard;
      p.consecutiveFarkles = 0;
      p.farklesThisGame = 0;
      p.sixDieFarklesThisGame = 0;
      p.hotDiceThisGame = 0;
      p.bestBankThisGame = 0;
      p.maxDeficitThisGame = 0;
    }
    currentPlayer = 0;
    phase = TurnPhase.awaitingRoll;
    rulesLocked = false;
    winnerId = null;
    winnerIds = const [];
    finalCloserSeat = null;
    log.clear();
    for (final turn in turns) {
      if (turn.seat < 0 || turn.seat >= players.length) continue;
      currentPlayer = turn.seat;
      if (turn.mark == ScorecardMark.farkle) {
        skipTurn(sixDie: turn.sixDie);
      } else {
        addScore(turn.points);
      }
    }
  }

  /// What the pad will read after [points] land on this chair.
  int previewTotal(int points) => actor.score + (points < 0 ? 0 : points);

  bool addScore(int points) {
    if (isOver || points <= 0) return false;
    actor.score += points;
    actor.onBoard = true;
    if (points > actor.bestBankThisGame) actor.bestBankThisGame = points;
    rulesLocked = true;
    _append(
      ScorecardTurn(
        seat: currentPlayer,
        name: actor.name,
        points: points,
        runningTotal: actor.score,
        mark: ScorecardMark.bank,
        atMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    noteLiveDeficits(players);
    if (actor.score >= rules.playTo) {
      if (!rules.lastRoundAfterGoal) {
        _declareWinners([actor.id]);
        return true;
      }
      if (finalCloserSeat == null) {
        _openFinalRound();
        return true;
      }
    }
    _finishTurnAdvance();
    return true;
  }

  /// Zero / Farkle / pass this chair.
  bool skipTurn({bool sixDie = false}) {
    if (isOver) return false;
    actor.farklesThisGame += 1;
    if (sixDie) actor.sixDieFarklesThisGame += 1;
    rulesLocked = true;
    _append(
      ScorecardTurn(
        seat: currentPlayer,
        name: actor.name,
        points: 0,
        runningTotal: actor.score,
        mark: ScorecardMark.farkle,
        atMs: DateTime.now().millisecondsSinceEpoch,
        sixDie: sixDie,
      ),
    );
    noteLiveDeficits(players);
    _finishTurnAdvance();
    return true;
  }

  void _append(ScorecardTurn turn) {
    log.add(turn);
  }

  void _openFinalRound() {
    final n = players.length;
    if (n <= 1) {
      _closeByHighest();
      return;
    }
    finalCloserSeat = (currentPlayer - 1 + n) % n;
    currentPlayer = (currentPlayer + 1) % n;
    phase = TurnPhase.awaitingRoll;
  }

  void _finishTurnAdvance() {
    if (finalCloserSeat != null && currentPlayer == finalCloserSeat) {
      _closeByHighest();
      return;
    }
    currentPlayer = (currentPlayer + 1) % players.length;
    phase = TurnPhase.awaitingRoll;
  }

  void _closeByHighest() {
    var best = -1;
    final tops = <FarklePlayer>[];
    for (final p in players) {
      if (p.score > best) {
        best = p.score;
        tops
          ..clear()
          ..add(p);
      } else if (p.score == best) {
        tops.add(p);
      }
    }
    _declareWinners([for (final p in tops) p.id]);
  }

  void _declareWinners(List<String> ids) {
    winnerIds = List<String>.from(ids);
    winnerId = ids.isEmpty ? null : ids.first;
    phase = TurnPhase.gameOver;
  }

  Map<String, Object?> toJson() => {
    'rules': rules.toJson(),
    'players': [for (final p in players) p.toJson()],
    'currentPlayer': currentPlayer,
    'phase': phase.name,
    'rulesLocked': rulesLocked,
    'winnerId': winnerId,
    'winnerIds': winnerIds,
    'finalCloserSeat': finalCloserSeat,
    'log': [for (final t in log) t.toJson()],
    'kind': 'scorecard',
  };

  factory ScorecardMatch.fromJson(Map<String, dynamic> json) {
    final rules = HouseRules.fromJson(
      Map<String, dynamic>.from(json['rules'] as Map),
    );
    final rawLog = json['log'];
    return ScorecardMatch(
      rules: rules.copyWith(scorecardOnly: true),
      players: [
        for (final e in json['players'] as List)
          FarklePlayer.fromJson(Map<String, dynamic>.from(e as Map)),
      ],
      currentPlayer: json['currentPlayer'] as int? ?? 0,
      phase:
          TurnPhase.values.asNameMap()[json['phase'] as String?] ??
          TurnPhase.awaitingRoll,
      rulesLocked: json['rulesLocked'] as bool? ?? false,
      winnerId: json['winnerId'] as String?,
      winnerIds: [
        if (json['winnerIds'] is List)
          for (final e in json['winnerIds'] as List) e.toString()
        else if (json['winnerId'] is String)
          json['winnerId'] as String,
      ],
      finalCloserSeat: json['finalCloserSeat'] as int?,
      log: [
        if (rawLog is List)
          for (final e in rawLog)
            if (e is Map) ScorecardTurn.fromJson(Map<String, dynamic>.from(e)),
      ],
    );
  }
}
