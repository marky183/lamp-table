import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/scoring.dart';

void main() {
  const official = FarkleScoring(HouseRules.official);
  const kids = FarkleScoring(HouseRules.kids);
  final ones300 = FarkleScoring(HouseRules.official.copyWith(threeOnes: 300));
  final noStraight = FarkleScoring(
    HouseRules.official.copyWith(straightEnabled: false),
  );
  final noPairs = FarkleScoring(
    HouseRules.official.copyWith(threePairsEnabled: false),
  );

  int pts(FarkleScoring s, List<int> dice) => s.scoreHold(dice).points;
  bool ok(FarkleScoring s, List<int> dice) => s.scoreHold(dice).valid;

  group('singles', () {
    test('1 is 100, 5 is 50', () {
      expect(pts(official, [1]), 100);
      expect(pts(official, [5]), 50);
      expect(pts(official, [1, 5]), 150);
      expect(pts(official, [1, 1]), 200);
      expect(pts(official, [5, 5]), 100);
    });

    test('2, 3, 4, 6 do not score alone', () {
      expect(ok(official, [2]), isFalse);
      expect(ok(official, [3]), isFalse);
      expect(ok(official, [4]), isFalse);
      expect(ok(official, [6]), isFalse);
      expect(ok(official, [2, 3, 4, 6]), isFalse);
    });
  });

  group('three of a kind', () {
    test('face × 100, except 1s are 1,000 official', () {
      expect(pts(official, [2, 2, 2]), 200);
      expect(pts(official, [3, 3, 3]), 300);
      expect(pts(official, [4, 4, 4]), 400);
      expect(pts(official, [5, 5, 5]), 500);
      expect(pts(official, [6, 6, 6]), 600);
      expect(pts(official, [1, 1, 1]), 1000);
    });

    test('house three 1s = 300', () {
      expect(pts(ones300, [1, 1, 1]), 300);
      expect(pts(ones300, [1, 1, 1, 1]), 600);
      expect(pts(ones300, [1]), 100);
    });

    test('triple plus singles', () {
      expect(pts(official, [1, 1, 1, 5]), 1050);
      expect(pts(official, [5, 5, 5, 1]), 600);
    });
  });

  group('four / five / six of a kind are 2× 3× 4× the triple', () {
    test('1s', () {
      expect(pts(official, [1, 1, 1, 1]), 2000);
      expect(pts(official, [1, 1, 1, 1, 1]), 3000);
      expect(pts(official, [1, 1, 1, 1, 1, 1]), 4000);
    });

    test('other faces', () {
      expect(pts(official, [2, 2, 2, 2]), 400);
      expect(pts(official, [3, 3, 3, 3, 3]), 900);
      expect(pts(official, [4, 4, 4, 4, 4, 4]), 1600);
      expect(pts(official, [5, 5, 5, 5]), 1000);
      expect(pts(official, [6, 6, 6, 6, 6]), 1800);
    });
  });

  group('six-dice specials', () {
    test('straight 1–6 is 1,500 when on', () {
      expect(pts(official, [1, 2, 3, 4, 5, 6]), 1500);
      expect(official.scoreHold([1, 2, 3, 4, 5, 6]).straight, isTrue);
    });

    test('straight off scores only the 1 and 5 if those are the hold', () {
      expect(ok(noStraight, [1, 2, 3, 4, 5, 6]), isFalse);
      expect(pts(noStraight, [1, 5]), 150);
      expect(noStraight.rollHasScore([1, 2, 3, 4, 5, 6]), isTrue);
    });

    test('three distinct pairs is 1,500', () {
      expect(pts(official, [2, 2, 3, 3, 4, 4]), 1500);
      expect(pts(official, [1, 1, 2, 2, 3, 3]), 1500);
      expect(official.scoreHold([5, 5, 6, 6, 2, 2]).threePairs, isTrue);
    });

    test('four of a kind plus a pair counts as three pairs', () {
      expect(pts(official, [2, 2, 2, 2, 3, 3]), 1500);
      expect(official.scoreHold([2, 2, 2, 2, 3, 3]).threePairs, isTrue);
    });

    test('four 1s plus a pair prefers four-of-a-kind if holding four', () {
      expect(pts(official, [1, 1, 1, 1]), 2000);
      expect(pts(official, [1, 1, 1, 1, 2, 2]), 1500);
    });

    test('three pairs off leaves non-1/5 pairs invalid', () {
      expect(ok(noPairs, [2, 2, 3, 3, 4, 4]), isFalse);
      expect(pts(noPairs, [1, 1]), 200);
      expect(noPairs.rollHasScore([2, 2, 3, 3, 4, 4]), isFalse);
    });

    test('two triples is 2,500', () {
      expect(pts(official, [2, 2, 2, 3, 3, 3]), 2500);
      expect(pts(official, [1, 1, 1, 5, 5, 5]), 2500);
      expect(official.scoreHold([6, 6, 6, 4, 4, 4]).twoTriples, isTrue);
    });

    test('two triples beats scoring the triples separately', () {
      expect(pts(official, [1, 1, 1, 5, 5, 5]), 2500);
      expect(pts(official, [1, 1, 1]), 1000);
      expect(pts(official, [5, 5, 5]), 500);
    });

    test('six of a kind is not two triples or three pairs', () {
      final sixTwos = official.scoreHold([2, 2, 2, 2, 2, 2]);
      expect(sixTwos.points, 800);
      expect(sixTwos.twoTriples, isFalse);
      expect(sixTwos.threePairs, isFalse);
    });
  });

  group('farkle detection', () {
    test('a roll with no 1, 5, or combo is a Farkle', () {
      expect(official.rollHasScore([2, 3, 4, 6]), isFalse);
      expect(official.rollHasScore([2, 2, 3, 3, 4, 6]), isFalse);
      expect(official.rollHasScore([2, 3, 4, 6, 6, 4]), isFalse);
    });

    test('any 1, 5, or triple is live', () {
      expect(official.rollHasScore([1, 2, 3, 4, 6, 6]), isTrue);
      expect(official.rollHasScore([2, 2, 2, 3, 4, 6]), isTrue);
      expect(official.rollHasScore([5]), isTrue);
    });
  });

  group('presets', () {
    test('kids uses official scoring math', () {
      expect(pts(kids, [1, 1, 1]), 1000);
      expect(pts(kids, [1, 2, 3, 4, 5, 6]), 1500);
      expect(HouseRules.kids.playTo, 5000);
      expect(HouseRules.kids.onTheBoard, 0);
      expect(HouseRules.kids.hotDiceEnabled, isTrue);
    });

    test('official play-to and opening', () {
      expect(HouseRules.official.playTo, 10000);
      expect(HouseRules.official.onTheBoard, 500);
      expect(HouseRules.official.threeOnes, 1000);
      expect(HouseRules.official.lastRoundAfterGoal, isTrue);
    });

    test('our house default is Official race with opening 0', () {
      expect(HouseRules.ourHouse.playTo, 10000);
      expect(HouseRules.ourHouse.onTheBoard, 0);
      expect(HouseRules.openingKnobLabel(0), '0 · already on');
      expect(HouseRules.openingKnobLabel(500), '500 · Official');
      expect(HouseRules.openingKnobLabel(350), '350');
      expect(HouseRules.openingKnobLabel(1000), '1,000');
    });
  });

  group('best hold', () {
    test('takes the three 5s from a mixed roll', () {
      expect(official.bestHold([5, 5, 5, 2, 3, 4]).points, 500);
    });

    test('takes two triples over the separate triples', () {
      expect(official.bestHold([1, 1, 1, 5, 5, 5]).points, 2500);
    });

    test('straight beats the 1 and 5 singles', () {
      expect(official.bestHold([1, 2, 3, 4, 5, 6]).points, 1500);
    });

    test('four 2s plus a pair of 5s prefers three pairs', () {
      expect(official.bestHold([2, 2, 2, 2, 5, 5]).points, 1500);
    });

    test('four 1s plus a pair of 5s prefers of-a-kind plus singles', () {
      expect(official.bestHold([1, 1, 1, 1, 5, 5]).points, 2100);
    });
  });

  group('every of-a-kind face and multiplier', () {
    test('three / four / five / six of each face', () {
      const triple = [0, 1000, 200, 300, 400, 500, 600];
      for (var face = 1; face <= 6; face++) {
        for (var n = 3; n <= 6; n++) {
          expect(
            pts(official, List.filled(n, face)),
            triple[face] * (n - 2),
            reason: '$n of $face',
          );
        }
      }
    });

    test('house three 1s = 300 scales the same multipliers', () {
      expect(pts(ones300, [1, 1, 1]), 300);
      expect(pts(ones300, [1, 1, 1, 1]), 600);
      expect(pts(ones300, [1, 1, 1, 1, 1]), 900);
      expect(pts(ones300, [1, 1, 1, 1, 1, 1]), 1200);
    });
  });

  group('two triples every face pair', () {
    test('is always 2,500 and uses every die', () {
      for (var a = 1; a <= 6; a++) {
        for (var b = a + 1; b <= 6; b++) {
          final dice = [...List.filled(3, a), ...List.filled(3, b)];
          final scored = official.scoreHold(dice);
          expect(scored.points, 2500, reason: '$a and $b');
          expect(scored.twoTriples, isTrue);
          expect(scored.usesEveryDie, isTrue);
        }
      }
    });
  });

  group('straight permutations', () {
    test('every order of 1–6 is 1,500', () {
      final faces = [1, 2, 3, 4, 5, 6];
      expect(pts(official, faces), 1500);
      expect(pts(official, faces.reversed.toList()), 1500);
      expect(pts(official, [6, 1, 5, 2, 4, 3]), 1500);
    });
  });

  group('three pairs shapes', () {
    test('(2,2,2) distinct pairs', () {
      expect(pts(official, [1, 1, 5, 5, 6, 6]), 1500);
      expect(pts(official, [2, 2, 4, 4, 6, 6]), 1500);
    });

    test('(4,2) counts as three pairs when that is the full hold', () {
      expect(pts(official, [3, 3, 3, 3, 6, 6]), 1500);
      expect(pts(official, [5, 5, 5, 5, 2, 2]), 1500);
    });

    test('six of a kind is never three pairs', () {
      for (var face = 1; face <= 6; face++) {
        expect(official.scoreHold(List.filled(6, face)).threePairs, isFalse);
      }
    });
  });

  group('hold must use every selected die', () {
    test('junk in the hold invalidates it', () {
      expect(ok(official, [1, 2]), isFalse);
      expect(ok(official, [5, 4, 6]), isFalse);
      expect(ok(official, [2, 2, 2, 3]), isFalse);
      expect(ok(official, []), isFalse);
      expect(ok(official, [7]), isFalse);
      expect(ok(official, [0]), isFalse);
    });
  });

  group('rollHasScore matches legalHolds', () {
    test('every 1–6 die toss of length 1–6', () {
      void check(List<int> faces) {
        final has = official.rollHasScore(faces);
        final holds = official.legalHolds(faces);
        expect(
          has,
          holds.isNotEmpty,
          reason: '$faces has=$has holds=${holds.length}',
        );
      }

      void walk(List<int> acc, int left) {
        if (left == 0) {
          if (acc.isNotEmpty) check(acc);
          return;
        }
        for (var face = 1; face <= 6; face++) {
          acc.add(face);
          walk(acc, left - 1);
          acc.removeLast();
        }
      }

      for (var n = 1; n <= 6; n++) {
        walk([], n);
      }
    });
  });
}
