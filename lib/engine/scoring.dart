import 'house_rules.dart';

/// Result of scoring a specific set of dice. [points] is 0 when the set
/// is empty or contains any die that does not belong to a scoring combo.
class ScoreBreakdown {
  const ScoreBreakdown({
    required this.points,
    required this.valid,
    required this.labels,
    required this.usesEveryDie,
    this.straight = false,
    this.threePairs = false,
    this.twoTriples = false,
  });

  const ScoreBreakdown.none()
    : points = 0,
      valid = false,
      labels = const [],
      usesEveryDie = false,
      straight = false,
      threePairs = false,
      twoTriples = false;

  final int points;
  final bool valid;
  final List<String> labels;
  final bool usesEveryDie;
  final bool straight;
  final bool threePairs;
  final bool twoTriples;

  bool get isHotDiceSet => valid && usesEveryDie;
}

/// Official Farkle scoring plus the house knobs in [HouseRules].
class FarkleScoring {
  const FarkleScoring(this.rules);

  final HouseRules rules;

  /// Score a player hold. Every die must participate in a scoring combo.
  ScoreBreakdown scoreHold(Iterable<int> dice) {
    final faces = List<int>.from(dice);
    if (faces.isEmpty) return const ScoreBreakdown.none();
    for (final face in faces) {
      if (face < 1 || face > 6) return const ScoreBreakdown.none();
    }
    return _bestUsingAll(faces);
  }

  /// True when the roll has at least one legal scoring hold.
  bool rollHasScore(Iterable<int> dice) {
    final faces = List<int>.from(dice);
    if (faces.isEmpty) return false;
    if (faces.contains(1) || faces.contains(5)) return true;
    final counts = _counts(faces);
    if (counts.any((c) => c >= 3)) return true;
    if (faces.length == 6) {
      if (rules.straightEnabled && _isStraight(counts)) return true;
      if (rules.threePairsEnabled && _isThreePairs(counts)) return true;
      if (_isTwoTriples(counts)) return true;
    }
    return false;
  }

  /// Highest-scoring legal hold contained in [dice], or none.
  ScoreBreakdown bestHold(Iterable<int> dice) {
    final faces = List<int>.from(dice);
    ScoreBreakdown best = const ScoreBreakdown.none();
    final n = faces.length;
    if (n == 0) return best;
    final limit = 1 << n;
    for (var mask = 1; mask < limit; mask++) {
      final subset = <int>[];
      for (var i = 0; i < n; i++) {
        if (mask & (1 << i) != 0) subset.add(faces[i]);
      }
      final scored = scoreHold(subset);
      if (!scored.valid) continue;
      if (!best.valid ||
          scored.points > best.points ||
          (scored.points == best.points &&
              subset.isNotEmpty &&
              scored.usesEveryDie)) {
        best = scored;
      }
    }
    return best;
  }

  /// Every non-empty subset that is a legal hold, with the dice indices.
  List<(List<int> indices, ScoreBreakdown score)> legalHolds(List<int> dice) {
    final out = <(List<int>, ScoreBreakdown)>[];
    final n = dice.length;
    final limit = 1 << n;
    for (var mask = 1; mask < limit; mask++) {
      final indices = <int>[];
      final faces = <int>[];
      for (var i = 0; i < n; i++) {
        if (mask & (1 << i) != 0) {
          indices.add(i);
          faces.add(dice[i]);
        }
      }
      final scored = scoreHold(faces);
      if (scored.valid) {
        out.add((indices, scored));
      }
    }
    return out;
  }

  ScoreBreakdown _bestUsingAll(List<int> faces) {
    final counts = _counts(faces);
    final n = faces.length;
    ScoreBreakdown? best;

    void consider(ScoreBreakdown next) {
      if (!next.valid) return;
      if (best == null || next.points > best!.points) {
        best = next;
      }
    }

    if (n == 6) {
      if (rules.straightEnabled && _isStraight(counts)) {
        consider(
          ScoreBreakdown(
            points: HouseRules.straightScore,
            valid: true,
            labels: const ['straight 1–6'],
            usesEveryDie: true,
            straight: true,
          ),
        );
      }
      if (rules.threePairsEnabled && _isThreePairs(counts)) {
        consider(
          ScoreBreakdown(
            points: HouseRules.threePairsScore,
            valid: true,
            labels: const ['three pairs'],
            usesEveryDie: true,
            threePairs: true,
          ),
        );
      }
      if (_isTwoTriples(counts)) {
        consider(
          ScoreBreakdown(
            points: HouseRules.twoTriplesScore,
            valid: true,
            labels: const ['two triples'],
            usesEveryDie: true,
            twoTriples: true,
          ),
        );
      }
    }

    consider(_standardUsingAll(counts));
    return best ?? const ScoreBreakdown.none();
  }

  ScoreBreakdown _standardUsingAll(List<int> counts) {
    var points = 0;
    final labels = <String>[];
    final leftover = List<int>.from(counts);

    for (var face = 1; face <= 6; face++) {
      final n = leftover[face];
      if (n >= 3) {
        final triple = face == 1 ? rules.threeOnes : face * 100;
        final multiplier = n - 2; // 3→1×, 4→2×, 5→3×, 6→4×
        points += triple * multiplier;
        labels.add(_kindLabel(face, n, triple * multiplier));
        leftover[face] = 0;
      }
    }

    if (leftover[1] > 0) {
      points += leftover[1] * 100;
      labels.add(
        leftover[1] == 1
            ? '1 · 100'
            : '${leftover[1]} ones · ${leftover[1] * 100}',
      );
      leftover[1] = 0;
    }
    if (leftover[5] > 0) {
      points += leftover[5] * 50;
      labels.add(
        leftover[5] == 1
            ? '5 · 50'
            : '${leftover[5]} fives · ${leftover[5] * 50}',
      );
      leftover[5] = 0;
    }

    for (var face = 1; face <= 6; face++) {
      if (leftover[face] > 0) {
        return const ScoreBreakdown.none();
      }
    }
    if (points <= 0) return const ScoreBreakdown.none();
    return ScoreBreakdown(
      points: points,
      valid: true,
      labels: labels,
      usesEveryDie: true,
    );
  }

  static List<int> _counts(List<int> faces) {
    final c = List<int>.filled(7, 0);
    for (final face in faces) {
      c[face]++;
    }
    return c;
  }

  static bool _isStraight(List<int> counts) {
    for (var face = 1; face <= 6; face++) {
      if (counts[face] != 1) return false;
    }
    return true;
  }

  /// (2,2,2) or (4,2). Six-of-a-kind is not three pairs.
  static bool _isThreePairs(List<int> counts) {
    var pairs = 0;
    var fours = 0;
    var used = 0;
    for (var face = 1; face <= 6; face++) {
      final n = counts[face];
      if (n == 0) continue;
      used += n;
      if (n == 2) {
        pairs++;
      } else if (n == 4) {
        fours++;
      } else {
        return false;
      }
    }
    if (used != 6) return false;
    return (pairs == 3 && fours == 0) || (pairs == 1 && fours == 1);
  }

  static bool _isTwoTriples(List<int> counts) {
    var triples = 0;
    var used = 0;
    for (var face = 1; face <= 6; face++) {
      final n = counts[face];
      if (n == 0) continue;
      if (n != 3) return false;
      triples++;
      used += n;
    }
    return triples == 2 && used == 6;
  }

  static String _kindLabel(int face, int n, int points) {
    const names = {3: 'three', 4: 'four', 5: 'five', 6: 'six'};
    return '${names[n]} ${face}s · ${_comma(points)}';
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
}
