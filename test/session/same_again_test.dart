import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/audio/table_audio.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/shelf/scaled_shelf_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> seated() async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore())
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 0),
    );
    session.putTheTrayDown();
    return session;
  }

  testWidgets('same players again starts the previous Farkle table', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = await seated();
    await session.startShelfTable(
      gameId: 'farkle',
      seats: 3,
      mood: AiTemper.cozy,
      lampSeats: {2},
      seatNames: const ['Ada', 'Bea', 'Lamp'],
    );
    session.putTheTrayDown();

    await tester.pumpWidget(
      MaterialApp(home: ScaledShelfPage(session: session)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('shelf-play-farkle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shelf-same-again')), findsOneWidget);
    await tester.tap(find.byKey(const Key('shelf-same-again')));
    await tester.pumpAndSettle();

    expect(session.surface, AppSurface.play);
    expect(session.match, isNotNull);
    expect(session.match!.players.map((p) => p.name), ['Ada', 'Bea', 'Lamp']);
    expect(session.match!.players[1].isAi, isFalse);
    expect(session.match!.players[2].isAi, isTrue);
    expect(session.match!.rules.aiTemper, AiTemper.cozy);
    expect(session.match!.players, hasLength(3));
  });

  testWidgets('same players again starts the previous Go Fish table', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = await seated();
    await session.startShelfTable(
      gameId: 'go-fish',
      seats: 3,
      mood: AiTemper.sharp,
      lampSeats: {2},
      seatNames: const ['Ada', 'Bea', 'Lamp'],
    );
    session.putTheTrayDown();

    await tester.pumpWidget(
      MaterialApp(home: ScaledShelfPage(session: session)),
    );
    await tester.pump();
    final tile = find.byKey(const Key('shelf-tile-go-fish'));
    await tester.scrollUntilVisible(
      tile,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shelf-same-again')));
    await tester.pumpAndSettle();

    expect(session.fish, isNotNull);
    expect(session.fish!.seats.map((s) => s.name), ['Ada', 'Bea', 'Lamp']);
    expect(session.fish!.seats[2].isHuman, isFalse);
    expect(session.gameRules['go-fish']!.aiTemper, AiTemper.sharp);
  });

  testWidgets('pinned Play and Scorecard Open play the shelf tap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = await seated();
    await tester.pumpWidget(
      MaterialApp(home: ScaledShelfPage(session: session)),
    );
    await tester.pump();
    TableAudio.instance.debugCues.clear();
    await tester.tap(find.byKey(const Key('shelf-play-farkle')));
    await tester.pump();
    expect(TableAudio.instance.debugCues, contains(TableSfx.shelfTap));
  });

  testWidgets('Scorecard Open plays the shelf tap', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = await seated();
    await tester.pumpWidget(
      MaterialApp(home: ScaledShelfPage(session: session)),
    );
    await tester.pump();
    TableAudio.instance.debugCues.clear();
    final open = find.byKey(const Key('shelf-open-scorecard'));
    await tester.scrollUntilVisible(
      open,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(open);
    await tester.pump();
    expect(TableAudio.instance.debugCues, contains(TableSfx.shelfTap));
  });
}
