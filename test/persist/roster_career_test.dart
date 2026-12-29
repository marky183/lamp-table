import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/scorecard.dart';
import 'package:lamp_table/persist/career.dart';
import 'package:lamp_table/persist/roster.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('roster remembers a name across a fresh store', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final roster = PlayerRoster()
      ..remember('Blair')
      ..remember('Alex');
    expect(roster.remember('blair').id, 'blair');
    expect(roster.players, hasLength(2));
    await store.saveRoster(roster);

    final again = TableStore();
    await again.init();
    final loaded = again.loadRoster();
    expect(loaded.byId('blair')?.name, 'Blair');
    expect(loaded.recent.map((p) => p.name), containsAll(['Blair', 'Alex']));
  });

  test('career folds dice and scorecard once per match id', () {
    final roster = PlayerRoster();
    final book = CareerBook();
    final dice = FarkleMatch.newGame(
      HouseRules.official.copyWith(
        lastRoundAfterGoal: false,
        playTo: 500,
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        aiSeats: const [],
        seatNames: const ['Blair', 'Alex'],
      ),
      rng: ScriptedDiceRng([2, 2, 2, 3, 4, 6]),
    );
    dice.players[0].score = 1200;
    dice.players[0].bestBankThisGame = 700;
    dice.players[0].farklesThisGame = 2;
    dice.players[0].maxDeficitThisGame = 400;
    dice.players[1].score = 400;
    dice.players[1].farklesThisGame = 1;
    dice.winnerId = 'p0';
    dice.winnerIds = const ['p0'];
    dice.phase = TurnPhase.gameOver;

    book.foldMatch(
      players: dice.players,
      winnerIds: dice.winnerIds,
      scorecard: false,
      youName: 'Blair',
      roster: roster,
      matchId: 'dice-1',
    );
    book.foldMatch(
      players: dice.players,
      winnerIds: dice.winnerIds,
      scorecard: false,
      youName: 'Blair',
      roster: roster,
      matchId: 'dice-1',
    );
    expect(book.chair('blair', 'Blair').wins, 1);
    expect(book.chair('blair', 'Blair').games, 1);
    expect(book.chair('blair', 'Blair').farkles, 2);
    expect(book.chair('blair', 'Blair').bestBank, 700);
    expect(book.chair('blair', 'Blair').bestComeback, 400);
    expect(book.chair('alex', 'Alex').wins, 0);
    expect(book.tableGames, 1);
    expect(book.avgFarklesPerGame, 3);

    final card = ScorecardMatch.newGame(
      HouseRules.official.copyWith(
        lastRoundAfterGoal: false,
        playTo: 500,
        mode: PlayMode.passAndPlay,
        humanCount: 2,
        seatNames: const ['Blair', 'Sam'],
      ),
    );
    card.addScore(800);
    expect(card.isOver, isTrue);
    book.foldMatch(
      players: card.players,
      winnerIds: card.winnerIds,
      scorecard: true,
      youName: 'Blair',
      roster: roster,
      matchId: 'card-1',
    );
    expect(book.chair('blair', 'Blair').wins, 2);
    expect(book.chair('blair', 'Blair').bestBank, 800);
    expect(book.chair('sam', 'Sam').games, 1);
    expect(book.chair('blair', 'Blair').lastMatch?.scorecard, isTrue);
  });

  test('career round-trips through the table store', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final book = CareerBook()
      ..tableGames = 2
      ..tableFarkles = 5
      ..chair('blair', 'Blair').wins = 2
      ..chair('blair', 'Blair').games = 2;
    await store.saveCareer(book);
    final again = TableStore();
    await again.init();
    final loaded = again.loadCareer();
    expect(loaded.chair('blair', 'Blair').wins, 2);
    expect(loaded.tableGames, 2);
  });
}
