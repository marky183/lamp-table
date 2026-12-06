import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> session() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  test('a saved Run does not block starting Farkle or Go Fish', () async {
    final table = await session();
    table.setRunTable(true);
    table.setSetupCount(2);
    await table.dealMeIn();
    expect(table.run, isNotNull);
    expect(table.foreground, 'run');
    final board = table.run;

    await table.startShelfTable(
      gameId: 'farkle',
      seats: 3,
      mood: AiTemper.steady,
      lampSeats: const {1, 2},
    );
    expect(table.match, isNotNull);
    expect(table.run, same(board));
    expect(table.foreground, 'farkle');
    expect(table.surface, AppSurface.play);

    await table.startShelfTable(
      gameId: 'go-fish',
      seats: 3,
      mood: AiTemper.cozy,
      lampSeats: const {1, 2},
    );
    expect(table.fish, isNotNull);
    expect(table.fish!.seatCount, 3);
    expect(table.run, same(board));
    expect(table.match, isNotNull);
    expect(table.foreground, 'go-fish');

    table.resumeGame('run');
    expect(table.foreground, 'run');
    table.resumeGame('farkle');
    expect(table.foreground, 'farkle');
  });

  test('house rules stay on their own game and stay editable', () async {
    final table = await session();
    table.setRunTable(true);
    table.setSetupCount(2);
    await table.dealMeIn();
    expect(table.rulesAreLocked, isTrue);

    final board = table.run;
    table.tuneShelf(
      'farkle',
      HouseRules.official.copyWith(playTo: 5000, onTheBoard: 0),
    );
    expect(table.run, same(board));
    expect(table.rulesForShelf('farkle').playTo, 5000);
    expect(table.rulesForShelf('farkle').runTable, isFalse);
    expect(table.rulesForShelf('run').runTable, isTrue);

    table.tuneShelf(
      'run',
      table.rulesForShelf('run').copyWith(runLayout: 'lantern'),
    );
    expect(table.rulesForShelf('run').runLayout, 'lantern');
    expect(table.rulesForShelf('farkle').playTo, 5000);

    final again = TableSession(table.store);
    await again.hydrate();
    expect(again.rulesForShelf('farkle').playTo, 5000);
    expect(again.rulesForShelf('run').runLayout, 'lantern');
  });
}
