import 'card_rng.dart';
import 'run_board.dart';
import 'run_card.dart';
import 'run_rules.dart';

enum RunPhase { play, handingOff, gameOver }

class RunPlayer {
  RunPlayer({
    required this.id,
    required this.name,
    required this.teamId,
    this.isAi = false,
    List<RunCard>? hand,
  }) : hand = hand ?? [];

  final String id;
  String name;
  final int teamId;
  bool isAi;
  final List<RunCard> hand;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'teamId': teamId,
    'isAi': isAi,
    'hand': [for (final c in hand) c.code],
  };

  factory RunPlayer.fromJson(Map<String, dynamic> json) {
    return RunPlayer(
      id: json['id'] as String,
      name: json['name'] as String,
      teamId: json['teamId'] as int,
      isAi: json['isAi'] as bool? ?? false,
      hand: [
        for (final raw in json['hand'] as List? ?? const [])
          RunCard.parse(raw.toString()),
      ],
    );
  }
}

/// Five in a row for one team. Free corners count; chips in the line lock.
class RunLine {
  const RunLine({required this.teamId, required this.cells});

  final int teamId;
  final List<BoardCoord> cells;

  Set<BoardCoord> get cellSet => cells.toSet();

  int sharedWith(RunLine other) {
    var n = 0;
    final mine = cellSet;
    for (final c in other.cells) {
      if (mine.contains(c)) n++;
    }
    return n;
  }

  bool sameCells(RunLine other) {
    if (cells.length != other.cells.length) return false;
    return cellSet.containsAll(other.cells);
  }

  Map<String, Object?> toJson() => {
    'teamId': teamId,
    'cells': [for (final c in cells) c.toJson()],
  };

  factory RunLine.fromJson(Map<String, dynamic> json) {
    return RunLine(
      teamId: json['teamId'] as int,
      cells: [
        for (final raw in json['cells'] as List)
          BoardCoord.fromJson(Map<String, dynamic>.from(raw as Map)),
      ],
    );
  }
}

/// Official Run match. Pure Dart — no Flutter.
///
/// Friend-async later carries [board] codes on the table envelope so both
/// chairs see the same picture. Offline already persists them with the match.
class RunMatch {
  RunMatch({
    required this.rules,
    required this.players,
    required List<int?> occupancy,
    required List<bool> locked,
    required List<RunCard> deck,
    required List<RunCard> discard,
    required this.currentPlayer,
    required this.phase,
    required List<RunLine> runs,
    this.winnerTeam,
    this.deadExchangedThisTurn = false,
    this.layoutLocked = false,
    RunBoard? board,
    CardRng? rng,
  }) : occupancy = List<int?>.from(occupancy),
       locked = List<bool>.from(locked),
       deck = List<RunCard>.from(deck),
       discard = List<RunCard>.from(discard),
       runs = List<RunLine>.from(runs),
       board =
           board ??
           RunBoard.fromLayout(
             rules.layout,
             rng: rng,
             custom: rules.layoutCodes,
           ),
       rng = rng ?? RandomCardRng();

  final RunRules rules;
  final List<RunPlayer> players;
  final List<int?> occupancy;
  final List<bool> locked;
  final List<RunCard> deck;
  final List<RunCard> discard;
  int currentPlayer;
  RunPhase phase;
  final List<RunLine> runs;
  int? winnerTeam;
  bool deadExchangedThisTurn;
  bool layoutLocked;
  RunBoard board;
  final CardRng rng;

  bool get isOver => phase == RunPhase.gameOver || winnerTeam != null;

  RunPlayer get actor => players[currentPlayer];

  int get actorTeam => actor.teamId;

  bool get needsHandoff {
    if (actor.isAi) return false;
    var humans = 0;
    for (final p in players) {
      if (!p.isAi) humans++;
    }
    return humans > 1;
  }

