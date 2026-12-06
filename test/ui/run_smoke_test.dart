import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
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
      ..tossPause = Duration.zero
      ..surface = AppSurface.room;
  }

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('tray deals a two-chair Official Run', (tester) async {
    phoneView(tester);
    final session = await fresh();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('room-run')), findsOneWidget);
    await tester.tap(find.byKey(const Key('room-run')));
    await tester.pump();
    expect(session.draft.runTable, isTrue);
    expect(find.byKey(const Key('setup-kind-run')), findsOneWidget);
    expect(find.text('Run · chips on the board'), findsOneWidget);
    expect(find.byKey(const Key('setup-count-8')), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-count-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pumpAndSettle();
    expect(session.run, isNotNull);
    expect(session.run!.players.length, 2);
    expect(session.run!.players[0].hand.length, 7);
    expect(session.match, isNull);
    expect(find.byKey(const Key('run-board')), findsOneWidget);
    expect(find.byKey(const Key('run-board-zoom')), findsOneWidget);
    expect(find.byKey(const Key('leave-table')), findsOneWidget);
    expect(find.byKey(const Key('help-plaque')), findsOneWidget);
    expect(find.byKey(const Key('run-house')), findsOneWidget);
    expect(find.byKey(const Key('coach-slip-0')), findsOneWidget);
    expect(find.byKey(const Key('run-hand')), findsOneWidget);
    expect(find.byKey(const Key('run-caddy')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
    expect(find.byKey(const Key('run-square-0-0')), findsOneWidget);
    expect(find.byKey(const Key('run-status')), findsOneWidget);
  });

  testWidgets('parking a live Run at the tray does not null-crash the room', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    expect(session.run, isNotNull);
    session.putTheTrayDown();
    await tester.pumpWidget(
      MaterialApp(home: HomeRoomPage(session: session)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('house-tray')), findsOneWidget);
    expect(find.textContaining('A night is open'), findsOneWidget);
  });

  testWidgets('a placed chip hands the phone to the other chair', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    final match = session.run!;
    final card = match.actor.hand.firstWhere(
      (c) => match.legalPlaces(c).isNotEmpty,
    );
    final at = match.legalPlaces(card).first;
    await session.playRunCard(card, at);
    await tester.pumpWidget(
      MaterialApp(home: PlaySurface(session: session)),
    );
    await tester.pump();
    expect(session.run!.phase, RunPhase.handingOff);
    expect(find.byKey(const Key('run-handoff')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('Run setup can seat Lamp; You vs Lamp skips Hand to', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.openRunSetup();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-count-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    expect(find.byKey(const Key('setup-lamp-mood')), findsOneWidget);
    expect(find.textContaining('LAMP MOOD'), findsOneWidget);
    expect(find.byKey(const Key('setup-ai-cozy')), findsOneWidget);
    expect(find.byKey(const Key('setup-ai-steady')), findsOneWidget);
    expect(find.byKey(const Key('setup-ai-sharp')), findsOneWidget);
    expect(find.byKey(const Key('setup-lamp-p1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-lamp-p1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pumpAndSettle();
    expect(session.run!.players[1].isAi, isTrue);
    expect(find.textContaining('Sequence'), findsNothing);
    final match = session.run!;
    final card = match.actor.hand.firstWhere(
      (c) => match.legalPlaces(c).isNotEmpty,
    );
    final at = match.legalPlaces(card).first;
    await session.playRunCard(card, at);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('run-handoff')), findsNothing);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('six chairs deal three pairs opposite', (tester) async {
    phoneView(tester);
    final session = await fresh();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('room-run')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-count-6')));
    await tester.pump();
    expect(find.byKey(const Key('setup-run-shape-pairs')), findsOneWidget);
    expect(find.byKey(const Key('setup-run-shape-fours')), findsOneWidget);
    expect(find.textContaining('3×2'), findsWidgets);
    expect(find.textContaining('3v3'), findsWidgets);
    expect(find.byKey(const Key('setup-run-line')), findsOneWidget);
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pumpAndSettle();
    expect(session.run!.players.length, 6);
    expect(session.run!.players.map((p) => p.teamId), [0, 1, 2, 0, 1, 2]);
    expect(session.run!.rules.handSize, 5);
    expect(find.byKey(const Key('run-stands')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('six chairs can sit 3v3 instead of three pairs', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.openRunSetup();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-count-6')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-run-shape-fours')));
    await tester.pump();
    expect(find.textContaining('3v3'), findsWidgets);
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pumpAndSettle();
    expect(session.run!.players.length, 6);
    expect(session.run!.rules.shape.name, 'fours');
    expect(session.run!.rules.teamCount, 2);
    expect(session.run!.rules.handSize, 5);
    expect(session.run!.rules.runsToWin, 2);
    expect(session.run!.players.map((p) => p.teamId), [0, 1, 0, 1, 0, 1]);
    expect(find.byKey(const Key('run-stands')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('eight chairs can sit 4v4 instead of four pairs', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.openRunSetup();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-count-8')));
    await tester.pump();
    expect(find.byKey(const Key('setup-run-shape-pairs')), findsOneWidget);
    expect(find.byKey(const Key('setup-run-shape-fours')), findsOneWidget);
    expect(find.textContaining('4×2'), findsWidgets);
    expect(find.textContaining('4v4'), findsWidgets);
    await tester.tap(find.byKey(const Key('setup-run-shape-fours')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pumpAndSettle();
    expect(session.run!.players.length, 8);
    expect(session.run!.rules.shape.name, 'fours');
    expect(session.run!.rules.teamCount, 2);
    expect(session.run!.rules.handSize, 4);
    expect(session.run!.rules.runsToWin, 2);
    expect(session.run!.players.map((p) => p.teamId), [0, 1, 0, 1, 0, 1, 0, 1]);
    expect(find.byKey(const Key('run-stands')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('setup picture pills deal shuffle and presets', (tester) async {
    phoneView(tester);
    final session = await fresh();
    session.openRunSetup();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-count-2')));
    await tester.pump();
    expect(find.byKey(const Key('setup-run-layout-official')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('setup-run-layout-mirror')));
    await tester.tap(find.byKey(const Key('setup-run-layout-mirror')));
    await tester.pump();
    expect(session.draftRunLayout, RunLayout.mirror);
    await tester.tap(find.byKey(const Key('setup-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('setup-deal')));
    await tester.pumpAndSettle();
    expect(session.run!.board.layout, RunLayout.mirror);
    expect(session.run!.board.codes, RunBoard.mirror.codes);
    expect(session.run!.board.isLegal, isTrue);
    expect(find.textContaining('Sequence'), findsNothing);
  });

  testWidgets('landscape Run can pinch the board', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    await tester.pumpWidget(
      MaterialApp(home: PlaySurface(session: session)),
    );
    await tester.pump();
    expect(find.byKey(const Key('run-board-zoom')), findsOneWidget);
    expect(find.byKey(const Key('run-pinch-hint')), findsOneWidget);
    expect(find.textContaining('Pinch the board'), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
  });
}
