import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/theme/looks.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:lamp_table/ui/run/run_page.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/shelf/scaled_shelf_page.dart';
import 'package:lamp_table/ui/widgets/dice_sprites.dart';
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
      ..tossPause = Duration.zero
      ..satDown = true
      ..profile = const SeatProfile(displayName: 'Ada', chipIndex: 0);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump(const Duration(milliseconds: 500));
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    final image = await tester.runAsync(
      () => boundary.toImage(pixelRatio: tester.view.devicePixelRatio),
    );
    final bytes = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    final data = Uint8List.view(bytes!.buffer);
    for (final dir in const [
      '/opt/cursor/artifacts',
      '/workspace/docs/store/screenshots',
    ]) {
      final file = File('$dir/$name');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(data);
    }
  }

  Widget frame(TableSession session, Widget Function() page) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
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

  testWidgets('Play phone screenshots', (tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1080 / 412;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final shelf = await fresh();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: const Key('shot'),
          child: ScaledShelfPage(
            session: shelf,
            clock: () => DateTime(2026, 12, 31, 20),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      for (final name in const ['farkle', 'fish', 'run', 'score']) {
        await precacheImage(AssetImage('assets/props/box_$name.webp'), context);
      }
    });
    await shot(tester, 'store-shelf.png');

    final farkle = await fresh();
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng(const [1, 1, 5, 2, 3, 4, 6, 2, 3, 5]),
    );
    match.roll();
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    farkle.match = match;
    farkle.skipCoach();
    await tester.pumpWidget(frame(farkle, () => FarklePage(session: farkle)));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await DiceSprites.precache(context);
      await precacheImage(
        const AssetImage('assets/scenes/table_portrait.webp'),
        context,
      );
    });
    await shot(tester, 'store-farkle.png');

    final run = await fresh();
    await run.startShelfTable(
      gameId: 'run',
      seats: 2,
      mood: run.draft.aiTemper,
      lampSeats: const {1},
      seatNames: const ['Ada', 'Lamp'],
    );
    run.skipCoach();
    final board = run.run!;
    final card = board.actor.hand.firstWhere(
      (c) => board.legalPlaces(c).isNotEmpty,
    );
    await run.playRunCard(card, board.legalPlaces(card).first);
    await tester.pumpWidget(frame(run, () => RunPage(session: run)));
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
    await shot(tester, 'store-run.png');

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
    await shot(tester, 'store-gofish.png');

    final pad = await fresh();
    pad.setScorecardOnly(true);
    pad.setSetupCount(2);
    await pad.dealMeIn();
    await tester.pumpWidget(frame(pad, () => ScorecardPage(session: pad)));
    await shot(tester, 'store-scorecard.png');
  });
}
