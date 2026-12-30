import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/theme/looks.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/widgets/dice_sprites.dart';
import 'package:lamp_table/ui/shelf/scaled_shelf_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('phase 3 shelf and plaque stills', (tester) async {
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
    await tester.runAsync(loadAppFonts);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero
      ..satDown = true
      ..profile = const SeatProfile(displayName: 'Mark', chipIndex: 0);

    Future<void> shot(String name) async {
      await tester.pump(const Duration(milliseconds: 500));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot')),
      );
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1),
      );
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File('/opt/cursor/artifacts/$name')
          .writeAsBytesSync(Uint8List.view(bytes!.buffer));
    }

    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: const Key('shot'),
          child: ScaledShelfPage(
            session: session,
            clock: () => DateTime(2026, 12, 29, 20),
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
    await tester.pump(const Duration(milliseconds: 500));
    await shot('p3-shelf-phone.png');

    session.setSetupCount(2);
    await session.dealMeIn();
    session.skipCoach();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Outfit'),
        home: RepaintBoundary(
          key: const Key('shot'),
          child: ColoredBox(
            color: NightPalette.walnut,
            child: ListenableBuilder(
              listenable: session,
              builder: (context, _) => FarklePage(session: session),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await DiceSprites.precache(context);
    });
    await tester.pump(const Duration(milliseconds: 500));
    await shot('p3-plaques-phone.png');
  });
}
