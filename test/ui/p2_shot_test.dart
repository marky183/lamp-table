import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/theme/looks.dart';
import 'package:lamp_table/ui/fish/animal_card.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:lamp_table/ui/run/run_page.dart';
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

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump(const Duration(milliseconds: 500));
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
    final bytes = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    final file = File('/opt/cursor/artifacts/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(Uint8List.view(bytes!.buffer));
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

  void size(WidgetTester tester, Size logical) {
    tester.view.physicalSize = logical;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('phase 2 art stills', (tester) async {
    await tester.runAsync(loadAppFonts);

    size(tester, const Size(412, 915));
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
        'bear',
        'frog',
        'cat',
        'dog',
        'bunny',
        'duck',
        'turtle',
        'lion',
        'elephant',
        'pig',
      ]) {
        await precacheImage(
          AssetImage('assets/props/animal_$name.webp'),
          context,
        );
      }
    });
    await tester.pump();
    await shot(tester, 'p2-gofish-phone.png');

    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: const Key('shot'),
          child: ColoredBox(
            color: NightPalette.walnut,
            child: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimalCard(rank: 2, width: 120, height: 168),
                  SizedBox(width: 16),
                  AnimalCard(rank: 12, width: 120, height: 168),
                  SizedBox(width: 16),
                  AnimalCard(rank: 1, width: 90, height: 126, faceDown: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await shot(tester, 'p2-card-closeup.png');

    final run = await fresh();
    await run.startShelfTable(
      gameId: 'run',
      seats: 8,
      mood: run.draft.aiTemper,
      lampSeats: const {},
      seatNames: const ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'],
    );
    run.skipCoach();
    size(tester, const Size(412, 915));
    await tester.pumpWidget(frame(run, () => RunPage(session: run)));
    await tester.pump();
    final stands = tester.getRect(find.byKey(const Key('run-stands')));
    expect(stands.height, lessThan(28));
    await shot(tester, 'p2-run-8seat.png');

    size(tester, const Size(1280, 800));
    await tester.pumpWidget(frame(run, () => RunPage(session: run)));
    await shot(tester, 'p2-run-tablet.png');
  });
}
