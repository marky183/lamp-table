import 'dice_rng.dart';
import 'house_rules.dart';
import 'scoring.dart';

enum TurnPhase {
  awaitingRoll,
  selecting,
  mustBank,
  farkled,
  handingOff,
  gameOver,
}

class TableDie {
  TableDie({
    required this.id,
    this.face,
    this.locked = false,
    this.selected = false,
  });

  final int id;
  int? face;
  bool locked;
  bool selected;

  bool get isLive => !locked;

  Map<String, Object?> toJson() => {
    'id': id,
    'face': face,
    'locked': locked,
    'selected': selected,
  };

  factory TableDie.fromJson(Map<String, dynamic> json) {
    return TableDie(
      id: json['id'] as int,
      face: json['face'] as int?,
      locked: json['locked'] as bool,
      selected: json['selected'] as bool,
    );
  }
}

class FarklePlayer {
  FarklePlayer({
    required this.id,
    required this.name,
    required this.isAi,
    this.score = 0,
    this.onBoard = false,
    this.consecutiveFarkles = 0,
    this.farklesThisGame = 0,
    this.sixDieFarklesThisGame = 0,
    this.hotDiceThisGame = 0,
    this.bestBankThisGame = 0,
    this.maxDeficitThisGame = 0,
  });

  final String id;
  String name;
  final bool isAi;
  int score;
  bool onBoard;
  int consecutiveFarkles;

  /// Living-room tally for this pad only. Folded into the Hall at close.
  int farklesThisGame;
  int sixDieFarklesThisGame;
  int hotDiceThisGame;
  int bestBankThisGame;
  int maxDeficitThisGame;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'isAi': isAi,
    'score': score,
    'onBoard': onBoard,
    'consecutiveFarkles': consecutiveFarkles,
    'farklesThisGame': farklesThisGame,
    'sixDieFarklesThisGame': sixDieFarklesThisGame,
    'hotDiceThisGame': hotDiceThisGame,
    'bestBankThisGame': bestBankThisGame,
    'maxDeficitThisGame': maxDeficitThisGame,
  };

  factory FarklePlayer.fromJson(Map<String, dynamic> json) {
    return FarklePlayer(
      id: json['id'] as String,
      name: json['name'] as String,
      isAi: json['isAi'] as bool,
      score: json['score'] as int? ?? 0,
      onBoard: json['onBoard'] as bool? ?? false,
      consecutiveFarkles: json['consecutiveFarkles'] as int? ?? 0,
      farklesThisGame: json['farklesThisGame'] as int? ?? 0,
      sixDieFarklesThisGame: json['sixDieFarklesThisGame'] as int? ?? 0,
      hotDiceThisGame: json['hotDiceThisGame'] as int? ?? 0,
      bestBankThisGame: json['bestBankThisGame'] as int? ?? 0,
      maxDeficitThisGame: json['maxDeficitThisGame'] as int? ?? 0,
    );
  }
}

/// How far each chair trails the current leader. Comeback = that gap, then a win.
void noteLiveDeficits(List<FarklePlayer> players) {
  if (players.isEmpty) return;
  var leader = 0;
  for (final p in players) {
    if (p.score > leader) leader = p.score;
  }
  for (final p in players) {
    final d = leader - p.score;
    if (d > p.maxDeficitThisGame) p.maxDeficitThisGame = d;
  }
}

class FarkleMatch {
  FarkleMatch({
    required this.rules,
    required this.players,
    required this.scoring,
    DiceRng? rng,
    this.currentPlayer = 0,
    this.turnScore = 0,
    this.phase = TurnPhase.awaitingRoll,
    this.rulesLocked = false,
    this.winnerId,
    this.winnerIds = const [],
    this.farkleNote,
    this.finalCloserSeat,
    this.sixDieFarkle = false,
    List<TableDie>? dice,
  }) : rng = rng ?? RandomDiceRng(),
       dice = dice ?? List.generate(6, (i) => TableDie(id: i));

  factory FarkleMatch.newGame(HouseRules rules, {DiceRng? rng}) {
    return FarkleMatch(
      rules: rules,
      players: _seatsFor(rules),
      scoring: FarkleScoring(rules),
      rng: rng,
    );
  }

  static List<FarklePlayer> _seatsFor(HouseRules rules) {
    final names = rules.playerNames;
    return [
      for (var i = 0; i < rules.seatCount; i++)
        FarklePlayer(
          id: 'p$i',
          name: names[i],
          isAi: rules.seatIsAi(i),
          onBoard: rules.alreadyOnTheBoard,
        ),
    ];
  }