  factory RunMatch.newGame(
    RunRules rules, {
    CardRng? rng,
    List<int> aiSeats = const [],
    RunBoard? board,
  }) {
    final shuffle = rng ?? RandomCardRng();
    final deck = RunCard.twoDecks();
    _shuffleWith(deck, shuffle);
    final names = rules.playerNames;
    final lamps = aiSeats.toSet();
    final players = [
      for (var i = 0; i < rules.seatCount; i++)
        RunPlayer(
          id: 'p$i',
          name: names[i],
          teamId: rules.teamForSeat(i),
          isAi: lamps.contains(i),
        ),
    ];
    for (var deal = 0; deal < rules.handSize; deal++) {
      for (final p in players) {
        p.hand.add(deck.removeLast());
      }
    }
    final picture =
        board ??
        RunBoard.fromLayout(
          rules.layout,
          rng: shuffle,
          custom: rules.layoutCodes,
        );
    return RunMatch(
      rules: rules,
      players: players,
      occupancy: List<int?>.filled(100, null),
      locked: List<bool>.filled(100, false),
      deck: deck,
      discard: const [],
      currentPlayer: 0,
      phase: RunPhase.play,
      runs: const [],
      board: picture,
      rng: shuffle,
    );
  }

  /// Scripted table for engine tests — occupancy and hands are caller-owned.
  factory RunMatch.scripted({
    required RunRules rules,
    required List<RunPlayer> players,
    List<int?>? occupancy,
    List<bool>? locked,
    List<RunCard>? deck,
    List<RunLine>? runs,
    int currentPlayer = 0,
    RunBoard? board,
    CardRng? rng,
  }) {
    return RunMatch(
      rules: rules,
      players: players,
      occupancy: occupancy ?? List<int?>.filled(100, null),
      locked: locked ?? List<bool>.filled(100, false),
      deck: deck ?? const [],
      discard: const [],
      currentPlayer: currentPlayer,
      phase: RunPhase.play,
      runs: runs ?? const [],
      board: board,
      rng: rng,
    );
  }

  int? chipAt(BoardCoord at) {
    if (!at.inBounds) return null;
    return occupancy[at.index];
  }

  bool isLocked(BoardCoord at) => at.inBounds && locked[at.index];

  bool isOpen(BoardCoord at) {
    if (!at.inBounds || RunBoard.isFree(at.row, at.col)) return false;
    return occupancy[at.index] == null;
  }

  bool ownedBy(BoardCoord at, int teamId) {
    if (!at.inBounds) return false;
    if (RunBoard.isFree(at.row, at.col)) return true;
    return occupancy[at.index] == teamId;
  }

  bool isDead(RunCard card) {
    if (card.isJack) return false;
    final spots = board.squaresFor(card);
    if (spots.length < 2) return true;
    return spots.every((c) => occupancy[c.index] != null);
  }

  bool get hasDeadInHand => actor.hand.any(isDead);

  List<BoardCoord> legalPlaces(RunCard card) {
    if (card.isOneEyed) return const [];
    if (card.isTwoEyed) {
      return [
        for (final square in board.squares)
          if (!square.isFree && occupancy[square.at.index] == null) square.at,
      ];
    }
    return [
      for (final at in board.squaresFor(card))
        if (occupancy[at.index] == null) at,
    ];
  }

  List<BoardCoord> legalRemoves(RunCard card) {
    if (!card.isOneEyed) return const [];
    return [
      for (final square in board.squares)
        if (!square.isFree &&
            occupancy[square.at.index] != null &&
            occupancy[square.at.index] != actorTeam &&
            !locked[square.at.index])
          square.at,
    ];
  }

  /// Squares the held card may play right now. Matching faces that are
  /// occupied, locked, or otherwise illegal stay dark — same idea as
  /// Farkle only glowing a legal hold.
  List<BoardCoord> legalMoves(RunCard card) {
    if (phase != RunPhase.play || isOver) return const [];
    if (!actor.hand.contains(card)) return const [];
    if (card.isOneEyed) return List<BoardCoord>.of(legalRemoves(card));
    return List<BoardCoord>.of(legalPlaces(card));
  }

  bool get hasLegalPlay {
    for (final card in actor.hand) {
      if (legalPlaces(card).isNotEmpty) return true;
      if (legalRemoves(card).isNotEmpty) return true;
    }
    return false;
  }

