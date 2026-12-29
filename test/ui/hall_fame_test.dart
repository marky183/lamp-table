import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/hall/hall_page.dart';
import 'package:lamp_table/ui/help/help_sheet.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
import 'package:lamp_table/ui/title/title_page.dart';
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

  testWidgets('Hall of Fame opens from Help and from sit-down', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.surface = AppSurface.room;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => session.helpOpen
              ? HelpSheet(session: session)
              : session.surface == AppSurface.hall
              ? HallPage(session: session)
              : HomeRoomPage(session: session),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('room-hall')), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-rail')));
    await tester.pump();
    expect(find.byKey(const Key('help-hall')), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-hall')));
    await tester.pump();
    expect(session.surface, AppSurface.hall);
    expect(find.text('HALL OF FAME'), findsOneWidget);
    expect(find.byKey(const Key('hall-empty')), findsOneWidget);
  });

  testWidgets('title HALL opens the plaque', (tester) async {
    phoneView(tester);
    final session = await fresh();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => session.surface == AppSurface.hall
              ? HallPage(session: session)
              : TitlePage(session: session),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.byKey(const Key('title-hall')), findsOneWidget);
    await tester.tap(find.byKey(const Key('title-hall')));
    await tester.pump();
    expect(session.surface, AppSurface.hall);
  });

  testWidgets('scorecard posts add themselves and write a turn log', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.setSetupCount(2);
    session.setScorecardOnly(true);
    session.setSeatName(0, 'Blair');
    session.setSeatName(1, 'Alex');
    await session.dealMeIn();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => ScorecardPage(session: session),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('scorecard-total')), findsOneWidget);
    expect(find.textContaining('Nothing posts until POST'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('scorecard-amount')), '300');
    await tester.pump();
    expect(find.byKey(const Key('scorecard-preview')), findsOneWidget);
    expect(find.textContaining('→'), findsWidgets);
    await tester.tap(find.byKey(const Key('scorecard-post')));
    await tester.pump();
    expect(session.scorecard!.players[0].score, 300);
    expect(session.scorecard!.currentPlayer, 1);
    expect(find.byKey(const Key('scorecard-log')), findsOneWidget);
    expect(find.textContaining('+300'), findsOneWidget);
  });

  testWidgets('setup roster chips fill the next empty chair', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.roster.remember('Blair');
    session.surface = AppSurface.setup;
    session.setupStep = SetupStep.names;
    session.setSetupCount(3);
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => SetupTablePage(session: session),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('setup-roster-blair')), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-roster-blair')));
    await tester.pump();
    expect(session.draft.seatNames[0], 'Blair');
  });

  testWidgets('finished scorecard lands on the Hall plaque', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.setSetupCount(2);
    session.setScorecardOnly(true);
    session.setSeatName(0, 'Blair');
    session.setSeatName(1, 'Alex');
    await session.dealMeIn();
    await session.postScorecard(10000);
    await session.skipScorecardSeat();
    expect(session.scorecard!.isOver, isTrue);
    expect(session.career.chair('blair', 'Blair').wins, 1);
    session.surface = AppSurface.hall;
    await tester.pumpWidget(MaterialApp(home: HallPage(session: session)));
    await tester.pump();
    expect(find.byKey(const Key('hall-empty')), findsNothing);
    expect(find.textContaining('Blair'), findsWidgets);
    expect(find.textContaining('MOST WINS'), findsOneWidget);
  });
}