  HouseRules rules;
  final List<FarklePlayer> players;
  FarkleScoring scoring;
  DiceRng rng;

  int currentPlayer;
  int turnScore;
  TurnPhase phase;
  bool rulesLocked;
  String? winnerId;
  List<String> winnerIds;
  String? farkleNote;

  /// Seat who still takes the last turn of the rebuttal lap, if any.
  int? finalCloserSeat;
  bool sixDieFarkle;
  final List<TableDie> dice;

  bool get inFinalRound =>
      finalCloserSeat != null && phase != TurnPhase.gameOver;

  bool get isTie => winnerIds.length > 1;

  FarklePlayer get actor => players[currentPlayer];

  bool get isOver => phase == TurnPhase.gameOver;

  List<TableDie> get liveDice => dice.where((d) => d.isLive).toList();

  List<TableDie> get selectedLive =>
      dice.where((d) => d.selected && d.isLive).toList();

  ScoreBreakdown get selectionScore {
    final faces = selectedLive.map((d) => d.face).whereType<int>();
    return scoring.scoreHold(faces);
  }

  int get pendingTurnTotal =>
      turnScore + (selectionScore.valid ? selectionScore.points : 0);

  /// Points on the dice just rolled that are held *this toss*. Locked
  /// dice from earlier in the turn are not in [selectionScore].
  int get thisTossPoints => phase == TurnPhase.selecting && selectionScore.valid
      ? selectionScore.points
      : 0;

  bool get canRoll {
    if (phase == TurnPhase.awaitingRoll) return true;
    if (phase == TurnPhase.selecting) {
      if (!selectionScore.valid) return false;
      if (liveDice.length > selectedLive.length) return true;
      if (selectedLive.length == liveDice.length && rules.hotDiceEnabled) {
        return true;
      }
      // All six held, hot dice off, under the opening — ROLL commits the failed open.
      if (selectedLive.length == liveDice.length &&
          !_meetsOpening(pendingTurnTotal)) {
        return true;
      }
    }
    return false;
  }

  bool get canBank {
    if (phase == TurnPhase.mustBank) return _meetsOpening(pendingTurnTotal);
    if (phase != TurnPhase.selecting) return false;
    if (!selectionScore.valid) return false;
    return _meetsOpening(pendingTurnTotal);
  }

  bool _meetsOpening(int total) {
    if (total <= 0) return false;
    if (!actor.onBoard && total < rules.onTheBoard) return false;
    return true;
  }

  bool get needsOpening => !actor.onBoard && rules.onTheBoard > 0;

  int get remainingAfterHold => liveDice.length - selectedLive.length;

  /// True when the live toss is in [TurnPhase.selecting] with nothing to hold.
  /// That state must Farkle — never sit on a live ROLL / HOLD.
  bool get liveTossIsDead {
    if (phase != TurnPhase.selecting) return false;
    final live = liveDice;
    if (live.isEmpty) return true;
    final faces = <int>[];
    for (final d in live) {
      if (d.face == null) return false;
      faces.add(d.face!);
    }
    return scoring.legalHolds(faces).isEmpty;
  }

  /// Host may retune the pad until the first die hits. After that, no.
  bool applyUnlockedRules(HouseRules next) {
    if (rulesLocked) return false;
    if (phase != TurnPhase.awaitingRoll) return false;
    if (turnScore != 0 || currentPlayer != 0) return false;
    if (dice.any((d) => d.face != null || d.locked || d.selected)) return false;

    final seatingChanged = !rules.sameSeating(next);

    rules = next;
    scoring = FarkleScoring(next);

    if (seatingChanged) {
      players
        ..clear()
        ..addAll(_seatsFor(next));
      currentPlayer = 0;
    } else {
      final names = next.playerNames;
      for (var i = 0; i < players.length && i < names.length; i++) {
        players[i].name = names[i];
        players[i].onBoard = next.alreadyOnTheBoard;
      }
    }
    return true;
  }

  /// Live dice that belong to at least one legal hold — the ones to tap.
  Set<int> get scoringLiveIds {
    if (phase != TurnPhase.selecting) return const {};
    final live = liveDice;
    final faces = <int>[];
    for (final d in live) {
      if (d.face == null) return const {};
      faces.add(d.face!);
    }
    final ids = <int>{};
    for (final hold in scoring.legalHolds(faces)) {
      for (final i in hold.$1) {
        ids.add(live[i].id);
      }
    }
    return ids;
  }

