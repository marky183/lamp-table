import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/theme/looks.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:lamp_table/ui/run/run_felt.dart';
import 'package:lamp_table/ui/run/run_page.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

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
      ..tossPause = Duration.zero;
  }

  Future<ui.Image> capture(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    return (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
  }

  Future<void> writeShot(
    WidgetTester tester,
    ui.Image image,
    String name,
  ) async {
    final bytes = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    final file = File('/opt/cursor/artifacts/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(Uint8List.view(bytes!.buffer));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await writeShot(tester, await capture(tester), name);
  }

  Future<void> shotTop(WidgetTester tester, String name, double height) async {
    final image = await capture(tester);
    final cropped = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), height),
        Rect.fromLTWH(0, 0, image.width.toDouble(), height),
        Paint(),
      );
      return recorder.endRecording().toImage(image.width, height.round());
    });
    await writeShot(tester, cropped!, name);
  }

  Widget frame(TableSession session, Widget Function() page) {
    return MaterialApp(
      theme: ThemeData(fontFamily: 'Outfit'),
      home: RepaintBoundary(
        key: const Key('shot'),
        child: ColoredBox(
          color: NightPalette.walnut,
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) => page(),
          ),
        ),
      ),
    );
  }

  testWidgets('fx2 stills', (tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fish = await fresh();
    const seven = [
      FishCard(1, 0),
      FishCard(2, 0),
      FishCard(3, 0),
      FishCard(5, 0),
      FishCard(8, 0),
      FishCard(11, 0),
      FishCard(12, 0),
    ];
    fish.fish = FishMatch.testDeal(
      names: const ['Ada', 'Bea'],
      humans: const [true, true],
      hands: [
        seven,
        [const FishCard(4, 0), const FishCard(6, 0)],
      ],
      stock: const [FishCard(7, 0)],
    );
    fish.skipCoach();
    await tester.pumpWidget(frame(fish, () => FishPage(session: fish)));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await precacheImage(
        const AssetImage('assets/props/card_face.webp'),
        context,
      );
      await precacheImage(
        const AssetImage('assets/props/card_back.webp'),
        context,
      );
      for (final name in const [
        'fish',
        'fox',
        'owl',
        'frog',
        'bunny',
        'lion',
        'elephant',
      ]) {
        await precacheImage(
          AssetImage('assets/props/animal_$name.webp'),
          context,
        );
      }
    });
    await tester.pump();
    expect(find.byKey(const Key('new-game')), findsOneWidget);
    final neu = tester.getRect(find.byKey(const Key('new-game')));
    final leave = tester.getRect(find.byKey(const Key('leave-table')));
    final speaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    expect(neu.height, greaterThanOrEqualTo(44));
    expect(neu.overlaps(leave), isFalse);
    expect(neu.overlaps(speaker), isFalse);
    await shot(tester, 'fx2-gofish-seven.png');
    await shotTop(tester, 'fx2-gofish-rail.png', 92);

    final eight = await fresh();
    await eight.startShelfTable(
      gameId: 'go-fish',
      seats: 6,
      mood: eight.draft.aiTemper,
      lampSeats: const {1, 2, 3, 4, 5},
      seatNames: const ['A', 'B', 'C', 'D', 'E', 'F'],
    );
    eight.skipCoach();
    await tester.pumpWidget(frame(eight, () => FishPage(session: eight)));
    await tester.pump();
    final eightNew = tester.getRect(find.byKey(const Key('new-game')));
    final eightSpeaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    final eightGear = tester.getRect(find.byKey(const Key('table-settings')));
    expect(eightNew.height, greaterThanOrEqualTo(44));
    expect(eightNew.overlaps(eightSpeaker), isFalse);
    expect(eightNew.overlaps(eightGear), isFalse);

    final run = await fresh();
    await run.startShelfTable(
      gameId: 'run',
      seats: 8,
      mood: run.draft.aiTemper,
      lampSeats: const {},
      seatNames: const ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'],
    );
    run.skipCoach();
    await tester.pumpWidget(frame(run, () => RunPage(session: run)));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await precacheImage(
        const AssetImage('assets/props/card_face.webp'),
        context,
      );
      await precacheImage(
        const AssetImage('assets/props/run_board.webp'),
        context,
      );
      for (var i = 0; i < 4; i++) {
        await precacheImage(
          AssetImage('assets/props/run_chip_$i.webp'),
          context,
        );
      }
    });
    await tester.pump();
    final runNew = tester.getRect(find.byKey(const Key('new-game')));
    final runLeave = tester.getRect(find.byKey(const Key('leave-table')));
    final runSpeaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    final runGear = tester.getRect(find.byKey(const Key('table-settings')));
    expect(runNew.height, greaterThanOrEqualTo(44));
    expect(runNew.overlaps(runLeave), isFalse);
    expect(runNew.overlaps(runSpeaker), isFalse);
    expect(runNew.overlaps(runGear), isFalse);
    expect(runNew.top, lessThan(runLeave.bottom + 2));
    await shot(tester, 'fx2-run-phone.png');

    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: const Key('shot'),
          child: ColoredBox(
            color: NightPalette.walnut,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final card in const [
                    RunCard(RunSuit.clubs, RunRank.ace),
                    RunCard(RunSuit.diamonds, RunRank.king),
                    RunCard(RunSuit.hearts, RunRank.queen),
                    RunCard(RunSuit.spades, RunRank.jack),
                  ])
                    RunPlayingCard(
                      card: card,
                      selected: false,
                      acting: false,
                      width: 64,
                      height: 88,
                      onHold: (_) {},
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await shot(tester, 'fx2-run-suits.png');

    final chips = await fresh();
    await chips.startShelfTable(
      gameId: 'run',
      seats: 2,
      mood: chips.draft.aiTemper,
      lampSeats: const {1},
      seatNames: const ['Ada', 'Lamp'],
    );
    chips.skipCoach();
    final board = chips.run!;
    final played = board.actor.hand.firstWhere(
      (c) => board.legalPlaces(c).isNotEmpty,
    );
    final at = board.legalPlaces(played).first;
    await chips.playRunCard(played, at);
    await tester.pumpWidget(frame(chips, () => RunPage(session: chips)));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await precacheImage(
        const AssetImage('assets/props/run_board.webp'),
        context,
      );
      for (var i = 0; i < 4; i++) {
        await precacheImage(
          AssetImage('assets/props/run_chip_$i.webp'),
          context,
        );
      }
    });
    await tester.pump();
    expect(chips.run!.chipAt(at), isNotNull);
    expect(find.byKey(const Key('run-handoff')), findsNothing);
    await shot(tester, 'fx2-run-chips.png');

    tester.view.physicalSize = const Size(390, 844);
    final card = await fresh();
    card.setScorecardOnly(true);
    card.setSetupCount(2);
    await card.dealMeIn();
    await tester.pumpWidget(frame(card, () => ScorecardPage(session: card)));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final cardNew = tester.getRect(find.byKey(const Key('new-game')));
    final cardLeave = tester.getRect(find.byKey(const Key('leave-table')));
    final cardSpeaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    expect(cardNew.height, greaterThanOrEqualTo(44));
    expect(cardNew.overlaps(cardLeave), isFalse);
    expect(cardNew.overlaps(cardSpeaker), isFalse);
    expect((cardNew.center.dy - cardLeave.center.dy).abs(), lessThan(8));
    await shotTop(tester, 'fx2-scorecard-header.png', 120);
  });
}