  bool canExchange(RunCard card) {
    if (phase != RunPhase.play || isOver) return false;
    if (!actor.hand.contains(card) || !isDead(card)) return false;
    if (!deadExchangedThisTurn) return true;
    return !hasLegalPlay;
  }

  bool exchangeDead(RunCard card) {
    if (!canExchange(card)) return false;
    _takeFromHand(actor, card);
    discard.add(card);
    deadExchangedThisTurn = true;
    layoutLocked = true;
    _drawInto(actor);
    return true;
  }

  bool playCard(RunCard card, BoardCoord target) {
    if (phase != RunPhase.play || isOver) return false;
    if (!actor.hand.contains(card)) return false;
    if (card.isOneEyed) return removeChip(card, target);
    final spots = legalPlaces(card);
    if (!spots.any((c) => c == target)) return false;
    _takeFromHand(actor, card);
    discard.add(card);
    occupancy[target.index] = actorTeam;
    layoutLocked = true;
    _collectRuns(actorTeam, focus: target);
    _drawInto(actor);
    _afterPlay();
    return true;
  }

  bool removeChip(RunCard card, BoardCoord target) {
    if (phase != RunPhase.play || isOver) return false;
    if (!card.isOneEyed || !actor.hand.contains(card)) return false;
    if (!legalRemoves(card).any((c) => c == target)) return false;
    _takeFromHand(actor, card);
    discard.add(card);
    occupancy[target.index] = null;
    layoutLocked = true;
    _drawInto(actor);
    _afterPlay();
    return true;
  }

  bool acknowledgeHandoff() {
    if (phase != RunPhase.handingOff) return false;
    phase = RunPhase.play;
    return true;
  }

  /// Last resort when the seat has nothing legal and no dead card to trade.
  bool passStuck() {
    if (phase != RunPhase.play || isOver) return false;
    if (hasLegalPlay || hasDeadInHand) return false;
    layoutLocked = true;
    _afterPlay();
    return true;
  }

  /// Swap the picture until the first chip, trade, or pass. Occupancy empty.
  bool applyBoard(RunBoard next) {
    if (layoutLocked || isOver) return false;
    for (final chip in occupancy) {
      if (chip != null) return false;
    }
    if (!next.isLegal) return false;
    board = next;
    return true;
  }

  void _afterPlay() {
    if (isOver) {
      phase = RunPhase.gameOver;
      return;
    }
    currentPlayer = (currentPlayer + 1) % players.length;
    deadExchangedThisTurn = false;
    if (needsHandoff) {
      phase = RunPhase.handingOff;
    } else {
      phase = RunPhase.play;
    }
  }

  void _collectRuns(int teamId, {required BoardCoord focus}) {
    final windows = _windowsFor(teamId);
    final kept = <RunLine>[...runs.where((r) => r.teamId == teamId)];
    final others = [
      for (final r in runs)
        if (r.teamId != teamId) r,
    ];

    final fresh = [
      for (final w in windows)
        if (w.cellSet.contains(focus) && !_alreadyKept(kept, w)) w,
    ];

    for (final w in fresh) {
      if (_sharesAtMostOne(kept, w)) {
        kept.add(w);
        _lockLine(w);
      }
    }

    runs
      ..clear()
      ..addAll(others)
      ..addAll(kept);

    if (kept.length >= rules.runsToWin) {
      winnerTeam = teamId;
      phase = RunPhase.gameOver;
    }
  }

  bool _alreadyKept(List<RunLine> kept, RunLine next) {
    for (final k in kept) {
      if (k.sameCells(next)) return true;
    }
    return false;
  }

  bool _sharesAtMostOne(List<RunLine> kept, RunLine next) {
    for (final k in kept) {
      if (k.sharedWith(next) > 1) return false;
    }
    return true;
  }

  void _lockLine(RunLine line) {
    for (final at in line.cells) {
      if (!RunBoard.isFree(at.row, at.col)) {
        locked[at.index] = true;
      }
    }
  }

