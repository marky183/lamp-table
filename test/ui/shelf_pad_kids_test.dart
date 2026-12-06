import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/scorecard.dart';
import 'package:lamp_table/games/catalog.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
import 'package:lamp_table/ui/title/title_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<TableSession> seated() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store);
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    return session;
  }

  test('kids shelf names the five coming boxes and never poker', () {
    expect(GameCatalog.kidsShelf.map((g) => g.displayName), [
      'Go Fish',
      'Old Maid',
      'Memory',
      'Crazy Eights',
      'War',
    ]);
    expect(GameCatalog.kidsShelf.any((g) => g.id.contains('poker')), isFalse);
    expect(GameCatalog.kidsComingTitle, 'Coming to this shelf');
    expect(const GameCatalog().byId('go-fish').unlocked, isTrue);
    expect(const GameCatalog().byId('old-maid').unlocked, isFalse);
  });

  testWidgets('title pad sits you down; Old Maid teases Coming to this shelf', (
    tester,
  ) async {
    phoneView(tester);
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => TitlePage(session: session),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.byKey(const Key('title-scorecard-pad')), findsOneWidget);
    expect(find.byKey(const Key('title-kids-drawer')), findsOneWidget);
    expect(find.byKey(const Key('sit-down')), findsOneWidget);
    expect(find.text('Go Fish'), findsOneWidget);
    expect(find.text('Old Maid'), findsOneWidget);
    expect(find.text('Memory'), findsOneWidget);
    expect(find.text('Crazy Eights'), findsOneWidget);
    expect(find.text('War'), findsOneWidget);
    expect(find.textContaining('Poker'), findsNothing);
    expect(find.textContaining('Sequence'), findsNothing);

    await tester.ensureVisible(find.text('Old Maid'));
    await tester.tap(find.text('Old Maid'));
    await tester.pump();
    expect(find.byKey(const Key('kids-coming-slip')), findsOneWidget);
    expect(find.text('Coming to this shelf'), findsOneWidget);
    expect(find.textContaining('Old Maid'), findsWidgets);
    await tester.tap(find.text('Back to the table'));
    await tester.pump();
    expect(find.byKey(const Key('kids-coming-slip')), findsNothing);

    await tester.tap(find.byKey(const Key('title-scorecard-pad')));
    await tester.pump();
    expect(session.satDown, isTrue);
    expect(session.surface, AppSurface.profile);
  });

  testWidgets('room pad opens scorecard setup; parked pad says lift to sit back',
      (
    tester,
  ) async {
    phoneView(tester);
    final session = await seated();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.setup => SetupTablePage(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('room-scorecard-pad')), findsOneWidget);
    expect(find.textContaining('A pencil on the pad'), findsOneWidget);
    expect(find.byKey(const Key('room-kids-drawer')), findsOneWidget);
    expect(find.textContaining('Poker'), findsNothing);

    await tester.tap(find.byKey(const Key('room-scorecard-pad')));
    await tester.pump();
    expect(session.surface, AppSurface.setup);
    expect(session.draft.scorecardOnly, isTrue);
    expect(find.byKey(const Key('setup-kind-scorecard')), findsOneWidget);

    session.scorecard = ScorecardMatch.newGame(HouseRules.official);
    session.putTheTrayDown();
    await tester.pump();
    expect(find.textContaining('Lift the pad to sit back'), findsOneWidget);
    await tester.tap(find.byKey(const Key('room-scorecard-pad')));
    await tester.pump();
    expect(session.surface, AppSurface.play);
  });
}
