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

  Future<TableSession> lampFarkle({
    HouseRules? rules,
    int current = 1,
    List<int> faces = const [2, 3, 4, 6, 2, 3],
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      rules ?? HouseRules.official,
      rng: ScriptedDiceRng(faces),
    );
    match.currentPlayer = current;
    match.roll();
    expect(match.phase, TurnPhase.farkled);
    expect(match.actor.isAi, isTrue);
    session.match = match;
    session.surface = AppSurface.play;
    return session;
  }

  Widget listen(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => FarklePage(session: session),
      ),
    );
  }

  testWidgets('Lamp Farkle names the miss, holds, then one tap lets You pour', (
    tester,
  ) async {
    final session = await lampFarkle();
    await tester.pumpWidget(listen(session));
    await tester.pump();

    expect(find.byKey(const Key('ai-farkle-beat')), findsOneWidget);
    expect(find.byKey(const Key('ai-farkle-title')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('ai-farkle-title'))).data,
      contains('FARKLED'),
    );
    expect(find.byKey(const Key('ai-farkle-who')), findsOneWidget);
    expect(find.text('Lamp'), findsOneWidget);
    expect(find.text('The turn is gone.'), findsOneWidget);
    expect(find.text('Hand the cup to'), findsOneWidget);
    expect(find.text('You'), findsWidgets);
    expect(find.byKey(const Key('handoff-bar')), findsOneWidget);
    expect(find.text('The miss stays a moment'), findsOneWidget);

    final beat = tester.getSize(find.byKey(const Key('ai-farkle-beat')));
    final screen = tester.getSize(find.byType(MaterialApp));
    expect(beat.width, screen.width);
    expect(beat.height, screen.height);

    await tester.tap(find.byKey(const Key('handoff-bar')));
    await tester.pump();
    expect(session.match!.phase, TurnPhase.farkled);
    expect(find.byKey(const Key('ai-farkle-beat')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ai-farkle-beat')));
    await tester.pump();
    expect(session.match!.phase, TurnPhase.farkled);

    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining("I'm You — start the turn"), findsOneWidget);

    await tester.tap(find.byKey(const Key('handoff-bar')));
    await tester.pump();
    expect(session.match!.phase, TurnPhase.awaitingRoll);
    expect(session.match!.actor.isAi, isFalse);
    expect(find.byKey(const Key('ai-farkle-beat')), findsNothing);
    expect(session.match!.canRoll, isTrue);
  });

  testWidgets('mixed table Lamp Farkle hands the cup to the next human', (
    tester,
  ) async {
    final session = await lampFarkle(
      rules: HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 4,
        aiSeats: const [1],
      ),
      current: 1,
      faces: const [2, 3, 4, 6, 2, 4],
    );
    expect(session.match!.actor.name, 'Lamp');
    expect(session.handoffSeat?.name, 'Sam');

    await tester.pumpWidget(listen(session));
    await tester.pump();

    expect(find.byKey(const Key('ai-farkle-beat')), findsOneWidget);
    expect(find.text('The turn is gone.'), findsOneWidget);
    expect(find.text('Hand the cup to'), findsOneWidget);
    expect(find.text('Sam'), findsWidgets);
    expect(find.text('The miss stays a moment'), findsOneWidget);

    await tester.tap(find.byKey(const Key('handoff-bar')));
    await tester.pump();
    expect(session.match!.phase, TurnPhase.farkled);

    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining("I'm Sam — start the turn"), findsOneWidget);

    await tester.tap(find.byKey(const Key('handoff-bar')));
    await tester.pump();
    expect(session.match!.phase, TurnPhase.awaitingRoll);
    expect(session.match!.currentPlayer, 2);
    expect(session.match!.actor.name, 'Sam');
    expect(session.match!.canRoll, isTrue);
  });
}