  List<RunLine> _windowsFor(int teamId) {
    const dirs = [
      BoardCoord(0, 1),
      BoardCoord(1, 0),
      BoardCoord(1, 1),
      BoardCoord(1, -1),
    ];
    final out = <RunLine>[];
    for (final d in dirs) {
      for (var r = 0; r < 10; r++) {
        for (var c = 0; c < 10; c++) {
          final cells = <BoardCoord>[];
          var ok = true;
          for (var i = 0; i < 5; i++) {
            final at = BoardCoord(r + d.row * i, c + d.col * i);
            if (!at.inBounds || !ownedBy(at, teamId)) {
              ok = false;
              break;
            }
            cells.add(at);
          }
          if (ok) {
            out.add(RunLine(teamId: teamId, cells: cells));
          }
        }
      }
    }
    return out;
  }

  void _takeFromHand(RunPlayer player, RunCard card) {
    final i = player.hand.indexOf(card);
    if (i >= 0) player.hand.removeAt(i);
  }

  void _drawInto(RunPlayer player) {
    if (deck.isEmpty) _recycleDiscards();
    if (deck.isEmpty) return;
    player.hand.add(deck.removeLast());
  }

  void _recycleDiscards() {
    if (discard.isEmpty) return;
    deck.addAll(discard);
    discard.clear();
    _shuffleWith(deck, rng);
  }

  static void _shuffleWith(List<RunCard> cards, CardRng rng) {
    for (var i = cards.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = cards[i];
      cards[i] = cards[j];
      cards[j] = tmp;
    }
  }

  int runsForTeam(int teamId) => runs.where((r) => r.teamId == teamId).length;

  Map<String, Object?> toJson() => {
    'rules': rules.toJson(),
    'players': [for (final p in players) p.toJson()],
    'occupancy': occupancy,
    'locked': locked,
    'deck': [for (final c in deck) c.code],
    'discard': [for (final c in discard) c.code],
    'currentPlayer': currentPlayer,
    'phase': phase.name,
    'runs': [for (final r in runs) r.toJson()],
    'winnerTeam': winnerTeam,
    'deadExchangedThisTurn': deadExchangedThisTurn,
    'layoutLocked': layoutLocked,
    'board': board.toJson(),
  };

  factory RunMatch.fromJson(Map<String, dynamic> json, {CardRng? rng}) {
    final rawBoard = json['board'];
    return RunMatch(
      rules: RunRules.fromJson(Map<String, dynamic>.from(json['rules'] as Map)),
      board: rawBoard is Map
          ? RunBoard.fromJson(Map<String, dynamic>.from(rawBoard))
          : null,
      players: [
        for (final raw in json['players'] as List)
          RunPlayer.fromJson(Map<String, dynamic>.from(raw as Map)),
      ],
      occupancy: [
        for (final e in json['occupancy'] as List)
          e == null ? null : (e as num).toInt(),
      ],
      locked: [for (final e in json['locked'] as List) e == true],
      deck: [
        for (final raw in json['deck'] as List) RunCard.parse(raw.toString()),
      ],
      discard: [
        for (final raw in json['discard'] as List)
          RunCard.parse(raw.toString()),
      ],
      currentPlayer: json['currentPlayer'] as int,
      phase: RunPhase.values.byName(json['phase'] as String),
      runs: [
        for (final raw in json['runs'] as List)
          RunLine.fromJson(Map<String, dynamic>.from(raw as Map)),
      ],
      winnerTeam: json['winnerTeam'] as int?,
      deadExchangedThisTurn: json['deadExchangedThisTurn'] as bool? ?? false,
      layoutLocked: json['layoutLocked'] as bool? ?? !_looksFresh(json),
      rng: rng,
    );
  }

  static bool _looksFresh(Map<String, dynamic> json) {
    if ((json['currentPlayer'] as int? ?? 0) != 0) return false;
    if (json['deadExchangedThisTurn'] == true) return false;
    final occ = json['occupancy'];
    if (occ is List) {
      for (final e in occ) {
        if (e != null) return false;
      }
    }
    return true;
  }
}
