import '../engine/house_rules.dart';
import '../engine/match.dart';

/// One finished 10k (or Kids 5k) pad. Lives on this phone only.
class PadSeatScore {
  const PadSeatScore({
    required this.id,
    required this.name,
    required this.score,
  });

  final String id;
  final String name;
  final int score;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'score': score};

  factory PadSeatScore.fromJson(Map<String, dynamic> json) {
    return PadSeatScore(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      score: json['score'] as int? ?? 0,
    );
  }
}

class PadResult {
  const PadResult({
    required this.finishedAt,
    required this.winnerId,
    required this.winnerName,
    required this.scores,
    required this.playTo,
    required this.humanCount,
    required this.mode,
    this.matchId = '',
  });

  final DateTime finishedAt;
  final String winnerId;
  final String winnerName;
  final List<PadSeatScore> scores;
  final int playTo;
  final int humanCount;
  final PlayMode mode;
  final String matchId;

  factory PadResult.fromMatch(
    FarkleMatch match, {
    required String youName,
    String matchId = '',
  }) {
    FarklePlayer? winner;
    for (final p in match.players) {
      if (p.id == match.winnerId) winner = p;
    }
    winner ??= match.players.first;
    String seatName(FarklePlayer p) {
      if (p.id == 'p0' && youName.isNotEmpty) return youName;
      return p.name;
    }

    return PadResult(
      finishedAt: DateTime.now().toUtc(),
      winnerId: winner.id,
      winnerName: seatName(winner),
      scores: [
        for (final p in match.players)
          PadSeatScore(id: p.id, name: seatName(p), score: p.score),
      ],
      playTo: match.rules.playTo,
      humanCount: match.rules.humanCount,
      mode: match.rules.mode,
      matchId: matchId,
    );
  }

  bool wonByYou(String youName) {
    if (winnerId == 'p0') return true;
    final w = winnerName.toLowerCase();
    if (w == 'you') return true;
    return youName.isNotEmpty && winnerName == youName;
  }

  int? youScore(String youName) {
    for (final s in scores) {
      if (s.id == 'p0') return s.score;
      if (s.name.toLowerCase() == 'you') return s.score;
      if (youName.isNotEmpty && s.name == youName) return s.score;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'finishedAt': finishedAt.toIso8601String(),
    'winnerId': winnerId,
    'winnerName': winnerName,
    'scores': [for (final s in scores) s.toJson()],
    'playTo': playTo,
    'humanCount': humanCount,
    'mode': mode.name,
    'matchId': matchId,
  };

  factory PadResult.fromJson(Map<String, dynamic> json) {
    final rawScores = json['scores'];
    return PadResult(
      finishedAt:
          DateTime.tryParse(json['finishedAt'] as String? ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      winnerId: json['winnerId'] as String? ?? '',
      winnerName: json['winnerName'] as String? ?? '',
      scores: [
        if (rawScores is List)
          for (final row in rawScores)
            if (row is Map<String, dynamic>) PadSeatScore.fromJson(row),
      ],
      playTo: json['playTo'] as int? ?? 10000,
      humanCount: json['humanCount'] as int? ?? 1,
      mode:
          PlayMode.values.asNameMap()[json['mode'] as String?] ??
          PlayMode.soloVsAi,
      matchId: json['matchId'] as String? ?? '',
    );
  }
}

/// Wins, high score, and recent closed pads. Local first — no cloud.
class PadLedger {
  PadLedger({List<PadResult>? results})
    : results = List.of(results ?? const []);

  final List<PadResult> results;

  static const maxKept = 40;

  void add(PadResult result) {
    if (result.matchId.isNotEmpty &&
        results.any((r) => r.matchId == result.matchId)) {
      return;
    }
    results.add(result);
    if (results.length > maxKept) {
      results.removeRange(0, results.length - maxKept);
    }
  }

  int winsFor(String youName) =>
      results.where((r) => r.wonByYou(youName)).length;

  int highScoreFor(String youName) {
    var best = 0;
    for (final r in results) {
      final score = r.youScore(youName);
      if (score != null && score > best) best = score;
    }
    return best;
  }

  List<PadResult> get recent =>
      results.reversed.take(8).toList(growable: false);

  Map<String, Object?> toJson() => {
    'results': [for (final r in results) r.toJson()],
  };

  factory PadLedger.fromJson(Map<String, dynamic> json) {
    final raw = json['results'];
    return PadLedger(
      results: [
        if (raw is List)
          for (final row in raw)
            if (row is Map<String, dynamic>) PadResult.fromJson(row),
      ],
    );
  }
}
