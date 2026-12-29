import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/games/catalog.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/shelf/scaled_shelf_page.dart';
import 'package:lamp_table/ui/shelf/shelf_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<TableSession> seated({String name = 'Ada'}) async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(SeatProfile(displayName: name, chipIndex: 2));
    session.putTheTrayDown();
    return session;
  }

  Future<void> tapChip(WidgetTester tester, String name) async {
    final chip = find.byKey(Key('shelf-chip-$name'));
    final row = find.byKey(const Key('shelf-chips'));
    Future<void> nudge(double dx) async {
      await tester.drag(row, Offset(dx, 0));
      await tester.pump();
    }

    for (var i = 0; i < 8 && chip.evaluate().isEmpty; i++) {
      await nudge(-80);
    }
    for (var i = 0; i < 12 && chip.evaluate().isEmpty; i++) {
      await nudge(80);
    }
    final view = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final right = view - 48;
    for (var i = 0; i < 8; i++) {
      final dx = tester.getCenter(chip).dx;
      if (dx > 48 && dx < right) break;
      await nudge(dx >= right ? -70 : 70);
    }
    await tester.tap(chip);
    await tester.pump();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(finder, 240, scrollable: scrollable);
    await tester.pump();
    final bottom = tester.getRect(scrollable).bottom;
    if (tester.getCenter(finder).dy > bottom - 8) {
      await tester.drag(scrollable, const Offset(0, -140));
      await tester.pump();
    }
  }

  Future<void> pumpShelf(
    WidgetTester tester,
    TableSession session, {
    DateTime Function()? clock,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScaledShelfPage(
          session: session,
          clock: clock ?? () => DateTime(2026, 10, 17, 21),
        ),
      ),
    );
    await tester.pump();
  }

  test('coming soon follows the locked registry', () {
    expect(GameCatalog.comingSoon.map((g) => g.displayName), [
      'Old Maid',
      'Memory',
      'Crazy Eights',
      'War',
      '31',
      'Gin rummy',
      'Cribbage',
      'Solitaire',
    ]);
    expect(GameCatalog.comingSoon.every((g) => !g.unlocked), isTrue);
    expect(GameCatalog.kidsShelf.map((g) => g.displayName), [
      'Go Fish',
      'Old Maid',
      'Memory',
      'Crazy Eights',
      'War',
    ]);
  });

  test('sample flag defaults off and release would keep it off', () {
    expect(ShelfFlags.samplesRequested, isFalse);
    expect(ShelfFlags.showSamples, isFalse);
    expect(shelfRoster().map((e) => e.name), isNot(contains('Five Dice')));
    expect(shelfRoster().map((e) => e.name), isNot(contains('Tricks')));
    expect(shelfRoster().map((e) => e.name), isNot(contains('Crossroads')));
  });

  test('greeting follows the time of day', () {
    expect(shelfDaypart(DateTime(2026, 1, 1, 9)), 'morning');
    expect(shelfDaypart(DateTime(2026, 1, 1, 14)), 'afternoon');
    expect(shelfDaypart(DateTime(2026, 1, 1, 21)), 'evening');
    expect(shelfDaypart(DateTime(2026, 1, 1, 2)), 'evening');
    expect(shelfGreeting(DateTime(2026, 1, 1, 9), 'Ada'), 'Good morning, Ada.');
    expect(
      shelfGreeting(DateTime(2026, 1, 1, 14), 'Ada'),
      'Good afternoon, Ada.',
    );
    expect(
      shelfGreeting(DateTime(2026, 1, 1, 21), 'Ada'),
      'Good evening, Ada.',
    );
  });

  test('pins persist locally', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    final session = TableSession(store);
    await session.hydrate();
    expect(session.shelfPins, ['farkle', 'run', 'scorecard']);
    await session.setShelfPins(['go-fish', 'farkle']);
    final next = TableSession(store);
    await next.hydrate();
    expect(next.shelfPins, ['go-fish', 'farkle']);
  });

  test('all-filter grid drops pinned games', () {
    const pins = ['farkle', 'run', 'scorecard'];
    final grid = shelfGrid(ShelfFilter.all, pins, samples: false);
    expect(grid.map((e) => e.id), ['go-fish']);
    final cards = shelfGrid(ShelfFilter.cards, pins, samples: false);
    expect(cards.first.id, 'run');
    expect(cards.any((e) => e.id == 'go-fish'), isTrue);
    expect(cards.any((e) => e.id == 'farkle'), isFalse);
    expect(cards.any((e) => e.id == 'thirty-one'), isFalse);
    expect(shelfComingFor(ShelfFilter.cards), hasLength(8));
    expect(shelfComingFor(ShelfFilter.kids).map((e) => e.id), [
      'old-maid',
      'memory',
      'crazy-eights',
      'war',
    ]);
    expect(shelfFilterVisible(ShelfFilter.board), isFalse);
    expect(shelfFilterVisible(ShelfFilter.cards), isTrue);
    expect(shelfMoreNote(1), '1 game');
  });

  testWidgets('chips filter the grid and keep one badge', (tester) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    expect(find.textContaining('Good evening, Ada.'), findsOneWidget);
    expect(find.textContaining('Pull up a chair.'), findsOneWidget);
    expect(find.byKey(const Key('shelf-your-farkle')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-farkle')), findsNothing);
    expect(find.byKey(const Key('shelf-tile-go-fish')), findsOneWidget);
    expect(find.byKey(const Key('shelf-kids-badge')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
    expect(find.text('Five Dice'), findsNothing);
    expect(find.text('Tricks'), findsNothing);
    expect(find.text('Crossroads'), findsNothing);
    expect(find.text('SAMPLE'), findsNothing);
    expect(find.byKey(const Key('shelf-chip-board')), findsNothing);
    expect(find.text('1 game'), findsOneWidget);
    expect(find.text('Go Fish'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('shelf-tile-go-fish'))).width,
      greaterThan(300),
    );

    await tester.tap(find.byKey(const Key('shelf-chip-cards')));
    await tester.pump();
    expect(find.text('CARD GAMES'), findsOneWidget);
    expect(find.byKey(const Key('shelf-your-farkle')), findsNothing);
    expect(find.byKey(const Key('shelf-tile-run')), findsOneWidget);
    expect(find.byKey(const Key('shelf-pin-badge-run')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-go-fish')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-farkle')), findsNothing);
    expect(find.byKey(const Key('shelf-tile-thirty-one')), findsNothing);
    expect(find.text('Coming soon (8)'), findsOneWidget);
    expect(find.byKey(const Key('shelf-soon-old-maid')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('shelf-tile-go-fish')),
        matching: find.byKey(const Key('shelf-kids-badge')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('shelf-tile-go-fish')),
        matching: find.byKey(const Key('shelf-pin-badge-go-fish')),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('shelf-tile-run')),
        matching: find.byKey(const Key('shelf-kids-badge')),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('shelf-chip-dice')));
    await tester.pump();
    expect(find.text('DICE GAMES'), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-farkle')), findsOneWidget);
    expect(find.byKey(const Key('shelf-pin-badge-farkle')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-go-fish')), findsNothing);

    await tapChip(tester, 'kids');
    expect(find.byKey(const Key('shelf-tile-go-fish')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-old-maid')), findsNothing);
    expect(find.text('Coming soon (4)'), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-farkle')), findsNothing);

    await tapChip(tester, 'all');
    expect(find.byKey(const Key('shelf-your-run')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-run')), findsNothing);
    expect(find.byKey(const Key('shelf-tile-old-maid')), findsNothing);
  });

  testWidgets('continue banner shows only when a game can resume', (
    tester,
  ) async {
    phone(tester);
    final quiet = await seated();
    await pumpShelf(tester, quiet);
    expect(find.byKey(const Key('shelf-continue')), findsNothing);
    expect(find.text('Resume'), findsNothing);

    final session = await seated();
    final match = FarkleMatch.newGame(HouseRules.official);
    match.players[0].score = 4350;
    match.players[1].score = 3900;
    session.match = match;
    session.putTheTrayDown();
    await pumpShelf(tester, session);
    expect(find.byKey(const Key('shelf-continue')), findsOneWidget);
    expect(find.text('Continue Farkle'), findsOneWidget);
    expect(find.textContaining('4,350'), findsOneWidget);
    expect(find.textContaining('3,900'), findsOneWidget);
    expect(find.textContaining('round'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shelf-resume')));
    await tester.pump();
    expect(session.surface, AppSurface.play);
  });

  testWidgets('coming soon stays collapsed until the chevron opens it', (
    tester,
  ) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    expect(find.text('Coming soon (8)'), findsOneWidget);
    expect(find.textContaining('Old Maid, Memory'), findsOneWidget);
    expect(find.byKey(const Key('shelf-soon-old-maid')), findsNothing);
    expect(find.byKey(const Key('shelf-soon-solitaire')), findsNothing);

    await reveal(tester, find.byKey(const Key('shelf-coming-soon')));
    await tester.tap(find.byKey(const Key('shelf-coming-soon')));
    await tester.pump();
    expect(find.byKey(const Key('shelf-soon-old-maid')), findsOneWidget);
    expect(find.byKey(const Key('shelf-soon-gin')), findsOneWidget);
    expect(find.byKey(const Key('shelf-soon-cribbage')), findsOneWidget);
    expect(find.byKey(const Key('shelf-soon-solitaire')), findsOneWidget);
    expect(find.text('Gin rummy'), findsWidgets);

    await reveal(tester, find.byKey(const Key('shelf-coming-soon')));
    await tester.tap(find.byKey(const Key('shelf-coming-soon')));
    await tester.pump();
    expect(find.byKey(const Key('shelf-soon-old-maid')), findsNothing);
  });

  testWidgets('setup sheet starts Farkle on the existing engine', (
    tester,
  ) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    await tester.tap(find.byKey(const Key('shelf-play-farkle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shelf-setup-sheet')), findsOneWidget);
    expect(find.text('Start Farkle'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('shelf-seat-0')),
        matching: find.text('A'),
      ),
      findsOneWidget,
    );
    expect(find.text('Cozy'), findsOneWidget);
    expect(find.text('Steady'), findsOneWidget);
    expect(find.text('Sharp'), findsOneWidget);
    expect(find.text('AI seat'), findsWidgets);
    final sheetList = find.descendant(
      of: find.byKey(const Key('shelf-setup-sheet')),
      matching: find.byType(ListView),
    );
    await tester.drag(sheetList, const Offset(0, -280));
    await tester.pumpAndSettle();
    expect(find.textContaining('10,000 to win'), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);

    await tester.tap(find.byKey(const Key('shelf-mood-sharp')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('shelf-start')));
    await tester.tap(find.byKey(const Key('shelf-start')));
    await tester.pumpAndSettle();
    expect(session.surface, AppSurface.play);
    expect(session.match, isNotNull);
    expect(session.run, isNull);
    expect(session.match!.players, hasLength(3));
    expect(session.match!.rules.aiTemper, AiTemper.sharp);
    expect(session.match!.rules.runTable, isFalse);
    expect(session.match!.players[1].isAi, isTrue);
    expect(session.match!.players[2].isAi, isTrue);
  });

  testWidgets('setup sheet starts Run on the existing engine', (tester) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    await tester.tap(find.byKey(const Key('shelf-play-run')));
    await tester.pumpAndSettle();
    expect(find.text('Start Run'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('shelf-start')));
    await tester.tap(find.byKey(const Key('shelf-start')));
    await tester.pumpAndSettle();
    expect(session.surface, AppSurface.play);
    expect(session.run, isNotNull);
    expect(session.run!.players, hasLength(3));
    expect(session.match, isNull);
  });

  testWidgets('setup sheet starts Go Fish on the existing engine', (
    tester,
  ) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    await reveal(tester, find.byKey(const Key('shelf-tile-go-fish')));
    await tester.tap(find.byKey(const Key('shelf-tile-go-fish')));
    await tester.pumpAndSettle();
    expect(find.text('Start Go Fish'), findsOneWidget);
    expect(find.byKey(const Key('shelf-count-8')), findsNothing);
    expect(find.byKey(const Key('shelf-count-6')), findsOneWidget);
    expect(find.byKey(const Key('shelf-count-3')), findsOneWidget);
    await tester.tap(find.byKey(const Key('shelf-count-6')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('shelf-start')));
    await tester.tap(find.byKey(const Key('shelf-start')));
    await tester.pumpAndSettle();
    expect(session.surface, AppSurface.play);
    expect(session.fish, isNotNull);
    expect(session.fish!.seats, hasLength(6));
    expect(session.fish!.seats.first.isHuman, isTrue);
    expect(session.fish!.seats[1].isHuman, isFalse);
  });

  testWidgets('house rules edit opens the existing pad', (tester) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    await tester.tap(find.byKey(const Key('shelf-play-farkle')));
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byKey(const Key('shelf-setup-sheet')),
      matching: find.byType(ListView),
    );
    await tester.drag(list, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('shelf-rules-edit')));
    await tester.tap(find.byKey(const Key('shelf-rules-edit')));
    await tester.pumpAndSettle();
    expect(session.surface, AppSurface.rules);
  });

  testWidgets('landscape shelf keeps the wordmark, pins, and tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await seated();
    await pumpShelf(tester, session);
    expect(find.text('Lamp Table'), findsOneWidget);
    expect(find.byKey(const Key('shelf-your-farkle')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tile-go-fish')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tab-friends')), findsOneWidget);
    expect(find.byKey(const Key('shelf-tab-hall')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chip row scrolls horizontally', (tester) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    final row = find.byKey(const Key('shelf-chips'));
    expect(tester.widget<ListView>(row).scrollDirection, Axis.horizontal);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: row, matching: find.byType(Scrollable)),
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(find.byKey(const Key('shelf-chip-fade')), findsOneWidget);
    await tester.drag(row, const Offset(-80, 0));
    await tester.pump();
    expect(position.pixels, greaterThan(0));
    expect(
      find.byKey(const Key('shelf-chip-kids')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('eight player seats wrap', (tester) async {
    phone(tester);
    final session = await seated();
    await pumpShelf(tester, session);
    await tester.tap(find.byKey(const Key('shelf-play-farkle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shelf-count-8')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('shelf-seat-7')));
    expect(find.byKey(const Key('shelf-seat-0')), findsOneWidget);
    expect(find.byKey(const Key('shelf-seat-7')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('shelf-seat-7'))).dy,
      greaterThan(tester.getTopLeft(find.byKey(const Key('shelf-seat-0'))).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
