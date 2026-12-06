import '../engine/match.dart';
import '../engine/score_copy.dart';
import 'roster.dart';

/// One closed pad, kept on a chair's plaque.
class MatchSlip {
  const MatchSlip({
    required this.atMs,
    required this.note,
    required this.won,
    required this.scorecard,
    required this.score,
    this.matchId = '',
  });

  final int atMs;
  final String note;
  final bool won;
  final bool scorecard;
  final int score;
  final String matchId;

  Map<String, Object?> toJson() => {
    'atMs': atMs,
    'note': note,
    'won': won,
    'scorecard': scorecard,
    'score': score,
    'matchId': matchId,
  };

  factory MatchSlip.fromJson(Map<String, dynamic> json) {
    return MatchSlip(
      atMs: json['atMs'] as int? ?? 0,
      note: json['note'] as String? ?? '',
      won: json['won'] as bool? ?? false,
      scorecard: json['scorecard'] as bool? ?? false,
      score: json['score'] as int? ?? 0,
      matchId: json['matchId'] as String? ?? '',
    );
  }
}

/// Living-room career for one named chair.
class CareerStats {
  CareerStats({
    required this.id,
    required this.name,
    this.games = 0,
    this.wins = 0,
    this.farkles = 0,
    this.sixDieFarkles = 0,
    this.hotDice = 0,
    this.bestBank = 0,
    this.bestComeback = 0,
    this.lastScore = 0,
    List<MatchSlip>? recent,
  }) : recent = List.of(recent ?? const []);

  final String id;
  String name;
  int games;
  int wins;
  int farkles;
  int sixDieFarkles;
  int hotDice;
  int bestBank;
  int bestComeback;
  int lastScore;
  final List<MatchSlip> recent;

  static const maxSlips = 12;

  double get avgFarkles => games == 0 ? 0 : farkles / games;

  MatchSlip? get lastMatch => recent.isEmpty ? null : recent.last;

