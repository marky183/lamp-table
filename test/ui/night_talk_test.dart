import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> seated() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  Widget listen(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => FarklePage(session: session),
      ),
    );
  }

  testWidgets('felt slip shows an opening bank; leave keeps a match note', (
    tester,
  ) async {
    final session = await seated();
    session.draft = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 2,
    );
    session.match = FarkleMatch.newGame(
      session.draft,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    for (final die in session.match!.liveDice) {
      if (die.face == 1 || die.face == 5) {
        await session.toggleDie(die.id);
      }
    }
    await session.bank();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('table-talk-slip')), findsOneWidget);
    expect(find.textContaining('on the board'), findsOneWidget);
    expect(find.byKey(const Key('talk-plaque')), findsNothing);
    expect(find.textContaining('Sequence'), findsNothing);

    session.askToLeaveTable();
    await tester.pump();
    expect(find.byKey(const Key('leave-confirm')), findsOneWidget);
    expect(find.byKey(const Key('night-talk-note')), findsOneWidget);
    expect(find.textContaining('Parked'), findsOneWidget);
  });

  testWidgets('closed pad shows the night note; mixed Lamp Farkle remarks', (
    tester,
  ) async {
    final session = await seated();
    session.draft = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 3,
      aiSeats: const [2],
    );
    session.match = FarkleMatch.newGame(
      session.draft,
      rng: ScriptedDiceRng([2, 3, 4, 6, 2, 4]),
    );
    session.match!.currentPlayer = 2;
    session.surface = AppSurface.play;
    await session.driveAiSeat();
    expect(session.feltNote, contains('Lamp'));

    session.match!.players[0].score = 10500;
    session.match!.players[0].onBoard = true;
    session.match!.players[0].bestBankThisGame = 1500;
    session.match!.players[1].score = 8000;
    session.match!.players[1].farklesThisGame = 3;
    session.match!.winnerId = session.match!.players[0].id;
    session.match!.winnerIds = [session.match!.players[0].id];
    session.match!.phase = TurnPhase.gameOver;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('night-talk-note')), findsOneWidget);
    expect(find.textContaining('take the pad'), findsWidgets);
    expect(find.textContaining('Sequence'), findsNothing);
  });
}
