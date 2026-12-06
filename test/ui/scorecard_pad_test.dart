import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/scorecard.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  Future<TableSession> openPad() async {
    final session = await fresh();
    await session.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 2),
    );
    session.setScorecardOnly(true);
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
    session.setSeatName(1, 'Alex');
    await session.dealMeIn();
    return session;
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpPad(WidgetTester tester, TableSession session) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => ScorecardPage(session: session),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('typed setup name sticks and a roster chip does not replace it', (
    tester,
  ) async {
    phone(tester);
    final session = await fresh();
    session.roster.remember('Riley');
    session.setScorecardOnly(true);
    session.setSetupCount(3);
    session.surface = AppSurface.setup;
    session.setupStep = SetupStep.names;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => SetupTablePage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('setup-name-p1')), 'Jordan');
    await tester.pump();
    expect(session.draft.playerNames[1], 'Jordan');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('setup-name-p1')))
          .controller
          ?.text,
      'Jordan',
    );
    await tester.tap(find.byKey(const Key('setup-roster-riley')));
    await tester.pump();
    expect(session.draft.playerNames[1], 'Jordan');
    expect(session.draft.seatNames[0], 'Riley');
  });

  testWidgets('renaming a chair shows on the pad and survives a resume', (
    tester,
  ) async {
    phone(tester);
    final session = await openPad();
    await pumpPad(tester, session);
    expect(find.textContaining('Ada'), findsWidgets);

    await tester.tap(find.byKey(const Key('scorecard-row-p0')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('scorecard-rename-field')),
      'Grandma',
    );
    await tester.tap(find.byKey(const Key('scorecard-rename-save')));
    await tester.pump();
    expect(session.scorecard!.players[0].name, 'Grandma');
    expect(session.labelFor(session.scorecard!.players[0]), 'Grandma');
    expect(find.textContaining('Grandma'), findsWidgets);
    expect(session.roster.byId('grandma')?.name, 'Grandma');

    final resumed = ScorecardMatch.fromJson(
      Map<String, dynamic>.from(session.scorecard!.toJson()),
    );
    session.scorecard = resumed;
    await pumpPad(tester, session);
    expect(session.scorecard!.players[0].name, 'Grandma');
    expect(find.textContaining('Grandma'), findsWidgets);
    expect(find.text('Ada'), findsNothing);
  });

  testWidgets('quick scores fill a pending total and post only on POST', (
    tester,
  ) async {
    phone(tester);
    final session = await openPad();
    await pumpPad(tester, session);
    await tester.tap(find.byKey(const Key('scorecard-tap-300')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scorecard-tap-50')));
    await tester.pump();
    expect(session.scorecard!.players[0].score, 0);
    expect(session.scorecard!.log, isEmpty);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('scorecard-amount')))
          .controller
          ?.text,
      '350',
    );
    expect(find.byKey(const Key('scorecard-preview')), findsOneWidget);

    await tester.tap(find.byKey(const Key('scorecard-clear')));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('scorecard-amount')))
          .controller
          ?.text,
      isEmpty,
    );

    await tester.tap(find.byKey(const Key('scorecard-tap-100')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scorecard-post')));
    await tester.pump();
    expect(session.scorecard!.players[0].score, 100);
    expect(session.scorecard!.currentPlayer, 1);
  });

  testWidgets('Farkle waits for POST, and Undo restores the turn', (
    tester,
  ) async {
    phone(tester);
    final session = await openPad();
    await pumpPad(tester, session);
    expect(find.byKey(const Key('scorecard-undo')), findsOneWidget);

    await tester.tap(find.byKey(const Key('scorecard-zero')));
    await tester.pump();
    expect(session.scorecard!.players[0].farklesThisGame, 0);
    expect(find.textContaining('tap POST to confirm'), findsOneWidget);
    await tester.tap(find.byKey(const Key('scorecard-post')));
    await tester.pump();
    expect(session.scorecard!.players[0].farklesThisGame, 1);
    expect(session.scorecard!.currentPlayer, 1);

    await tester.tap(find.byKey(const Key('scorecard-undo')));
    await tester.pump();
    expect(session.scorecard!.players[0].farklesThisGame, 0);
    expect(session.scorecard!.currentPlayer, 0);
    expect(session.scorecard!.log, isEmpty);

    await tester.tap(find.byKey(const Key('scorecard-tap-500')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scorecard-post')));
    await tester.pump();
    expect(session.scorecard!.players[0].score, 500);
    await tester.tap(find.byKey(const Key('scorecard-undo')));
    await tester.pump();
    expect(session.scorecard!.players[0].score, 0);
    expect(session.scorecard!.currentPlayer, 0);
  });

  testWidgets('scorecard portrait frames', (tester) async {
    debugDisableShadows = true;
    await tester.runAsync(loadAppFonts);
    phone(tester);
    final session = await openPad();
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('scorecard-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ListenableBuilder(
            listenable: session,
            builder: (context, _) => ScorecardPage(session: session),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('scorecard-row-p1')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('scorecard-rename-field')),
      'Jordan',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('scorecard-rename-save')));
    await tester.pump();
    expect(find.textContaining('Jordan'), findsWidgets);
    await _shoot(tester, 'scorecard-rename');

    await tester.tap(find.byKey(const Key('scorecard-tap-300')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scorecard-tap-500')));
    await tester.pump();
    expect(session.scorecard!.log, isEmpty);
    await _shoot(tester, 'scorecard-pending');

    await tester.tap(find.byKey(const Key('scorecard-post')));
    await tester.pump();
    expect(session.scorecard!.players[0].score, 800);
    expect(find.byKey(const Key('scorecard-undo')), findsOneWidget);
    await _shoot(tester, 'scorecard-undo');
  });
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('scorecard-shot')),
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
  final out = BytesBuilder(copy: false);
  out.add(const [137, 80, 78, 71, 13, 10, 26, 10]);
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
