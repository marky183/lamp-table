import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/card_rng.dart';
import 'package:lamp_table/engine/go_fish.dart';

void main() {
  FishCard c(int rank, int suit) => FishCard(rank, suit);

  test('two seats deal seven; three and four deal five', () {
    final two = FishMatch.newGame(
      names: fishSeatNames(2),
      rng: RandomCardRng(Random(1)),
    );
    expect(two.seatCount, 2);
    expect(
      two.seats.fold<int>(0, (n, s) => n + s.hand.length + s.bookCount * 4),
      14,
    );
    expect(two.stock.length + 14, 52);

    final three = FishMatch.newGame(
      names: fishSeatNames(3),
      rng: RandomCardRng(Random(2)),
    );
    expect(three.seats.length, 3);
    expect(
      three.seats.fold<int>(0, (n, s) => n + s.hand.length + s.bookCount * 4),
      15,
    );

    final four = FishMatch.newGame(
      names: fishSeatNames(4),
      rng: RandomCardRng(Random(3)),
    );
    expect(four.seatCount, 4);
    expect(
      four.seats.fold<int>(0, (n, s) => n + s.hand.length + s.bookCount * 4),
      20,
    );
    expect(four.stock.length, 32);

    final five = FishMatch.newGame(
      names: fishSeatNames(5),
      rng: RandomCardRng(Random(5)),
    );
    expect(five.seatCount, 5);
    expect(FishMatch.dealCountFor(5), 5);
    expect(
      five.seats.fold<int>(0, (n, s) => n + s.hand.length + s.bookCount * 4) +
          five.stock.length,
      52,
    );

    final six = FishMatch.newGame(
      names: fishSeatNames(6),
      rng: RandomCardRng(Random(6)),
    );
    expect(six.seatCount, 6);
    expect(fishSeatNames(6).last, 'Casey');
    expect(FishMatch.dealCountFor(6), 5);
    expect(
      six.seats.fold<int>(0, (n, s) => n + s.hand.length + s.bookCount * 4) +
          six.stock.length,
      52,
    );
    expect(
      () => FishMatch.newGame(
        names: [...fishSeatNames(2), ...List.filled(5, 'extra')],
      ),
      throwsArgumentError,
    );
  });

  test('ask hits take the rank and the actor goes again', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex'],
      hands: [
        [c(1, 0), c(2, 0)],
        [c(1, 1), c(3, 0)],
      ],
      stock: [c(4, 0)],
    );
    expect(match.canAsk(1, 1), isTrue);
    match.ask(1, 1);
    expect(match.seats[0].hand.where((card) => card.rank == 1).length, 2);
    expect(match.seats[1].hand.any((card) => card.rank == 1), isFalse);
    expect(match.phase, FishPhase.asking);
    expect(match.actor, 0);
    expect(match.lastAsk!.hit, isTrue);
    expect(match.lastNote.toLowerCase(), isNot(contains('sequence')));
  });

  test('miss draws from the pond and hands the turn', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex'],
      hands: [
        [c(1, 0), c(2, 0)],
        [c(3, 0)],
      ],
      stock: [c(4, 0)],
    );
    match.ask(1, 2);
    expect(match.lastAsk!.hit, isFalse);
    expect(match.seats[0].hand, contains(c(4, 0)));
    expect(match.phase, FishPhase.handingOff);
    expect(match.pendingHandTo, 1);
    match.handToNext();
    expect(match.actor, 1);
    expect(match.phase, FishPhase.asking);
  });

  test('drawing the asked rank keeps the turn', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex'],
      hands: [
        [c(2, 0)],
        [c(3, 0)],
      ],
      stock: [c(2, 1)],
    );
    match.ask(1, 2);
    expect(match.phase, FishPhase.asking);
    expect(match.actor, 0);
    expect(match.seats[0].hand.where((card) => card.rank == 2).length, 2);
    expect(match.lastNote, contains('Ask again'));
  });

  test('four of a rank lays a book', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex'],
      hands: [
        [c(1, 0), c(1, 1), c(1, 2), c(5, 0)],
        [c(1, 3), c(2, 0)],
      ],
      stock: [c(9, 0)],
    );
    match.ask(1, 1);
    expect(match.seats[0].books, [1]);
    expect(match.seats[0].hand.any((card) => card.rank == 1), isFalse);
    expect(match.seats[0].hand, isNot(contains(c(1, 0))));
  });

  test('most books wins when the pond closes', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex'],
      hands: [
        [c(1, 0), c(1, 1), c(1, 2)],
        [c(1, 3)],
      ],
    );
    match.seats[0].books.addAll([2, 3, 4, 5, 6, 7]);
    match.seats[1].books.addAll([8, 9, 10, 11, 12, 13]);
    match.ask(1, 1);
    expect(match.over, isTrue);
    expect(match.winners, [0]);
    expect(match.lastNote, contains('took the pond'));
    expect(match.lastNote.toLowerCase(), isNot(contains('sequence')));
  });

  test('cannot ask a rank you do not hold', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex'],
      hands: [
        [c(4, 0)],
        [c(5, 0)],
      ],
    );
    expect(match.canAsk(1, 1), isFalse);
    expect(() => match.ask(1, 1), throwsStateError);
  });

  test('Lamp picks the fullest other hand and a held rank', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Lamp'],
      humans: const [true, false],
      hands: [
        [c(3, 0), c(3, 1), c(7, 0)],
        [c(3, 2), c(9, 0)],
      ],
    );
    match.actor = 1;
    final pick = match.lampAsk();
    expect(pick, isNotNull);
    expect(pick!.target, 0);
    expect(pick.rank, 3);
  });

  test('snapshot round-trips seats, pond, and last ask', () {
    final match = FishMatch.testDeal(
      names: const ['You', 'Alex', 'Sam'],
      hands: [
        [c(12, 0)],
        [c(12, 1)],
        [c(5, 3)],
      ],
      stock: [c(2, 2)],
    );
    match.ask(1, 12);
    final round = FishMatch.fromJson(match.toJson());
    expect(round.seatCount, 3);
    expect(round.actor, 0);
    expect(round.lastAsk!.hit, isTrue);
    expect(round.seats[0].hand.where((card) => card.rank == 12).length, 2);
    expect(round.seats[1].hand.single.code, '2H');
    expect(round.stock, isEmpty);
  });

  test('kids animals replace suit letters', () {
    expect(fishAnimals, hasLength(13));
    expect(rankWord(10, 1), 'Turtle');
    expect(rankWord(10, 2), 'Turtles');
    expect(rankWord(2, 2), 'Foxes');
    expect(fishRankMarks[9], 'T');
    expect(fishAnimal(10).one, isNot('T'));
  });

  test('engine copy never prints Sequence', () {
    final match = FishMatch.newGame(
      names: const ['You', 'Alex'],
      rng: RandomCardRng(Random(9)),
    );
    expect(
      match.toJson().toString().toLowerCase(),
      isNot(contains('sequence')),
    );
    expect(match.lastNote.toLowerCase(), isNot(contains('sequence')));
  });
}