  /// Selected live dice that are not in a highest-scoring legal subset.
  /// Empty when nothing is selected or the hold already scores.
  Set<int> get problemHoldIds {
    if (phase != TurnPhase.selecting) return const {};
    final selected = selectedLive;
    if (selected.isEmpty) return const {};
    if (selectionScore.valid) return const {};
    final faces = <int>[];
    for (final d in selected) {
      if (d.face == null) return selected.map((d) => d.id).toSet();
      faces.add(d.face!);
    }
    final holds = scoring.legalHolds(faces);
    if (holds.isEmpty) return selected.map((d) => d.id).toSet();
    holds.sort((a, b) => b.$2.points.compareTo(a.$2.points));
    final keep = holds.first.$1.toSet();
    final out = <int>{};
    for (var i = 0; i < selected.length; i++) {
      if (!keep.contains(i)) out.add(selected[i].id);
    }
    return out;
  }

  List<int> get problemHoldFaces {
    final ids = problemHoldIds;
    final out = <int>[];
    for (final d in selectedLive) {
      if (ids.contains(d.id) && d.face != null) out.add(d.face!);
    }
    return out;
  }

  int get openingShortfall {
    if (!needsOpening) return 0;
    final have = pendingTurnTotal;
    if (have >= rules.onTheBoard) return 0;
    return rules.onTheBoard - have;
  }

  /// ROLL until a legal hold exists; then ROLL REST when leftover dice remain.
  String get rollLabel {
    if (phase == TurnPhase.selecting &&
        selectionScore.valid &&
        remainingAfterHold > 0) {
      return 'ROLL REST';
    }
    return 'ROLL';
  }

  String get holdCaption {
    if (phase == TurnPhase.farkled) {
      if (sixDieFarkle) {
        return 'A six-die Farkle — the rarest of all Farkles!';
      }
      return farkleNote ?? 'Farkle · the turn is gone';
    }
    if (phase == TurnPhase.mustBank) {
      return 'All six scored · bank ${_comma(pendingTurnTotal)}';
    }
    if (phase == TurnPhase.awaitingRoll) {
      if (turnScore > 0 && dice.every((d) => !d.locked && d.face == null)) {
        return 'Hot dice · roll all six again';
      }
      return turnScore == 0
          ? 'Shake or roll to start the turn'
          : 'Roll the rest · ${_comma(turnScore)} sitting';
    }
    if (phase == TurnPhase.selecting) {
      final hold = selectionScore;
      if (!hold.valid) {
        if (selectedLive.isEmpty) {
          return needsOpening
              ? 'Tap dice that score · ${_comma(rules.onTheBoard)} to open'
              : 'Tap dice that score';
        }
        return _badHoldCaption(problemHoldFaces);
      }
      final rest = remainingAfterHold;
      final short = openingShortfall;
      if (rest == 0 && rules.hotDiceEnabled) {
        return '${hold.labels.join(' · ')} · hot dice if you roll';
      }
      if (rest == 0 && short > 0) {
        return '${hold.labels.join(' · ')} · need ${_comma(rules.onTheBoard)} to open';
      }
      if (rest == 0) {
        return '${hold.labels.join(' · ')} · bank them';
      }
      if (short > 0) {
        return '${hold.labels.join(' · ')} · ${_comma(short)} more to open · roll the rest';
      }
      if (canBank) {
        return '${hold.labels.join(' · ')} · bank ${_comma(pendingTurnTotal)} or roll the rest';
      }
      return '${hold.labels.join(' · ')} · roll the rest';
    }
    return '';
  }

  static String _badHoldCaption(List<int> faces) {
    if (faces.isEmpty) return 'That hold does not score · tap a die off';
    final named = _nameProblemFaces(faces);
    final them = faces.length == 1 ? 'it' : 'them';
    return '$named — tap $them off';
  }

  static String _nameProblemFaces(List<int> faces) {
    final sorted = List<int>.from(faces)..sort();
    if (sorted.length == 1) return "The ${sorted.first} doesn't score";
    if (sorted.toSet().length == 1) {
      return "Those ${sorted.first}s don't score";
    }
    if (sorted.length == 2) {
      return "The ${sorted[0]} and ${sorted[1]} don't score";
    }
    final head = sorted.sublist(0, sorted.length - 1).join(', ');
    return "The $head, and ${sorted.last} don't score";
  }

  /// How many faces the next [roll] will consume, or 0 if a roll cannot toss.
  int get upcomingRollSize {
    if (phase == TurnPhase.selecting) {
      if (!selectionScore.valid) return 0;
      final rest = remainingAfterHold;
      if (rest == 0) {
        return rules.hotDiceEnabled ? 6 : 0;
      }
      return rest;
    }
    if (phase == TurnPhase.awaitingRoll) {
      return liveDice.length;
    }
    return 0;
  }

