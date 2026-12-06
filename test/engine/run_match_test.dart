import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/card_rng.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/engine/run_rules.dart';
import 'package:lamp_table/games/run/run_command.dart';
import 'package:lamp_table/games/run/run_module.dart';

void main() {
  group('Official board data', () {
    test('10×10, four free corners, no jacks, each card twice', () {
      expect(OfficialBoard.codes.length, 100);
      expect(OfficialBoard.isFree(0, 0), isTrue);
      expect(OfficialBoard.isFree(0, 9), isTrue);
      expect(OfficialBoard.isFree(9, 0), isTrue);
      expect(OfficialBoard.isFree(9, 9), isTrue);
      expect(OfficialBoard.isFree(1, 1), isFalse);

      final counts = <String, int>{};
      for (final square in OfficialBoard.squares) {
        if (square.isFree) {
          expect(square.card, isNull);
          continue;
        }
        expect(square.card, isNotNull);
        expect(square.card!.isJack, isFalse);
        counts[square.card!.code] = (counts[square.card!.code] ?? 0) + 1;
      }

      expect(counts.length, 48);
      for (final suit in RunSuit.values) {
        for (final rank in RunCard.boardRanks) {
          expect(counts[RunCard(suit, rank).code], 2, reason: '$rank$suit');
        }
      }
    });
  });

  group('deal', () {
    test('two chairs get seven cards; deck is the rest of two packs', () {
      final match = RunMatch.newGame(RunRules.official2);
      expect(match.players.length, 2);
      expect(match.players[0].hand.length, 7);
      expect(match.players[1].hand.length, 7);
      expect(match.deck.length, 104 - 14);
      expect(match.players[0].teamId, 0);
      expect(match.players[1].teamId, 1);
      expect(match.rules.runsToWin, 2);
    });

    test('three chairs get six cards and one run to win', () {
      final match = RunMatch.newGame(RunRules.official3);
      expect(match.players.every((p) => p.hand.length == 6), isTrue);
      expect(match.rules.runsToWin, 1);
      expect(match.rules.teamCount, 3);
    });

    test('four chairs are partners opposite, two runs a side', () {
      final match = RunMatch.newGame(RunRules.official4);
      expect(match.players.map((p) => p.teamId), [0, 1, 0, 1]);
      expect(match.rules.handSize, 6);
      expect(match.rules.runsToWin, 2);
      expect(match.rules.teamCount, 2);
    });

    test('seat matrix: deal size, teams, and win line for 2–8', () {
      const rows = <(int, RunShape, int, int, int, List<int>)>[
        (2, RunShape.solo, 7, 2, 2, [0, 1]),
        (3, RunShape.solo, 6, 1, 3, [0, 1, 2]),
        (4, RunShape.pairs, 6, 2, 2, [0, 1, 0, 1]),
        (5, RunShape.solo, 5, 1, 5, [0, 1, 2, 3, 4]),
        (6, RunShape.pairs, 5, 2, 3, [0, 1, 2, 0, 1, 2]),
        (6, RunShape.fours, 5, 2, 2, [0, 1, 0, 1, 0, 1]),
        (7, RunShape.solo, 5, 1, 7, [0, 1, 2, 3, 4, 5, 6]),
        (8, RunShape.pairs, 4, 2, 4, [0, 1, 2, 3, 0, 1, 2, 3]),
        (8, RunShape.fours, 4, 2, 2, [0, 1, 0, 1, 0, 1, 0, 1]),
      ];
      for (final row in rows) {
        final (seats, shape, hand, wins, teams, map) = row;
        final rules = RunRules.forTable(seats, shape: shape);
        final match = RunMatch.newGame(rules);
        expect(match.players.length, seats, reason: '$seats $shape');
        expect(match.players.every((p) => p.hand.length == hand), isTrue);
        expect(match.deck.length, 104 - seats * hand);
        expect(match.rules.runsToWin, wins);
        expect(match.rules.teamCount, teams);
        expect(match.players.map((p) => p.teamId), map);
        expect(match.currentPlayer, 0);
      }
    });

    test('six-chair partners share a color and can finish one run together', () {
      final occ = List<int?>.filled(100, null);
      occ[const BoardCoord(5, 1).index] = 0;
      occ[const BoardCoord(5, 2).index] = 0;
      occ[const BoardCoord(5, 3).index] = 0;
      occ[const BoardCoord(5, 4).index] = 0;
      final card = OfficialBoard.at(5, 5).card!;
      final match = RunMatch.scripted(
        rules: RunRules.official6,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: const []),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
          RunPlayer(id: 'p2', name: 'Sam', teamId: 2, hand: const []),
          RunPlayer(
            id: 'p3',
            name: 'Jordan',
            teamId: 0,
            hand: [card],
          ),
          RunPlayer(id: 'p4', name: 'Riley', teamId: 1, hand: const []),
          RunPlayer(id: 'p5', name: 'Casey', teamId: 2, hand: const []),
        ],
        occupancy: occ,
        currentPlayer: 3,
        deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
      );
      expect(match.playCard(card, const BoardCoord(5, 5)), isTrue);
      expect(match.runsForTeam(0), 1);
      expect(match.chipAt(const BoardCoord(5, 5)), 0);
    });

    test('six-chair 3v3 shares a color across every other seat', () {
      final occ = List<int?>.filled(100, null);
      occ[const BoardCoord(5, 1).index] = 0;
      occ[const BoardCoord(5, 2).index] = 0;
      occ[const BoardCoord(5, 3).index] = 0;
      occ[const BoardCoord(5, 4).index] = 0;
      final card = OfficialBoard.at(5, 5).card!;
      final match = RunMatch.scripted(
        rules: RunRules.official6sides,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: const []),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
          RunPlayer(
            id: 'p2',
            name: 'Sam',
            teamId: 0,
            hand: [card],
          ),
          RunPlayer(id: 'p3', name: 'Jordan', teamId: 1, hand: const []),
          RunPlayer(id: 'p4', name: 'Riley', teamId: 0, hand: const []),
          RunPlayer(id: 'p5', name: 'Casey', teamId: 1, hand: const []),
        ],
        occupancy: occ,
        currentPlayer: 2,
        deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
      );
      expect(match.playCard(card, const BoardCoord(5, 5)), isTrue);
      expect(match.runsForTeam(0), 1);
      expect(match.rules.runsToWin, 2);
      expect(match.chipAt(const BoardCoord(5, 5)), 0);
    });

    test('eight-chair 4v4 shares a color across every other seat', () {
      final occ = List<int?>.filled(100, null);
      occ[const BoardCoord(5, 1).index] = 0;
      occ[const BoardCoord(5, 2).index] = 0;
      occ[const BoardCoord(5, 3).index] = 0;
      occ[const BoardCoord(5, 4).index] = 0;
      final card = OfficialBoard.at(5, 5).card!;
      final match = RunMatch.scripted(
        rules: RunRules.official8fours,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: const []),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
          RunPlayer(
            id: 'p2',
            name: 'Sam',
            teamId: 0,
            hand: [card],
          ),
          for (var i = 3; i < 8; i++)
            RunPlayer(id: 'p$i', name: 'Seat $i', teamId: i.isEven ? 0 : 1),
        ],
        occupancy: occ,
        currentPlayer: 2,
        deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
      );
      expect(match.playCard(card, const BoardCoord(5, 5)), isTrue);
      expect(match.runsForTeam(0), 1);
      expect(match.currentPlayer, 3);
    });

    test('turns walk the chairs clockwise on an eight-seat table', () {
      final match = RunMatch.newGame(RunRules.official8pairs);
      final jack = const RunCard(RunSuit.clubs, RunRank.jack);
      match.players[0].hand
        ..clear()
        ..add(jack);
      match.deck.add(const RunCard(RunSuit.diamonds, RunRank.four));
      expect(match.playCard(jack, const BoardCoord(1, 1)), isTrue);
      expect(match.currentPlayer, 1);
      expect(match.phase, RunPhase.handingOff);
    });

    test('illegal shape falls back; legacy partners JSON still loads', () {
      expect(RunRules.shapeLegal(6, RunShape.fours), isTrue);
      expect(RunRules.shapeLegal(5, RunShape.pairs), isFalse);
      expect(RunRules.shapeLegal(4, RunShape.fours), isFalse);
      final fallback = RunRules.forTable(5, shape: RunShape.fours);
      expect(fallback.shape, RunShape.solo);
      expect(fallback.seatTeams, [0, 1, 2, 3, 4]);
      expect(fallback.handSize, 5);
      expect(RunRules.forTable(6, shape: RunShape.fours).nightLine, contains('3v3'));
      expect(RunRules.forTable(6, shape: RunShape.fours).handSize, 5);
      expect(RunRules.forTable(8, shape: RunShape.fours).nightLine, contains('4v4'));
      expect(RunRules.forTable(8, shape: RunShape.fours).handSize, 4);

      final legacy = RunRules.fromJson({
        'seatCount': 4,
        'handSize': 6,
        'runsToWin': 2,
        'partners': true,
        'seatNames': ['You', 'Alex', 'Sam', 'Jordan'],
      });
      expect(legacy.shape, RunShape.pairs);
      expect(legacy.seatTeams, [0, 1, 0, 1]);
      expect(legacy.teamCount, 2);

      final eight = RunMatch.newGame(RunRules.official8fours);
      final round = RunMatch.fromJson(eight.toJson());
      expect(round.rules.shape, RunShape.fours);
      expect(round.rules.teamCount, 2);
      expect(round.players.length, 8);
      expect(round.players.every((p) => p.hand.length == 4), isTrue);
      expect(round.board.codes, OfficialBoard.codes);
      expect(round.board.layout, RunLayout.official);
    });

    test('deal each layout; Official default; shuffle legal', () {
      expect(
        RunMatch.newGame(RunRules.official2).board.codes,
        OfficialBoard.codes,
      );
      for (final layout in RunLayout.values) {
        if (layout == RunLayout.custom) continue;
        final match = RunMatch.newGame(
          RunRules.forTable(2, layout: layout),
          rng: ScriptedCardRng([3, 8, 1, 4, 15, 16, 23]),
        );
        expect(match.board.layout, layout, reason: layout.name);
        expect(match.board.isLegal, isTrue, reason: layout.name);
      }
      final custom = RunMatch.newGame(
        RunRules.forTable(
          2,
          layout: RunLayout.custom,
          layoutCodes: RunBoard.lantern.codes,
        ),
      );
      expect(custom.board.layout, RunLayout.custom);
      expect(custom.board.codes, RunBoard.lantern.codes);
    });

    test('layout locks on first chip and refuses a new picture', () {
      final match = RunMatch.newGame(RunRules.official2);
      expect(match.layoutLocked, isFalse);
      expect(match.applyBoard(RunBoard.mirror), isTrue);
      expect(match.board.layout, RunLayout.mirror);
      final card = match.actor.hand.firstWhere(
        (c) => match.legalPlaces(c).isNotEmpty,
      );
      expect(match.playCard(card, match.legalPlaces(card).first), isTrue);
      expect(match.layoutLocked, isTrue);
      expect(match.applyBoard(RunBoard.official), isFalse);
      expect(match.board.layout, RunLayout.mirror);
    });

    test('shuffled picture survives JSON', () {
      final match = RunMatch.newGame(
        RunRules.forTable(2, layout: RunLayout.shuffle),
        rng: ScriptedCardRng([2, 9, 4, 6, 1, 8]),
      );
      final round = RunMatch.fromJson(match.toJson());
      expect(round.board.layout, RunLayout.shuffle);
      expect(round.board.codes, match.board.codes);
      expect(round.board.isLegal, isTrue);
      expect(round.layoutLocked, isFalse);
    });
  });

  group('jacks and dead cards', () {
    test('two-eyed jack places on any open square', () {
      final match = _table(
        hand: [const RunCard(RunSuit.clubs, RunRank.jack)],
      );
      final at = const BoardCoord(1, 1);
      expect(match.playCard(const RunCard(RunSuit.clubs, RunRank.jack), at), isTrue);
      expect(match.chipAt(at), 0);
      expect(match.actor.id, 'p1');
    });

    test('one-eyed jack removes an unlocked opponent chip', () {
      final occ = List<int?>.filled(100, null);
      occ[const BoardCoord(1, 1).index] = 1;
      final match = _table(
        hand: [const RunCard(RunSuit.spades, RunRank.jack)],
        occupancy: occ,
      );
      expect(
        match.removeChip(
          const RunCard(RunSuit.spades, RunRank.jack),
          const BoardCoord(1, 1),
        ),
        isTrue,
      );
      expect(match.chipAt(const BoardCoord(1, 1)), isNull);
    });

    test('one-eyed jack cannot lift a locked chip', () {
      final occ = List<int?>.filled(100, null);
      final locked = List<bool>.filled(100, false);
      occ[const BoardCoord(1, 1).index] = 1;
      locked[const BoardCoord(1, 1).index] = true;
      final match = _table(
        hand: [const RunCard(RunSuit.hearts, RunRank.jack)],
        occupancy: occ,
        locked: locked,
      );
      expect(
        match.removeChip(
          const RunCard(RunSuit.hearts, RunRank.jack),
          const BoardCoord(1, 1),
        ),
        isFalse,
      );
      expect(match.chipAt(const BoardCoord(1, 1)), 1);
    });

    test('legalMoves is the held card only — occupied twins stay dark', () {
      final card = OfficialBoard.at(1, 1).card!;
      final twins = OfficialBoard.squaresFor(card);
      expect(twins.length, 2);
      final occ = List<int?>.filled(100, null);
      occ[twins.first.index] = 1;
      final match = _table(hand: [card], occupancy: occ);
      expect(match.legalMoves(card), [twins.last]);
      expect(match.legalMoves(card), isNot(contains(twins.first)));
      expect(match.legalMoves(const RunCard(RunSuit.clubs, RunRank.jack)), isEmpty);
    });

    test('legalMoves for one-eyed skips own chips and locked runs', () {
      final occ = List<int?>.filled(100, null);
      final locked = List<bool>.filled(100, false);
      occ[const BoardCoord(1, 1).index] = 1;
      occ[const BoardCoord(2, 2).index] = 1;
      occ[const BoardCoord(3, 3).index] = 0;
      locked[const BoardCoord(1, 1).index] = true;
      final jack = const RunCard(RunSuit.spades, RunRank.jack);
      final match = _table(hand: [jack], occupancy: occ, locked: locked);
      expect(match.legalMoves(jack), [const BoardCoord(2, 2)]);
    });

    test('legalMoves is empty for a dead card and after the turn hands off', () {
      final two = const RunCard(RunSuit.clubs, RunRank.two);
      final occ = List<int?>.filled(100, null);
      for (final at in OfficialBoard.squaresFor(two)) {
        occ[at.index] = 1;
      }
      final match = _table(hand: [two], occupancy: occ);
      expect(match.isDead(two), isTrue);
      expect(match.legalMoves(two), isEmpty);

      final wild = const RunCard(RunSuit.clubs, RunRank.jack);
      final live = _table(hand: [wild]);
      live.playCard(wild, const BoardCoord(1, 1));
      expect(live.phase, RunPhase.handingOff);
      expect(live.legalMoves(wild), isEmpty);
    });

    test('two-eyed legalMoves skips free corners and occupied squares', () {
      final occ = List<int?>.filled(100, null);
      occ[const BoardCoord(1, 1).index] = 1;
      final jack = const RunCard(RunSuit.diamonds, RunRank.jack);
      final match = _table(hand: [jack], occupancy: occ);
      final moves = match.legalMoves(jack);
      expect(moves, isNot(contains(const BoardCoord(0, 0))));
      expect(moves, isNot(contains(const BoardCoord(1, 1))));
      expect(moves, contains(const BoardCoord(1, 2)));
    });

    test('dead card exchanges once, then a normal play is still required', () {
      final occ = List<int?>.filled(100, null);
      for (final at in OfficialBoard.squaresFor(const RunCard(RunSuit.clubs, RunRank.two))) {
        occ[at.index] = 1;
      }
      final match = _table(
        hand: [
          const RunCard(RunSuit.clubs, RunRank.two),
          const RunCard(RunSuit.clubs, RunRank.jack),
        ],
        occupancy: occ,
        deck: [const RunCard(RunSuit.diamonds, RunRank.ace)],
      );
      expect(match.isDead(const RunCard(RunSuit.clubs, RunRank.two)), isTrue);
      expect(match.exchangeDead(const RunCard(RunSuit.clubs, RunRank.two)), isTrue);
      expect(match.actor.hand.contains(const RunCard(RunSuit.clubs, RunRank.two)), isFalse);
      expect(match.actor.hand.contains(const RunCard(RunSuit.diamonds, RunRank.ace)), isTrue);
      expect(match.deadExchangedThisTurn, isTrue);
      expect(match.exchangeDead(const RunCard(RunSuit.diamonds, RunRank.ace)), isFalse);
      expect(match.phase, RunPhase.play);
      expect(
        match.playCard(const RunCard(RunSuit.clubs, RunRank.jack), const BoardCoord(2, 2)),
        isTrue,
      );
    });
  });

  group('run detect, lock, win', () {
    test('five across, including a free corner, locks and counts', () {
      final occ = List<int?>.filled(100, null);
      occ[const BoardCoord(0, 1).index] = 0;
      occ[const BoardCoord(0, 2).index] = 0;
      occ[const BoardCoord(0, 3).index] = 0;
      final card = OfficialBoard.at(0, 4).card!;
      final match = _table(hand: [card], occupancy: occ);
      expect(match.playCard(card, const BoardCoord(0, 4)), isTrue);
      expect(match.runsForTeam(0), 1);
      expect(match.isLocked(const BoardCoord(0, 1)), isTrue);
      expect(match.isLocked(const BoardCoord(0, 4)), isTrue);
    });

    test('six in a row is one run, not two overlapping fives', () {
      final occ = List<int?>.filled(100, null);
      for (final c in [1, 2, 3, 4, 6]) {
        occ[BoardCoord(5, c).index] = 0;
      }
      final card = OfficialBoard.at(5, 5).card!;
      final match = _table(hand: [card], occupancy: occ);
      expect(match.playCard(card, const BoardCoord(5, 5)), isTrue);
      expect(match.runsForTeam(0), 1);
    });

    test('one chip may serve two runs that share only that chip', () {
      final occ = List<int?>.filled(100, null);
      for (final c in [1, 2, 4, 5]) {
        occ[BoardCoord(5, c).index] = 0;
      }
      for (final r in [3, 4, 6, 7]) {
        occ[BoardCoord(r, 3).index] = 0;
      }
      final card = OfficialBoard.at(5, 3).card!;
      final match = _table(hand: [card], occupancy: occ);
      expect(match.playCard(card, const BoardCoord(5, 3)), isTrue);
      expect(match.runsForTeam(0), 2);
      expect(match.winnerTeam, 0);
      expect(match.isOver, isTrue);
    });

    test('two separate runs win a two-chair table', () {
      final occ = List<int?>.filled(100, null);
      for (final c in [1, 2, 3, 4]) {
        occ[BoardCoord(5, c).index] = 0;
      }
      for (final c in [1, 2, 3, 4]) {
        occ[BoardCoord(6, c).index] = 0;
      }
      final first = OfficialBoard.at(5, 5).card!;
      final match = _table(
        hand: [first, const RunCard(RunSuit.clubs, RunRank.jack)],
        occupancy: occ,
        deck: [
          OfficialBoard.at(6, 5).card!,
          const RunCard(RunSuit.diamonds, RunRank.five),
        ],
      );
      expect(match.playCard(first, const BoardCoord(5, 5)), isTrue);
      expect(match.runsForTeam(0), 1);
      expect(match.isOver, isFalse);
      match.acknowledgeHandoff();
      // Skip p1 so p0 can finish the second run.
      match.currentPlayer = 0;
      match.phase = RunPhase.play;
      final second = OfficialBoard.at(6, 5).card!;
      if (!match.actor.hand.contains(second)) {
        match.actor.hand.add(second);
      }
      expect(match.playCard(second, const BoardCoord(6, 5)), isTrue);
      expect(match.runsForTeam(0), 2);
      expect(match.winnerTeam, 0);
    });

    test('module apply rejects the other chair', () {
      final match = _table(
        hand: [const RunCard(RunSuit.clubs, RunRank.jack)],
      );
      expect(
        () => const RunModule().apply(
          match: match,
          command: RunCommand.play(card: 'JC', row: 1, col: 1),
          authorSeatId: 'p1',
        ),
        throwsA(isA<Object>()),
      );
      const RunModule().apply(
        match: match,
        command: RunCommand.play(card: 'JC', row: 1, col: 1),
        authorSeatId: 'p0',
      );
      expect(match.chipAt(const BoardCoord(1, 1)), 0);
    });
  });
}

RunMatch _table({
  required List<RunCard> hand,
  List<int?>? occupancy,
  List<bool>? locked,
  List<RunCard>? deck,
}) {
  return RunMatch.scripted(
    rules: RunRules.official2,
    players: [
      RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: List.of(hand)),
      RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
    ],
    occupancy: occupancy,
    locked: locked,
    deck: deck ?? [const RunCard(RunSuit.diamonds, RunRank.three)],
  );
}
