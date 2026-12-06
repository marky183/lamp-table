import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/scorecard.dart';

void main() {
  test('named table posts scores and persists JSON', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 3,
        aiSeats: const [],
        seatNames: const ['Blair', 'Alex', 'Sam'],
        scorecardOnly: true,
      ),
    );
    expect(card.players.map((p) => p.name).toList(), ['Blair', 'Alex', 'Sam']);
    expect(card.players.every((p) => !p.isAi), isTrue);
    expect(card.addScore(500), isTrue);
    expect(card.players[0].score, 500);
    expect(card.currentPlayer, 1);
    expect(card.rulesLocked, isTrue);

    final copy = ScorecardMatch.fromJson(
      Map<String, dynamic>.from(card.toJson()),
    );
    expect(copy.players[0].score, 500);
    expect(copy.currentPlayer, 1);
    expect(copy.rules.scorecardOnly, isTrue);
    expect(copy.log, hasLength(1));
    expect(copy.log.first.points, 500);
    expect(copy.log.first.runningTotal, 500);
    expect(copy.players.first.bestBankThisGame, 500);
  });

  test('typed points preview the new total without mental math', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        seatNames: const ['Blair', 'Alex'],
      ),
    );
    expect(card.previewTotal(300), 300);
    expect(card.addScore(300), isTrue);
    expect(card.players[0].score, 300);
    expect(card.currentPlayer, 1);
    expect(card.previewTotal(50), 50);
    expect(card.log.single.runningTotal, 300);
  });

  test('a Farkle skip lands in the turn log', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        seatNames: const ['Blair', 'Alex'],
      ),
    );
    expect(card.skipTurn(sixDie: true), isTrue);
    expect(card.players[0].score, 0);
    expect(card.players[0].farklesThisGame, 1);
    expect(card.players[0].sixDieFarklesThisGame, 1);
    expect(card.log.single.mark, ScorecardMark.farkle);
    expect(card.log.single.sixDie, isTrue);
    expect(card.currentPlayer, 1);
  });

  test('Official last-round on a physical pad', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 3,
        aiSeats: const [],
        playTo: 1000,
      ),
    );
    expect(card.addScore(1000), isTrue);
    expect(card.isOver, isFalse);
    expect(card.inFinalRound, isTrue);
    expect(card.currentPlayer, 1);
    expect(card.addScore(50), isTrue);
    expect(card.isOver, isFalse);
    expect(card.skipTurn(), isTrue);
    expect(card.isOver, isTrue);
    expect(card.winnerId, 'p0');
  });

  test('last-round off closes on the first post to the line', () {
    final card = ScorecardMatch.newGame(
      HouseRules.kids.copyWith(
        lastRoundAfterGoal: false,
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        playTo: 500,
      ),
    );
    expect(card.addScore(500), isTrue);
    expect(card.phase, TurnPhase.gameOver);
    expect(card.winnerId, 'p0');
  });

  test('undo restores the score, the chair, and a Farkle tally', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        seatNames: const ['Blair', 'Alex'],
      ),
    );
    card.addScore(300);
    card.skipTurn(sixDie: true);
    expect(card.currentPlayer, 0);
    expect(card.players[1].farklesThisGame, 1);
    expect(card.undo(), isTrue);
    expect(card.players[1].farklesThisGame, 0);
    expect(card.players[1].sixDieFarklesThisGame, 0);
    expect(card.currentPlayer, 1);
    expect(card.players[0].score, 300);
    expect(card.undo(), isTrue);
    expect(card.players[0].score, 0);
    expect(card.currentPlayer, 0);
    expect(card.log, isEmpty);
    expect(card.canUndo, isFalse);
    expect(card.undo(), isFalse);
  });

  test('editing or deleting a posted score replays the pad', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        seatNames: const ['Blair', 'Alex'],
      ),
    );
    card.addScore(100);
    card.addScore(250);
    expect(card.editTurn(0, 400), isTrue);
    expect(card.players[0].score, 400);
    expect(card.players[1].score, 250);
    expect(card.log.first.points, 400);
    expect(card.deleteTurn(1), isTrue);
    expect(card.players[1].score, 0);
    expect(card.currentPlayer, 1);
    expect(card.log, hasLength(1));
  });

  test('rename keeps the typed spelling on the pad and the log', () {
    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        seatNames: const ['You', 'Alex'],
      ),
    );
    card.addScore(50);
    card.renameSeat(0, 'Grandma');
    expect(card.players[0].name, 'Grandma');
    expect(card.log.single.name, 'Grandma');
    card.renameSeat(0, '   ');
    expect(card.players[0].name, 'Grandma');
  });
}
