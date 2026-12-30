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
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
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

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump();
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

  Widget frame(TableSession session) {
    return MaterialApp(
      theme: ThemeData(fontFamily: 'Outfit'),
      home: RepaintBoundary(
        key: const Key('shot'),
        child: ColoredBox(
          color: NightPalette.walnut,
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) => FishPage(session: session),
          ),
        ),
      ),
    );
  }

  testWidgets('go fish fix stills', (tester) async {
    await tester.runAsync(loadAppFonts);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final start = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await start.openGoFish(seats: 2);
    start.skipCoach();
    await tester.pumpWidget(frame(start));
    await shot(tester, 'gf-rail-phone.png');

    const seven = [
      FishCard(1, 0),
      FishCard(2, 0),
      FishCard(3, 0),
      FishCard(5, 0),
      FishCard(8, 0),
      FishCard(11, 0),
      FishCard(12, 0),
    ];
    start.fish = FishMatch.testDeal(
      names: const ['Ada', 'Bea'],
      humans: const [true, true],
      hands: [
        seven,
        [const FishCard(4, 0), const FishCard(6, 0)],
      ],
      stock: const [FishCard(7, 0)],
    );
    await tester.pumpWidget(frame(start));
    await shot(tester, 'gf-seven-phone.png');
  });
}
