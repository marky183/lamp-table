import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/friends/friends_page.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/rules/house_rules_page.dart';
import 'package:lamp_table/ui/widgets/plaques.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> playSession({bool rolled = true}) async {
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
    if (rolled) match.roll();
    session.match = match;
    session.surface = AppSurface.play;
    return session;
  }

  Widget listenPlay(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => FarklePage(session: session),
      ),
    );
  }

  Widget listen(TableSession session, Widget Function() page) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => page(),
      ),
    );
  }

  testWidgets('rail plaques carry an engraved mark so they scan as buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RailPlaque(label: 'SCORE', mark: RailMark.score, onTap: () {}),
        ),
      ),
    );
    expect(find.text('SCORE'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.byIcon(Icons.scoreboard_outlined), findsNothing);
  });

  testWidgets('LEAVE is on the play surface and confirms a live match', (
    tester,
  ) async {
    final session = await playSession();
    await tester.pumpWidget(listenPlay(session));
    await tester.pump();
    expect(find.byKey(const Key('leave-table')), findsOneWidget);
    expect(find.text('LEAVE'), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    await tester.tap(find.byKey(const Key('leave-table')));
    await tester.pump();
    expect(find.byKey(const Key('leave-confirm')), findsOneWidget);
    expect(find.text('Leave this game?'), findsOneWidget);
    expect(find.text('Tray keeps it. Leave clears it.'), findsOneWidget);
    expect(find.text('STAY'), findsOneWidget);
    expect(find.byKey(const Key('park-table')), findsOneWidget);
    expect(find.text('TRAY'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byIcon(Icons.logout), findsNothing);
    expect(find.byIcon(Icons.door_front_door), findsNothing);
    expect(find.byIcon(Icons.meeting_room_outlined), findsNothing);
    expect(find.byType(Icon), findsNothing);
    await tester.tap(find.byKey(const Key('cancel-leave')));
    await tester.pump();
    expect(session.match, isNotNull);
    expect(find.byKey(const Key('leave-confirm')), findsNothing);

    await tester.tap(find.byKey(const Key('leave-table')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('confirm-leave')));
    await tester.pump();
    expect(session.match, isNull);
    expect(session.surface, AppSurface.room);
  });

  testWidgets('BACK on the score pad closes the pad, not the match', (
    tester,
  ) async {
    final session = await playSession();
    await tester.pumpWidget(listenPlay(session));
    await tester.pump();
    await tester.tap(find.byKey(const Key('score-plaque')));
    await tester.pump();
    expect(session.scorePadOpen, isTrue);
    expect(find.byKey(const Key('back-table')), findsOneWidget);
    await tester.tap(find.byKey(const Key('back-table')));
    await tester.pump();
    expect(session.scorePadOpen, isFalse);
    expect(session.match, isNotNull);
    expect(session.surface, AppSurface.play);
  });

  testWidgets('farkle overlay uses a large Hand to control', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.passAndPlay, humanCount: 2),
      rng: ScriptedDiceRng([2, 3, 4, 6, 2, 3]),
    );
    match.roll();
    expect(match.phase, TurnPhase.farkled);
    session.match = match;
    session.surface = AppSurface.play;

    await tester.pumpWidget(listenPlay(session));
    await tester.pump();
    expect(find.byKey(const Key('handoff-bar')), findsOneWidget);
    expect(find.textContaining('Hand to'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsNothing);
  });

  testWidgets('home empty state is one short instruction on a slip', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store);
    await tester.pumpWidget(
      listen(session, () => HomeRoomPage(session: session)),
    );
    await tester.pump();
    expect(find.textContaining('Ivory dice on the tray'), findsOneWidget);
    expect(find.byKey(const Key('room-run-box')), findsOneWidget);
    expect(find.text('TAP THE TRAY'), findsNothing);
    expect(find.text('FRIENDS'), findsOneWidget);
    expect(find.text('YOU'), findsOneWidget);
    expect(find.byIcon(Icons.people_outline), findsNothing);
    expect(find.byIcon(Icons.person_outline), findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(find.byIcon(Icons.child_care_outlined), findsNothing);
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('rules and friends pads have a BACK plaque', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store);
    session.surface = AppSurface.rules;
    await tester.pumpWidget(
      listen(session, () => HouseRulesPage(session: session)),
    );
    await tester.pump();
    expect(find.byKey(const Key('back-table')), findsOneWidget);
    await tester.tap(find.byKey(const Key('back-table')));
    await tester.pump();
    expect(session.surface, AppSurface.room);

    session.surface = AppSurface.friends;
    await tester.pumpWidget(
      listen(session, () => FriendsPage(session: session)),
    );
    await tester.pump();
    expect(find.byKey(const Key('back-table')), findsOneWidget);
  });
}