  void addSlip(MatchSlip slip) {
    recent.add(slip);
    if (recent.length > maxSlips) {
      recent.removeRange(0, recent.length - maxSlips);
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'games': games,
    'wins': wins,
    'farkles': farkles,
    'sixDieFarkles': sixDieFarkles,
    'hotDice': hotDice,
    'bestBank': bestBank,
    'bestComeback': bestComeback,
    'lastScore': lastScore,
    'recent': [for (final s in recent) s.toJson()],
  };

  factory CareerStats.fromJson(Map<String, dynamic> json) {
    final raw = json['recent'];
    return CareerStats(
      id: json['id'] as String? ?? ChairId.you,
      name: json['name'] as String? ?? 'You',
      games: json['games'] as int? ?? 0,
      wins: json['wins'] as int? ?? 0,
      farkles: json['farkles'] as int? ?? 0,
      sixDieFarkles: json['sixDieFarkles'] as int? ?? 0,
      hotDice: json['hotDice'] as int? ?? 0,
      bestBank: json['bestBank'] as int? ?? 0,
      bestComeback: json['bestComeback'] as int? ?? 0,
      lastScore: json['lastScore'] as int? ?? 0,
      recent: [
        if (raw is List)
          for (final row in raw)
            if (row is Map) MatchSlip.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }
}

/// Hall of Fame book. Every named human (and Lamp) on this phone.
class CareerBook {
  CareerBook({
    Map<String, CareerStats>? byId,
    Set<String>? recordedMatchIds,
    this.tableGames = 0,
    this.tableFarkles = 0,
  }) : byId = Map.of(byId ?? const {}),
       recordedMatchIds = {...?recordedMatchIds};

  final Map<String, CareerStats> byId;
  final Set<String> recordedMatchIds;
  int tableGames;
  int tableFarkles;

  static const maxRecordedIds = 80;

  double get avgFarklesPerGame =>
      tableGames == 0 ? 0 : tableFarkles / tableGames;

  List<CareerStats> get everyone {
    final list = byId.values.toList();
    list.sort((a, b) {
      final w = b.wins.compareTo(a.wins);
      if (w != 0) return w;
      return b.games.compareTo(a.games);
    });
    return list;
  }

  CareerStats? leaderBy(int Function(CareerStats s) key) {
    CareerStats? best;
    var bestV = 0;
    for (final s in byId.values) {
      final v = key(s);
      if (v > bestV) {
        bestV = v;
        best = s;
      }
    }
    return best;
  }

  bool alreadyRecorded(String matchId) =>
      matchId.isNotEmpty && recordedMatchIds.contains(matchId);

  CareerStats chair(String id, String name) {
    return byId.putIfAbsent(id, () => CareerStats(id: id, name: name));
  }

  /// Fold a finished dice or scorecard pad. Same [matchId] is a no-op.
  void foldMatch({
    required List<FarklePlayer> players,
    required List<String> winnerIds,
    required bool scorecard,
    required String youName,
    required PlayerRoster roster,
    String matchId = '',
  }) {
    if (players.isEmpty) return;
    if (alreadyRecorded(matchId)) return;
    if (matchId.isNotEmpty) {
      recordedMatchIds.add(matchId);
      if (recordedMatchIds.length > maxRecordedIds) {
        final extra = recordedMatchIds.length - maxRecordedIds;
        recordedMatchIds.removeAll(recordedMatchIds.take(extra).toList());
      }
    }

    final winners = winnerIds.toSet();
    if (winners.isEmpty) {
      var best = -1;
      for (final p in players) {
        if (p.score > best) best = p.score;
      }
      for (final p in players) {
        if (p.score == best) winners.add(p.id);
      }
    }

    final ranked = List<FarklePlayer>.from(players)
      ..sort((a, b) => b.score.compareTo(a.score));

    tableGames += 1;
    var gameFarkles = 0;
    final at = DateTime.now().millisecondsSinceEpoch;
    final kind = scorecard ? 'scorecard' : 'dice';

    for (final p in players) {
      gameFarkles += p.farklesThisGame;
      final display = _displayName(p, youName: youName);
      final id = p.isAi ? ChairId.lamp : roster.remember(display).id;
      final won = winners.contains(p.id);
      final stats = chair(id, display);
      stats.name = display;
      stats.games += 1;
      if (won) stats.wins += 1;
      stats.farkles += p.farklesThisGame;
      stats.sixDieFarkles += p.sixDieFarklesThisGame;
      stats.hotDice += p.hotDiceThisGame;
      if (p.bestBankThisGame > stats.bestBank) {
        stats.bestBank = p.bestBankThisGame;
      }
      if (won && p.maxDeficitThisGame > stats.bestComeback) {
        stats.bestComeback = p.maxDeficitThisGame;
      }
      stats.lastScore = p.score;

      final place = ranked.indexWhere((o) => o.id == p.id) + 1;
      final placeWord = won
          ? (winners.length > 1 ? 'Shared' : 'Won')
          : switch (place) {
              2 => '2nd',
              3 => '3rd',
              _ => '${place}th',
            };
      final farkleBit = p.farklesThisGame == 0
          ? ''
          : p.farklesThisGame == 1
          ? ' · one Farkle'
          : ' · ${p.farklesThisGame} Farkles';
      stats.addSlip(
        MatchSlip(
          atMs: at,
          note: '$placeWord · ${ScoreCopy.comma(p.score)} · $kind$farkleBit',
          won: won,
          scorecard: scorecard,
          score: p.score,
          matchId: matchId,
        ),
      );
    }
    tableFarkles += gameFarkles;
  }

  /// Drop a pad that was folded, then undone before the next deal.
  void retractMatch({
    required List<FarklePlayer> players,
    required List<String> winnerIds,
    required String youName,
    required PlayerRoster roster,
    String matchId = '',
  }) {
    if (matchId.isEmpty || !recordedMatchIds.remove(matchId)) return;
    if (tableGames > 0) tableGames -= 1;
    final winners = winnerIds.toSet();
    var gameFarkles = 0;
    for (final p in players) {
      gameFarkles += p.farklesThisGame;
      final display = _displayName(p, youName: youName);
      final id = p.isAi ? ChairId.lamp : ChairId.slug(display);
      final known = roster.byId(id);
      final stats = byId[known?.id ?? id];
      if (stats == null) continue;
      if (stats.games > 0) stats.games -= 1;
      if (winners.contains(p.id) && stats.wins > 0) stats.wins -= 1;
      stats.farkles = (stats.farkles - p.farklesThisGame).clamp(0, 1 << 30);
      stats.sixDieFarkles = (stats.sixDieFarkles - p.sixDieFarklesThisGame)
          .clamp(0, 1 << 30);
      stats.hotDice = (stats.hotDice - p.hotDiceThisGame).clamp(0, 1 << 30);
      stats.recent.removeWhere((s) => s.matchId == matchId);
      stats.lastScore = stats.recent.isEmpty ? 0 : stats.recent.last.score;
    }
    tableFarkles = (tableFarkles - gameFarkles).clamp(0, 1 << 30);
  }

  static String _displayName(FarklePlayer p, {required String youName}) {
    if (p.isAi) return 'Lamp';
    final n = p.name.trim();
    if (n.isEmpty || n.toLowerCase() == 'you') {
      return youName.trim().isEmpty ? 'You' : youName.trim();
    }
    return n;
  }

  Map<String, Object?> toJson() => {
    'byId': {for (final e in byId.entries) e.key: e.value.toJson()},
    'recordedMatchIds': recordedMatchIds.toList(),
    'tableGames': tableGames,
    'tableFarkles': tableFarkles,
  };

  factory CareerBook.fromJson(Map<String, dynamic> json) {
    final raw = json['byId'];
    final ids = json['recordedMatchIds'];
    return CareerBook(
      byId: {
        if (raw is Map)
          for (final e in raw.entries)
            if (e.value is Map)
              e.key.toString(): CareerStats.fromJson(
                Map<String, dynamic>.from(e.value as Map),
              ),
      },
      recordedMatchIds: {
        if (ids is List)
          for (final e in ids) e.toString(),
      },
      tableGames: json['tableGames'] as int? ?? 0,
      tableFarkles: json['tableFarkles'] as int? ?? 0,
    );
  }
}
