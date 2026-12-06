import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/pad_ledger.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ledger round-trips a finished pad and skips a duplicate match id', () {
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 1, 1, 1]),
    );
    match.players.first.score = 10400;
    match.winnerId = 'p0';
    match.phase = TurnPhase.gameOver;
    final first = PadResult.fromMatch(
      match,
      youName: 'Blair',
      matchId: 'm-one',
    );
    final ledger = PadLedger();
    ledger.add(first);
    ledger.add(PadResult.fromMatch(match, youName: 'Blair', matchId: 'm-one'));
    expect(ledger.results, hasLength(1));
    expect(ledger.winsFor('Blair'), 1);
    expect(ledger.highScoreFor('Blair'), 10400);

    final copy = PadLedger.fromJson(ledger.toJson());
    expect(copy.winsFor('Blair'), 1);
    expect(copy.results.single.winnerName, 'Blair');
    expect(copy.results.single.matchId, 'm-one');
  });

  test('table store keeps the ledger across a fresh store', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final ledger = PadLedger()
      ..add(
        PadResult(
          finishedAt: DateTime.utc(2026, 9, 7),
          winnerId: 'p0',
          winnerName: 'Blair',
          scores: const [
            PadSeatScore(id: 'p0', name: 'Blair', score: 10200),
            PadSeatScore(id: 'p1', name: 'Lamp', score: 4500),
          ],
          playTo: 10000,
          humanCount: 1,
          mode: PlayMode.soloVsAi,
          matchId: 'm-keep',
        ),
      );
    await store.saveLedger(ledger);

    final again = TableStore();
    await again.init();
    final loaded = again.loadLedger();
    expect(loaded.winsFor('Blair'), 1);
    expect(loaded.highScoreFor('Blair'), 10200);
  });
}
