import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FishVoice.enabled = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
      (call) async => null,
    );
    messenger.setMockStreamHandler(
      const EventChannel('dev.fluttercommunity.plus/sensors/accelerometer'),
      MockStreamHandler.inline(onListen: (arguments, events) {}),
    );
  });

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero
      ..fishCoachSeen = true;
  }

  void view(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('tablet landscape Farkle fills the frame and seats a top rail', (
    tester,
  ) async {
    view(tester, const Size(1024, 768));
    final session = await fresh();
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng(const [2, 3, 4, 6, 2, 3]),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FarklePage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final leave = tester.getRect(find.byKey(const Key('leave-table')));
    final help = tester.getRect(find.byKey(const Key('help-plaque')));
    final score = tester.getRect(find.byKey(const Key('score-plaque')));
    expect(leave.top, lessThan(80));
    expect(help.height, greaterThanOrEqualTo(48));
    expect(score.height, greaterThanOrEqualTo(48));

    final tray = tester.getRect(find.byKey(const Key('walnut-tray')));
    expect(tray.width, greaterThan(220));
    expect(tray.height, greaterThan(220));
    expect(tray.top, greaterThan(leave.bottom));

    final feltTop = tray.top;
    expect(feltTop, lessThan(768 * 0.55));
  });

  testWidgets('six settled dice stay inside the tablet tray', (tester) async {
    view(tester, const Size(1024, 768));
    final session = await fresh();
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng(const [1, 2, 3, 4, 6, 2]),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FarklePage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final tray = tester.getRect(find.byKey(const Key('walnut-tray')));
    final inner = tray.deflate(16);
    for (final die in match.dice) {
      final rect = tester.getRect(find.byKey(Key('pit-die-${die.id}')));
      expect(inner.contains(rect.center), isTrue, reason: 'die ${die.id}');
      expect(rect.left, greaterThanOrEqualTo(tray.left - 1));
      expect(rect.right, lessThanOrEqualTo(tray.right + 1));
      expect(rect.top, greaterThanOrEqualTo(tray.top - 1));
      expect(rect.bottom, lessThanOrEqualTo(tray.bottom + 1));
    }
  });

  Future<void> pumpFishHand(
    WidgetTester tester,
    Size size,
    List<FishCard> hand,
  ) async {
    view(tester, size);
    final session = await fresh();
    session.fish = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        hand,
        [const FishCard(1, 0), const FishCard(2, 0)],
      ],
      stock: const [FishCard(4, 0)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FishPage(session: session),
        ),
      ),
    );
    await tester.pump();
  }

  void expectHandFits(WidgetTester tester, Size size, int count) {
    final hand = tester.getRect(find.byKey(const Key('fish-hand')));
    expect(hand.left, greaterThanOrEqualTo(8));
    expect(hand.right, lessThanOrEqualTo(size.width - 8));
    expect(hand.bottom, lessThanOrEqualTo(size.height - 36));
    for (var rank = 1; rank <= 13; rank++) {
      for (final suit in const ['C', 'D', 'H', 'S']) {
        final code =
            '${rank == 1
                ? 'A'
                : rank == 10
                ? 'T'
                : rank == 11
                ? 'J'
                : rank == 12
                ? 'Q'
                : rank == 13
                ? 'K'
                : '$rank'}$suit';
        final finder = find.byKey(Key('fish-card-$code'));
        if (finder.evaluate().isEmpty) continue;
        final card = tester.getRect(finder);
        expect(card.left, greaterThanOrEqualTo(4), reason: code);
        expect(card.right, lessThanOrEqualTo(size.width - 4), reason: code);
        expect(card.bottom, lessThanOrEqualTo(size.height - 28), reason: code);
        expect(card.top, greaterThan(hand.top - 12), reason: code);
      }
    }
    expect(find.byKey(const Key('fish-hand')), findsOneWidget);
    expect(count, greaterThan(0));
  }

  const five = [
    FishCard(1, 0),
    FishCard(3, 0),
    FishCard(5, 0),
    FishCard(8, 0),
    FishCard(13, 0),
  ];
  const seven = [
    FishCard(1, 0),
    FishCard(2, 0),
    FishCard(3, 0),
    FishCard(5, 0),
    FishCard(8, 0),
    FishCard(11, 0),
    FishCard(13, 0),
  ];

  testWidgets('Go Fish five-card hand fits 412 dp portrait', (tester) async {
    const size = Size(412, 915);
    await pumpFishHand(tester, size, five);
    expect(find.byKey(const Key('fish-card-KC')), findsOneWidget);
    expectHandFits(tester, size, 5);
    final help = tester.getRect(find.byKey(const Key('help-plaque')));
    expect(help.height, greaterThanOrEqualTo(48));
    expect(help.width, greaterThanOrEqualTo(48));
  });

  testWidgets('Go Fish seven-card hand fits 412 dp and tablet', (tester) async {
    const phone = Size(412, 915);
    await pumpFishHand(tester, phone, seven);
    expectHandFits(tester, phone, 7);

    const tablet = Size(800, 1280);
    await pumpFishHand(tester, tablet, seven);
    expectHandFits(tester, tablet, 7);
  });

  testWidgets('book beat holds before Lamp asks again', (tester) async {
    view(tester, const Size(412, 915));
    final live = await fresh();
    live.thinkPause = const Duration(milliseconds: 200);
    final match = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [
          const FishCard(3, 0),
          const FishCard(5, 0),
          const FishCard(8, 0),
          const FishCard(9, 0),
        ],
        [
          const FishCard(3, 1),
          const FishCard(3, 2),
          const FishCard(3, 3),
          const FishCard(6, 0),
        ],
      ],
      stock: const [
        FishCard(1, 0),
        FishCard(2, 0),
        FishCard(4, 0),
        FishCard(7, 0),
      ],
    );
    match.actor = 1;
    live.fish = match;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: live,
          builder: (context, _) => FishPage(session: live),
        ),
      ),
    );
    await tester.pump();

    final turn = live.driveFishAi();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(live.fish!.asks, 1);
    expect(find.byKey(const Key('fish-beat')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    expect(find.text('A book of Owls!'), findsOneWidget);
    final asksAtBook = live.fish!.asks;

    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    expect(find.text('A book of Owls!'), findsOneWidget);
    expect(live.fish!.asks, asksAtBook);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(live.fish!.asks, greaterThan(asksAtBook));
    await turn;
  });

  testWidgets('scorecard rail keeps HELP HALL NEEDLE at touch size', (
    tester,
  ) async {
    view(tester, const Size(412, 915));
    final session = await fresh();
    await session.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 2),
    );
    session.setScorecardOnly(true);
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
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

    for (final key in ['help-plaque', 'hall-play', 'needle-plaque']) {
      final rect = tester.getRect(find.byKey(Key(key)));
      expect(rect.height, greaterThanOrEqualTo(48), reason: key);
      expect(rect.width, greaterThanOrEqualTo(48), reason: key);
      expect(rect.right, lessThanOrEqualTo(412), reason: key);
    }
    final hint = tester.widget<TextField>(
      find.byKey(const Key('scorecard-amount')),
    );
    expect(hint.decoration?.hintStyle?.color, const Color(0xFF4A3A28));
  });
}
