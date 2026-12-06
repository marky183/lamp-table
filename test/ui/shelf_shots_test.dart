import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/shelf/scaled_shelf_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

/// Uncompressed PNG. The engine PNG encoder deadlocks in flutter_tester.
Uint8List _png(int width, int height, Uint8List rgba) {
  final rows = BytesBuilder(copy: false);
  final stride = width * 4;
  for (var y = 0; y < height; y++) {
    rows.addByte(0);
    rows.add(rgba.sublist(y * stride, y * stride + stride));
  }
  final idat = ZLibEncoder().convert(rows.takeBytes());
  final out = BytesBuilder(copy: false);
  out.add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final name = type.codeUnits;
    final body = BytesBuilder(copy: false)
      ..add(name)
      ..add(data);
    final payload = body.toBytes();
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadAppFonts);

  Future<TableSession> mark() async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 2),
    );
    session.putTheTrayDown();
    return session;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    await settle(tester);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shelf-shot')),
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

  Future<void> frame(
    WidgetTester tester,
    TableSession session,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shelf-shot'),
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          home: ScaledShelfPage(
            key: UniqueKey(),
            session: session,
            clock: () => DateTime(2026, 10, 17, 21),
          ),
        ),
      ),
    );
    await settle(tester);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(0);
    await tester.pump();
  }

  testWidgets('write shelf screenshots', (tester) async {
    debugDisableShadows = true;
    const phone = Size(412, 915);
    final home = await mark();
    await frame(tester, home, phone);
    await shoot(tester, 'shelf-home');

    final live = await mark();
    final match = FarkleMatch.newGame(HouseRules.official);
    match.players[0].score = 4350;
    match.players[1].score = 3900;
    live.match = match;
    live.putTheTrayDown();
    await frame(tester, live, phone);
    await shoot(tester, 'shelf-home-continue');

    final cards = await mark();
    await frame(tester, cards, phone);
    await tester.tap(find.byKey(const Key('shelf-chip-cards')));
    await settle(tester);
    await shoot(tester, 'shelf-cards');

    final setup = await mark();
    await frame(tester, setup, phone);
    await tester.tap(find.byKey(const Key('shelf-play-farkle')));
    await settle(tester);
    await shoot(tester, 'shelf-setup');
    await tester.tap(find.byKey(const Key('shelf-count-8')));
    await settle(tester);
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('shelf-seat-7'))),
      alignment: 0.4,
    );
    await settle(tester);
    await shoot(tester, 'shelf-setup-8');

    final soon = await mark();
    await frame(tester, soon, phone);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('shelf-coming-soon')),
      240,
      scrollable: list,
    );
    await tester.drag(list, const Offset(0, -40));
    await settle(tester);
    await tester.tap(find.byKey(const Key('shelf-coming-soon')));
    await settle(tester);
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('shelf-coming-soon'))),
      alignment: 0.08,
    );
    await settle(tester);
    expect(find.text('Coming soon (8)'), findsOneWidget);
    expect(find.byKey(const Key('shelf-soon-old-maid')), findsOneWidget);
    await shoot(tester, 'shelf-coming-soon');

    final wide = await mark();
    await frame(tester, wide, const Size(1200, 800));
    await shoot(tester, 'shelf-tablet-landscape');
  });
}
