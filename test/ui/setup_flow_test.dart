import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero
      ..surface = AppSurface.room;
  }

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('tray asks how many, then names, then deals', (tester) async {
    phoneView(tester);
    final session = await fresh();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => session.surface == AppSurface.setup
              ? SetupTablePage(session: session)
              : HomeRoomPage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('house-tray')));
    await tester.pump();
    expect(session.surface, AppSurface.setup);
    expect(find.byKey(const Key('setup-count-title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-count-4')));
    await tester.pump();
    expect(session.draft.seatCount, 4);
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    expect(find.byKey(const Key('setup-names-title')), findsOneWidget);
    expect(find.byKey(const Key('setup-name-p0')), findsOneWidget);
    expect(find.byKey(const Key('setup-lamp-p1')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('setup-name-p1')), 'Blair');
    await tester.pump();
    expect(session.draft.seatNames[1], 'Blair');
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pump();
    expect(session.match, isNotNull);
    expect(session.match!.players.length, 4);
    expect(session.match!.players[1].name, 'Blair');
    expect(session.surface, AppSurface.play);
  });

  testWidgets('Friends coming is a stub, not Firebase', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.surface = AppSurface.setup;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => SetupTablePage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-kind-friends')));
    await tester.pump();
    expect(find.byKey(const Key('friends-coming')), findsOneWidget);
    expect(find.textContaining('Invite codes'), findsOneWidget);
    expect(session.draft.mode, isNot(PlayMode.friendAsync));
  });

  testWidgets('scorecard kind deals a named pad without dice', (tester) async {
    final session = await fresh();
    session.setSetupCount(3);
    session.setScorecardOnly(true);
    session.setSeatName(0, 'You');
    session.setSeatName(1, 'Alex');
    session.setSeatName(2, 'Sam');
    await session.dealMeIn();
    expect(session.scorecard, isNotNull);
    expect(session.match, isNull);
    expect(session.scorecard!.players.map((p) => p.name), ['You', 'Alex', 'Sam']);
    await session.postScorecard(350);
    expect(session.scorecard!.players[0].score, 350);
    expect(session.scorecard!.currentPlayer, 1);
  });
}
