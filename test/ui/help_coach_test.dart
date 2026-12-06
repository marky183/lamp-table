import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/shell/play_surface.dart';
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

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
  }

  Widget listenPlay(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => FarklePage(session: session),
      ),
    );
  }

  Widget listenRoom(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => HomeRoomPage(session: session),
      ),
    );
  }

  testWidgets('portrait Help from the play crown covers the pad, not the pour', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    session.match!.roll();
    session.surface = AppSurface.play;
    await tester.pumpWidget(listenPlay(session));
    await tester.pump();

    expect(find.byKey(const Key('help-plaque')), findsOneWidget);
    final help = tester.getRect(find.byKey(const Key('help-plaque')));
    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    expect(help.bottom, lessThan(bank.top - 16));

    await tester.tap(find.byKey(const Key('help-plaque')));
    await tester.pump();
    expect(find.byKey(const Key('help-sheet')), findsOneWidget);
    expect(find.text('HOW TO PLAY FARKLE'), findsOneWidget);
    expect(find.textContaining('Official is simple'), findsOneWidget);
    expect(find.textContaining('Put the tray down'), findsOneWidget);
    expect(find.textContaining('Cozy banks early'), findsOneWidget);
    expect(find.textContaining('2–8 pass'), findsOneWidget);
    expect(find.textContaining('Wins, a high score'), findsOneWidget);
  });

  testWidgets('room rail HELP opens the same sheet; coach reopens from it', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.surface = AppSurface.room;
    await tester.pumpWidget(listenRoom(session));
    await tester.pump();

    expect(find.text('UNLOCK'), findsNothing);
    expect(find.byKey(const Key('help-rail')), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-rail')));
    await tester.pump();
    expect(find.byKey(const Key('help-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('help-coach')));
    await tester.pump();
    expect(session.helpOpen, isFalse);
    expect(session.coachOpen, isTrue);
    expect(find.byKey(const Key('coach-slip-0')), findsOneWidget);
    expect(find.textContaining('Tap ROLL'), findsOneWidget);
  });

  testWidgets('first deal shows four skippable beats; Don’t show again sticks', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    await session.dealMeIn();
    expect(session.coachOpen, isTrue);
    await tester.pumpWidget(listenPlay(session));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-0')), findsOneWidget);

    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-3')), findsOneWidget);
    expect(find.textContaining('Hand to the next human'), findsOneWidget);

    await tester.tap(find.byKey(const Key('coach-dont')));
    await tester.pump();
    expect(session.coachOpen, isFalse);
    expect(session.coachSeen, isTrue);
    expect(find.byKey(const Key('coach-slip-0')), findsNothing);

    session.match = null;
    await session.dealMeIn();
    expect(session.coachOpen, isFalse);
  });

  testWidgets('Skip hides the coach for this sitting only', (tester) async {
    phoneView(tester);
    final session = await fresh();
    await session.dealMeIn();
    await tester.pumpWidget(listenPlay(session));
    await tester.pump();
    await tester.tap(find.byKey(const Key('coach-skip')));
    await tester.pump();
    expect(session.coachOpen, isFalse);
    expect(session.coachSeen, isFalse);

    session.match = null;
    await session.dealMeIn();
    expect(session.coachOpen, isTrue);
  });

  Widget listenRun(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => PlaySurface(session: session),
      ),
    );
  }

  testWidgets('first Run deal shows five skippable beats; Don’t show again sticks', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    expect(session.coachOpen, isTrue);
    expect(session.coachSeen, isFalse);
    expect(session.runCoachSeen, isFalse);
    await tester.pumpWidget(listenRun(session));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-0')), findsOneWidget);
    expect(find.textContaining('matching open square'), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);

    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-1')), findsOneWidget);
    expect(find.textContaining('four corners'), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-2')), findsOneWidget);
    expect(find.textContaining('Two eyes'), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-3')), findsOneWidget);
    expect(find.textContaining('Five in a row is a run'), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pump();
    expect(find.byKey(const Key('coach-slip-4')), findsOneWidget);
    expect(find.textContaining('Cozy completes first'), findsOneWidget);

    await tester.tap(find.byKey(const Key('coach-dont')));
    await tester.pump();
    expect(session.coachOpen, isFalse);
    expect(session.runCoachSeen, isTrue);
    expect(session.coachSeen, isFalse);
    expect(find.byKey(const Key('coach-slip-0')), findsNothing);

    await session.clearTable();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    expect(session.coachOpen, isFalse);
  });

  testWidgets('Run Help from the play crown; coach reopens from it', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    session.skipCoach();
    session.surface = AppSurface.play;
    await tester.pumpWidget(listenRun(session));
    await tester.pump();

    expect(find.byKey(const Key('help-plaque')), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-plaque')));
    await tester.pump();
    expect(find.byKey(const Key('help-sheet')), findsOneWidget);
    expect(find.text('HOW TO PLAY RUN'), findsOneWidget);
    expect(find.text('HOW TO PLAY FARKLE'), findsNothing);
    expect(find.byKey(const Key('help-coach-top')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('help-coach-top'))).dy,
      lessThan(tester.getTopLeft(find.text('HOW TO PLAY RUN')).dy),
    );
    expect(find.textContaining('Official is the stock 10×10'), findsOneWidget);
    expect(find.textContaining('twins together'), findsOneWidget);
    expect(find.textContaining('3v3'), findsOneWidget);
    expect(find.textContaining('Cozy completes first'), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('help-coach')));
    await tester.tap(find.byKey(const Key('help-coach')));
    await tester.pump();
    expect(session.helpOpen, isFalse);
    expect(session.coachOpen, isTrue);
    expect(find.byKey(const Key('coach-slip-0')), findsOneWidget);
    expect(find.textContaining('matching open square'), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('room Help on a Run night opens Run-first, not dice', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.surface = AppSurface.room;
    await tester.pumpWidget(listenRoom(session));
    await tester.pump();
    await tester.tap(find.byKey(const Key('help-rail')));
    await tester.pump();
    expect(find.byKey(const Key('help-sheet')), findsOneWidget);
    expect(find.text('HOW TO PLAY RUN'), findsOneWidget);
    expect(find.text('HOW TO PLAY FARKLE'), findsNothing);
    expect(find.byKey(const Key('help-coach-top')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('Run Skip hides the coach for this sitting only', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    await tester.pumpWidget(listenRun(session));
    await tester.pump();
    await tester.tap(find.byKey(const Key('coach-skip')));
    await tester.pump();
    expect(session.coachOpen, isFalse);
    expect(session.runCoachSeen, isFalse);

    await session.clearTable();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    expect(session.coachOpen, isTrue);
  });
}
