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

  Future<TableSession> seatedPlay() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.players[0].name = 'Blair';
    match.roll();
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

  testWidgets('stands show BANKED, this toss, and the race line', (
    tester,
  ) async {
    final session = await seatedPlay();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.textContaining('FIRST TO 10,000'), findsOneWidget);
    expect(find.byKey(const Key('race-line')), findsOneWidget);
    expect(find.text('Opening: need 500'), findsWidgets);
    expect(find.text('BANKED'), findsWidgets);
    expect(find.text('◆  ◆  ◆'), findsNothing);
    expect(find.text('this toss —'), findsOneWidget);
    expect(find.text('SCORE'), findsOneWidget);
  });

  testWidgets('this toss is the live hold, sitting is earlier in the turn', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 6, 6, 5, 2, 3, 4, 6]),
    );
    match.roll();
    for (final die in match.liveDice) {
      if (die.face == 1) match.toggleDie(die.id);
    }
    session.match = match;
    session.surface = AppSurface.play;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.text('+100 this toss'), findsOneWidget);
    expect(find.textContaining('sitting'), findsNothing);

    expect(match.roll(), isTrue);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.text('100 sitting'), findsOneWidget);
    expect(find.text('+100 this toss'), findsNothing);
  });

  testWidgets('SCORE plaque opens the linen pad; stands do not', (tester) async {
    final session = await seatedPlay();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('score-plaque')), findsOneWidget);
    await tester.tap(find.byKey(const Key('score-plaque')));
    await tester.pump();
    expect(session.scorePadOpen, isTrue);
    expect(find.byKey(const Key('score-pad')), findsOneWidget);
    expect(find.text('SCORE CARD'), findsOneWidget);
    expect(find.byKey(const Key('score-pad-race')), findsOneWidget);
    expect(find.text('Blair 0  ·  Lamp 0'), findsWidgets);
    expect(find.text('THE RACE'), findsOneWidget);
    expect(find.text('OFFICIAL LINES'), findsOneWidget);
    expect(find.text('Single 1'), findsOneWidget);
    expect(find.text('THIS TOSS'), findsOneWidget);
    expect(find.textContaining('These can score'), findsOneWidget);
    expect(find.textContaining('Bank now'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('close-score-pad')));
    await tester.tap(find.byKey(const Key('close-score-pad')));
    await tester.pump();
    expect(session.scorePadOpen, isFalse);
    expect(find.byKey(const Key('score-pad')), findsNothing);

    await tester.tap(find.byKey(const Key('score-stand-p0')));
    await tester.pump();
    expect(find.byKey(const Key('score-pad')), findsNothing);
    expect(session.scorePadOpen, isFalse);
  });

  testWidgets('race line updates after a bank', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    match.bank();
    session.match = match;
    session.surface = AppSurface.play;

    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.text('1,050'), findsWidgets);
    expect(find.textContaining('Up 1,050'), findsOneWidget);
  });
}
