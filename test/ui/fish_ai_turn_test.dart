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

  Future<void> pumpFish(WidgetTester tester, TableSession live) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: live,
          builder: (context, _) => FishPage(session: live),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> finishBeats(WidgetTester tester, {required bool book}) async {
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    if (book) {
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
  }

  testWidgets('AI ask with no book never shows a book beat', (tester) async {
    phone(tester);
    final live = await session();
    final match = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(2, 0), const FishCard(5, 0)],
        [const FishCard(3, 0), const FishCard(3, 1)],
      ],
      stock: const [FishCard(6, 0), FishCard(8, 0)],
    );
    match.actor = 1;
    match.ask(0, 3);
    expect(match.lastAsk!.hit, isFalse);
    expect(match.seats[1].books, isEmpty);
    expect(match.lastNote.toLowerCase().contains('laid a book'), isFalse);
    live.fish = match;
    await pumpFish(tester, live);
    expect(find.byKey(const Key('fish-beat')), findsOneWidget);
    expect(find.textContaining('Lamp 1 asks Ada'), findsOneWidget);
    expect(find.textContaining('A book of'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.text('Go Fish!'), findsOneWidget);
    expect(find.textContaining('A book of'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.byKey(const Key('fish-beat')), findsNothing);
    expect(find.textContaining('A book of'), findsNothing);
  });

  testWidgets('AI ask that makes a book shows the book beat, then ends', (
    tester,
  ) async {
    phone(tester);
    final live = await session();
    final match = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(3, 0), const FishCard(5, 0)],
        [const FishCard(3, 1), const FishCard(3, 2), const FishCard(3, 3)],
      ],
      stock: const [],
    );
    match.actor = 1;
    match.ask(0, 3);
    expect(match.lastAsk!.hit, isTrue);
    expect(match.seats[1].books, contains(3));
    expect(match.lastNote.toLowerCase(), contains('laid a book'));
    live.fish = match;
    await pumpFish(tester, live);
    expect(find.byKey(const Key('fish-beat')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.textContaining('gives'), findsOneWidget);
    expect(find.textContaining('A book of'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.byKey(const Key('fish-beat')), findsOneWidget);
    expect(find.text('A book of Owls!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.byKey(const Key('fish-beat')), findsNothing);
    expect(find.textContaining('A book of'), findsNothing);
  });

  testWidgets('Go Fish then handoff is not blocked by the AI card', (
    tester,
  ) async {
    phone(tester);
    final live = await session();
    final match = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(2, 0)],
        [const FishCard(3, 0)],
      ],
      stock: const [FishCard(9, 0), FishCard(1, 0)],
    );
    match.actor = 1;
    match.ask(0, 3);
    expect(match.handingOff, isTrue);
    live.fish = match;
    await pumpFish(tester, live);
    expect(find.byKey(const Key('fish-beat')), findsOneWidget);
    expect(find.byKey(const Key('fish-handoff')), findsNothing);

    await finishBeats(tester, book: false);
    expect(find.byKey(const Key('fish-beat')), findsNothing);
    expect(find.textContaining('A book of'), findsNothing);
    expect(find.byKey(const Key('fish-handoff')), findsOneWidget);
    expect(find.textContaining('Ada'), findsWidgets);
  });

  testWidgets('fish AI turn end frame', (tester) async {
    debugDisableShadows = true;
    await tester.runAsync(loadAppFonts);
    phone(tester);
    final live = await session();
    final match = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(2, 0)],
        [const FishCard(3, 0)],
      ],
      stock: const [FishCard(9, 0), FishCard(1, 0)],
    );
    match.actor = 1;
    match.ask(0, 3);
    live.fish = match;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('fish-end-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ListenableBuilder(
            listenable: live,
            builder: (context, _) => FishPage(session: live),
          ),
        ),
      ),
    );
    await tester.pump();
    await finishBeats(tester, book: false);
    expect(find.byKey(const Key('fish-handoff')), findsOneWidget);
    await _shoot(tester, 'fish-ai-turn-end', 'fish-end-shot');
  });
}

Future<void> _shoot(WidgetTester tester, String name, String key) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(Key(key)),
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
