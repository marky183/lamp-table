import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/settings/table_settings.dart';
import 'package:lamp_table/ui/widgets/physics_dice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('settings sheet opens over a live Farkle', (tester) async {
    debugDisableShadows = true;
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
      ..tossPause = Duration.zero;
    session.match = FarkleMatch.newGame(HouseRules.official);
    session.foreground = 'farkle';
    session.surface = AppSurface.play;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('settings-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: const Color(0xFF1C3628),
            body: Stack(
              children: [
                const Center(
                  child: Text(
                    'Farkle',
                    style: TextStyle(
                      fontFamily: 'Playfair',
                      color: Color(0xFFF6EAD0),
                      fontSize: 28,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 12,
                  child: TableChrome(session: session),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('sound-toggle')), findsOneWidget);
    expect(find.byKey(const Key('table-settings')), findsOneWidget);
    await tester.tap(find.byKey(const Key('table-settings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('table-settings-sheet')), findsOneWidget);
    expect(find.byKey(const Key('settings-sfx')), findsOneWidget);
    await _shoot(tester, 'settings-ingame', shot: 'settings-shot');
    await tester.tap(find.byKey(const Key('settings-sfx')));
    await tester.pump();
    expect(session.sfxOn, isFalse);
    expect(session.musicOn, isTrue);
    Navigator.of(tester.element(find.byKey(const Key('table-settings-sheet'))))
        .pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('sound-toggle')));
    await tester.pump();
    expect(session.soundOn, isFalse);
    await tester.tap(find.byKey(const Key('sound-toggle')));
    await tester.pump();
    expect(session.sfxOn, isTrue);
    expect(session.musicOn, isTrue);
    expect(session.voiceOn, isTrue);
  });

  testWidgets('dice tumble and rest frames', (tester) async {
    debugDisableShadows = true;
    await tester.runAsync(loadAppFonts);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('dice-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ColoredBox(
            color: const Color(0xFF1C3628),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  TumblingDie(
                    rx: 0.7,
                    ry: 0.45,
                    rz: 0.3,
                    size: 92,
                    blur: 0,
                    heading: 0.2,
                    lift: 28,
                  ),
                  SizedBox(width: 18),
                  IvoryDie(
                    face: 5,
                    held: false,
                    angle: 0.18,
                    blur: 0,
                    size: 92,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await _shoot(tester, 'dice-roll');
  });
}

Future<void> _shoot(
  WidgetTester tester,
  String name, {
  String shot = 'dice-shot',
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(Key(shot)),
  );
  final width = boundary.size.width.round();
  final height = boundary.size.height.round();
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
  await tester.runAsync(() async {
    final data = await image!.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final copy = Uint8List.fromList(data!.buffer.asUint8List());
    final png = _png(width, height, copy);
    final file = File('/opt/cursor/artifacts/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png, flush: true);
  });
}

Uint8List _png(int width, int height, Uint8List rgba) {
  final rows = BytesBuilder(copy: false);
  final stride = width * 4;
  for (var y = 0; y < height; y++) {
    rows.addByte(0);
    rows.add(rgba.sublist(y * stride, y * stride + stride));
  }
  final idat = ZLibEncoder().convert(rows.takeBytes());
  final out = BytesBuilder(copy: false)
    ..add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final payload = [...type.codeUnits, ...data];
    final len = ByteData(4)..setUint32(0, data.length);
    out.add(len.buffer.asUint8List());
    out.add(payload);
    final crc = ByteData(4)..setUint32(0, _crc(payload));
    out.add(crc.buffer.asUint8List());
  }

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6);
  chunk('IHDR', ihdr.buffer.asUint8List());
  chunk('IDAT', idat);
  chunk('IEND', const []);
  return out.toBytes();
}

int _crc(List<int> data) {
  var c = 0xffffffff;
  for (final b in data) {
    c ^= b;
    for (var i = 0; i < 8; i++) {
      c = (c & 1) != 0 ? (0xedb88320 ^ (c >> 1)) : (c >> 1);
    }
  }
  return c ^ 0xffffffff;
}