  /// Draw faces from [rng] for a coming toss. Transport replays these.
  List<int>? takeRollFaces() {
    final n = upcomingRollSize;
    if (n <= 0) return null;
    return [for (var i = 0; i < n; i++) rng.nextFace()];
  }

  /// Roll live dice. Commits a valid hold first when coming from [selecting].
  ///
  /// When [faces] is set, those values are the toss (same engine online).
  bool roll({List<int>? faces}) {
    if (phase == TurnPhase.selecting) {
      if (!selectionScore.valid) return false;
      if (!_commitHold()) return false;
      if (phase == TurnPhase.farkled) return true;
      if (phase == TurnPhase.mustBank) return false;
      if (phase == TurnPhase.awaitingRoll &&
          dice.every((d) => !d.locked && d.face == null)) {
        // Hot dice: player must roll the fresh six.
      }
    }
    if (phase != TurnPhase.awaitingRoll && phase != TurnPhase.selecting) {
      return false;
    }

    final rolling = dice.where((d) => d.isLive).toList();
    if (rolling.isEmpty) return false;
    if (faces != null && faces.length != rolling.length) return false;

    for (var i = 0; i < rolling.length; i++) {
      rolling[i].face = faces != null ? faces[i] : rng.nextFace();
      rolling[i].selected = false;
    }
    rulesLocked = true;

    final tossed = rolling.map((d) => d.face!).toList();
    if (!scoring.rollHasScore(tossed) || scoring.legalHolds(tossed).isEmpty) {
      _applyFarkle(sixDie: rolling.length == 6);
      return true;
    }
    phase = TurnPhase.selecting;
    if (liveTossIsDead) {
      _applyFarkle(sixDie: rolling.length == 6);
    }
    return true;
  }

  bool toggleDie(int id) {
    if (phase != TurnPhase.selecting) return false;
    final die = dice.firstWhere(
      (d) => d.id == id,
      orElse: () => TableDie(id: -1),
    );
    if (die.id < 0 || die.locked || die.face == null) return false;
    die.selected = !die.selected;
    return true;
  }

