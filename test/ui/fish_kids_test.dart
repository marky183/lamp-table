import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FishVoice.enabled = false);

  Future<TableSession> session() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = const Duration(seconds: 3)
      ..tossPause = Duration.zero
      ..fishCoachSeen = true;
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  FishMatch pond() {
    return FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(2, 0), const FishCard(2, 1), const FishCard(5, 0)],
        [const FishCard(3, 0), const FishCard(8, 0)],
      ],
      stock: const [FishCard(4, 0), FishCard(9, 1)],
    );
  }

  testWidgets('hand shows animal names, not ten or face letters', (
    tester,
  ) async {
    phone(tester);
    final live = await session();
    live.fish = pond();
    await tester.pumpWidget(MaterialApp(home: FishPage(session: live)));
    await tester.pump();
    expect(find.text('Fox'), findsWidgets);
    expect(find.text('Frog'), findsWidgets);
    expect(find.text('T'), findsNothing);
    expect(find.text('J'), findsNothing);
    expect(find.text('Q'), findsNothing);
    expect(find.text('K'), findsNothing);
    expect(find.byKey(const Key('fish-chair-1')), findsOneWidget);
    expect(find.textContaining('cards'), findsWidgets);
  });

  testWidgets('two players get a big Ask after a tap', (tester) async {
    phone(tester);
    final live = await session();
    live.thinkPause = Duration.zero;
    final both = FishMatch.testDeal(
      names: const ['Ada', 'Alex'],
      humans: const [true, true],
      hands: [
        [const FishCard(2, 0), const FishCard(5, 0)],
        [const FishCard(3, 0)],
      ],
      stock: const [FishCard(4, 0)],
    );
    live.fish = both;
    await tester.pumpWidget(MaterialApp(home: FishPage(session: live)));
    await tester.pump();
    await tester.tap(find.byKey(const Key('fish-card-2C')));
    await tester.pump();
    expect(find.byKey(const Key('fish-ask-go')), findsOneWidget);
    expect(find.textContaining('Foxes'), findsWidgets);
    await tester.tap(find.byKey(const Key('fish-ask-go')));
    await tester.pump();
    expect(live.fish!.asks, 1);
  });

  testWidgets('an AI ask shows the animal bubble', (tester) async {
    phone(tester);
    final live = await session();
    final match = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(2, 0)],
        [const FishCard(3, 0), const FishCard(3, 1)],
      ],
      stock: const [FishCard(6, 0)],
    );
    match.actor = 1;
    match.ask(0, 3);
    live.fish = match;
    await tester.pumpWidget(MaterialApp(home: FishPage(session: live)));
    await tester.pump();
    expect(find.byKey(const Key('fish-beat')), findsOneWidget);
    expect(find.textContaining('Owls'), findsWidgets);
    expect(find.textContaining('Lamp 1 asks Ada'), findsOneWidget);
  });

  testWidgets('kids go fish frames', (tester) async {
    debugDisableShadows = true;
    await tester.runAsync(loadAppFonts);
    phone(tester);
    final live = await session();
    final match = pond();
    match.seats[0].books.add(4);
    live.fish = match;
    Future<void> frame() async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('fish-shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FishPage(session: live),
          ),
        ),
      );
      await tester.pump();
    }

    await frame();
    await _shoot(tester, 'fish-hand');

    final asking = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(2, 0)],
        [const FishCard(3, 0)],
      ],
      stock: const [FishCard(9, 0), FishCard(1, 0)],
    );
    asking.actor = 1;
    asking.ask(0, 3);
    live.fish = asking;
    await frame();
    expect(find.textContaining('Owls'), findsWidgets);
    await _shoot(tester, 'fish-ask');

    await tester.pump(const Duration(milliseconds: 1400));
    await _shoot(tester, 'fish-gofish');

    live.fish = pond()..seats[0].books.add(4);
    await frame();
    expect(find.byKey(const Key('fish-books')), findsOneWidget);
    expect(find.text('Bear'), findsWidgets);
    await _shoot(tester, 'fish-books');
  });
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('fish-shot')),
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
