import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  test('Farkle restart keeps seats and clears Continue', () async {
    final session = await fresh();
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
    session.setSeatName(1, 'Bea');
    await session.dealMeIn();
    session.match!.roll();
    final rules = session.match!.rules.playTo;
    session.askNewGame();
    expect(session.newGameConfirm, isTrue);
    session.keepPlaying();
    expect(session.newGameConfirm, isFalse);
    expect(session.match, isNotNull);

    session.askNewGame();
    await session.restartSameGame();
    expect(session.match, isNotNull);
    expect(session.match!.players.map((p) => p.name), ['Ada', 'Bea']);
    expect(session.match!.rules.playTo, rules);
    expect(session.match!.players.every((p) => p.score == 0), isTrue);
    expect(session.surface, AppSurface.play);

    session.askNewGame();
    await session.backToSetupFromNewGame();
    expect(session.match, isNull);
    expect(session.surface, AppSurface.setup);
    final cold = TableSession(session.store);
    await cold.hydrate();
    expect(cold.match, isNull);
  });

  test('parked Farkle Start uses the new names', () async {
    final session = await fresh();
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
    session.setSeatName(1, 'Bea');
    await session.dealMeIn();
    session.match!.roll();
    session.putTheTrayDown();
    session.setSeatName(0, 'Nia');
    session.setSeatName(1, 'Omar');
    await session.dealMeIn();
    expect(session.match!.players.map((p) => p.name), ['Nia', 'Omar']);
    expect(session.match!.players.every((p) => p.score == 0), isTrue);
  });

  test('Go Fish, Run, and Scorecard restart and clear Continue', () async {
    final session = await fresh();

    await session.startShelfTable(
      gameId: 'go-fish',
      seats: 2,
      mood: session.draft.aiTemper,
      lampSeats: const {},
      seatNames: const ['Ada', 'Bea'],
    );
    session.askNewGame();
    await session.restartSameGame();
    expect(session.fish!.seats.map((s) => s.name), ['Ada', 'Bea']);
    await session.backToSetupFromNewGame();
    expect(session.fish, isNull);

    await session.startShelfTable(
      gameId: 'run',
      seats: 2,
      mood: session.draft.aiTemper,
      lampSeats: const {},
      seatNames: const ['Ada', 'Bea'],
    );
    session.askNewGame();
    await session.restartSameGame();
    expect(session.run, isNotNull);
    expect(session.run!.players.map((p) => p.name), ['Ada', 'Bea']);
    await session.backToSetupFromNewGame();
    expect(session.run, isNull);

    session.setScorecardOnly(true);
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
    session.setSeatName(1, 'Bea');
    await session.dealMeIn();
    session.askNewGame();
    await session.restartSameGame();
    expect(session.scorecard, isNotNull);
    expect(session.scorecard!.players.map((s) => s.name), ['Ada', 'Bea']);
    await session.backToSetupFromNewGame();
    expect(session.scorecard, isNull);

    final cold = TableSession(session.store);
    await cold.hydrate();
    expect(cold.fish, isNull);
    expect(cold.run, isNull);
    expect(cold.scorecard, isNull);
  });

  test('Lamp turn does not open New game', () async {
    final session = await fresh();
    await session.startShelfTable(
      gameId: 'farkle',
      seats: 2,
      mood: AiTemper.steady,
      lampSeats: const {1},
      seatNames: const ['Ada', 'Lamp'],
    );
    session.match!.currentPlayer = 1;
    expect(session.match!.actor.isAi, isTrue);
    session.askNewGame();
    expect(session.newGameConfirm, isFalse);
  });

  test('LEAVE clears the parked Farkle and TRAY keeps it', () async {
    final session = await fresh();
    await session.dealMeIn();
    session.askToLeaveTable();
    session.putTheTrayDown();
    expect(session.match, isNotNull);

    session.resumeMatch();
    session.askToLeaveTable();
    await session.confirmLeave();
    expect(session.match, isNull);
    expect(session.surface, AppSurface.room);
  });
}