  bool bank() {
    if (!canBank) return false;
    if (phase == TurnPhase.selecting) {
      final hold = selectionScore;
      if (!hold.valid) return false;
      turnScore += hold.points;
      for (final die in selectedLive) {
        die.locked = true;
        die.selected = false;
      }
    }
    final gained = turnScore;
    actor.score += gained;
    actor.onBoard = true;
    actor.consecutiveFarkles = 0;
    if (gained > actor.bestBankThisGame) actor.bestBankThisGame = gained;
    turnScore = 0;
    farkleNote = null;
    sixDieFarkle = false;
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

  bool acknowledgeFarkle() {
    if (phase != TurnPhase.farkled) return false;
    sixDieFarkle = false;
    _finishTurnAdvance();
    return true;
  }

  /// Safety hatch if a roll is live but has no legal hold.
  bool bust() {
    if (phase != TurnPhase.selecting && phase != TurnPhase.awaitingRoll) {
      return false;
    }
    _applyFarkle();
    return true;
  }

  bool acknowledgeHandoff() {
    if (phase != TurnPhase.handingOff) return false;
    _beginTurn();
    return true;
  }

  void _applyFarkle({bool sixDie = false}) {
    turnScore = 0;
    sixDieFarkle = sixDie;
    actor.consecutiveFarkles += 1;
    actor.farklesThisGame += 1;
    if (sixDie) actor.sixDieFarklesThisGame += 1;
    var penalty = 0;
    switch (rules.farklePenalty) {
      case FarklePenalty.loseTurn:
        break;
      case FarklePenalty.minus500:
        penalty = 500;
        break;
      case FarklePenalty.thirdMinus1000:
        if (actor.consecutiveFarkles >= 3) {
          penalty = 1000;
          actor.consecutiveFarkles = 0;
        }
    }
    if (penalty > 0) {
      actor.score = actor.score - penalty;
      if (actor.score < 0) actor.score = 0;
    }
    farkleNote = sixDie
        ? 'A six-die Farkle — the rarest of all Farkles!'
        : penalty > 0
        ? 'Farkle · −${_comma(penalty)} from the pad'
        : 'Farkle · the turn is gone';
    phase = TurnPhase.farkled;
    for (final die in dice) {
      die.selected = false;
    }
    noteLiveDeficits(players);
  }

  bool _commitHold() {
    final hold = selectionScore;
    if (!hold.valid) return false;
    turnScore += hold.points;
    for (final die in selectedLive) {
      die.locked = true;
      die.selected = false;
    }
    if (dice.every((d) => d.locked)) {
      if (rules.hotDiceEnabled) {
        actor.hotDiceThisGame += 1;
        for (final die in dice) {
          die.locked = false;
          die.selected = false;
          die.face = null;
        }
        phase = TurnPhase.awaitingRoll;
      } else if (!_meetsOpening(turnScore)) {
        // All six scored but the opening stays shut and nothing is left to roll.
        farkleNote =
            'Need ${_comma(rules.onTheBoard)} to open · the turn is gone';
        turnScore = 0;
        phase = TurnPhase.farkled;
        for (final die in dice) {
          die.selected = false;
        }
      } else {
        phase = TurnPhase.mustBank;
      }
    } else {
      phase = TurnPhase.awaitingRoll;
    }
    return true;
  }

  void _openFinalRound() {
    final n = players.length;
    if (n <= 1) {
      _closeByHighest();
      return;
    }
    finalCloserSeat = (currentPlayer - 1 + n) % n;
    farkleNote = null;
    _passToNext();
  }

  void _finishTurnAdvance() {
    if (finalCloserSeat != null && currentPlayer == finalCloserSeat) {
      _closeByHighest();
      return;
    }
    _passToNext();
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
    if (tops.isEmpty) {
      _declareWinners([actor.id]);
      return;
    }
    _declareWinners([for (final p in tops) p.id]);
  }

  void _declareWinners(List<String> ids) {
    winnerIds = List<String>.from(ids);
    winnerId = ids.isEmpty ? null : ids.first;
    phase = TurnPhase.gameOver;
  }

  void _passToNext() {
    currentPlayer = (currentPlayer + 1) % players.length;
    final next = actor;
    if (next.isAi) {
      _beginTurn();
      return;
    }
    if (rules.mode == PlayMode.passAndPlay &&
        players.where((p) => !p.isAi).length > 1) {
      phase = TurnPhase.handingOff;
      _resetDiceSoft();
      turnScore = 0;
      farkleNote = null;
      return;
    }
    _beginTurn();
  }

  void _beginTurn() {
    turnScore = 0;
    farkleNote = null;
    phase = TurnPhase.awaitingRoll;
    for (final die in dice) {
      die.locked = false;
      die.selected = false;
      die.face = null;
    }
  }

  void _resetDiceSoft() {
    for (final die in dice) {
      die.locked = false;
      die.selected = false;
    }
  }

  static String _comma(int n) {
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

  Map<String, Object?> toJson() => {
    'rules': rules.toJson(),
    'players': players.map((p) => p.toJson()).toList(),
    'currentPlayer': currentPlayer,
    'turnScore': turnScore,
    'phase': phase.name,
    'rulesLocked': rulesLocked,
    'winnerId': winnerId,
    'winnerIds': winnerIds,
    'farkleNote': farkleNote,
    'finalCloserSeat': finalCloserSeat,
    'sixDieFarkle': sixDieFarkle,
    'dice': dice.map((d) => d.toJson()).toList(),
  };

  factory FarkleMatch.fromJson(Map<String, dynamic> json, {DiceRng? rng}) {
    final rules = HouseRules.fromJson(
      Map<String, dynamic>.from(json['rules'] as Map),
    );
    return FarkleMatch(
      rules: rules,
      players: (json['players'] as List)
          .map(
            (e) => FarklePlayer.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      scoring: FarkleScoring(rules),
      rng: rng,
      currentPlayer: json['currentPlayer'] as int,
      turnScore: json['turnScore'] as int,
      phase: TurnPhase.values.byName(json['phase'] as String),
      rulesLocked: json['rulesLocked'] as bool,
      winnerId: json['winnerId'] as String?,
      winnerIds: [
        if (json['winnerIds'] is List)
          for (final e in json['winnerIds'] as List) e.toString()
        else if (json['winnerId'] is String)
          json['winnerId'] as String,
      ],
      farkleNote: json['farkleNote'] as String?,
      finalCloserSeat: json['finalCloserSeat'] as int?,
      sixDieFarkle: json['sixDieFarkle'] as bool? ?? false,
      dice: (json['dice'] as List)
          .map((e) => TableDie.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    )..repairDeadToss();
  }

  /// Saved games from older builds could sit on a leftover toss with no hold.
  bool repairDeadToss() {
    if (!liveTossIsDead) return false;
    _applyFarkle();
    return true;
  }
}
