import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/farkle/kept_dice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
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

  Future<TableSession> play({
    HouseRules? rules,
    List<int> faces = const [1, 1, 1, 5, 2, 3, 5, 2, 4, 6, 3, 3],
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      rules ?? HouseRules.official,
      rng: ScriptedDiceRng(faces),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;
    return session;
  }

  Widget listen(TableSession session, {Key? shot}) {
    final page = ListenableBuilder(
      listenable: session,
      builder: (context, _) => FarklePage(session: session),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: shot == null ? page : RepaintBoundary(key: shot, child: page),
    );
  }

  void view(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> holdScoring(FarkleMatch match) async {
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
  }

  test('kept dice group by scoring set', () {
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    match.toggleDie(0);
    match.toggleDie(1);
    match.toggleDie(2);
    match.toggleDie(3);
    final groups = groupKeptDice(keptDiceOf(match), match);
    expect(groups.length, 2);
    expect(groups[0].map((d) => d.face), everyElement(1));
    expect(groups[1].single.face, 5);
    expect(keptTurnScore(match), 1050);
  });

  testWidgets('selecting dice moves them to the kept row and opens the tray', (
    tester,
  ) async {
    view(tester, const Size(412, 915));
    final session = await play();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('kept-dice-row')), findsNothing);
    expect(find.byKey(const Key('pit-die-0')), findsOneWidget);

    await session.toggleDie(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('kept-dice-row')), findsOneWidget);
    expect(find.byKey(const Key('kept-die-0')), findsOneWidget);
    expect(find.byKey(const Key('pit-die-0')), findsNothing);
    expect(find.byKey(const Key('pit-die-4')), findsOneWidget);
    expect(find.byKey(const Key('kept-turn-score')), findsOneWidget);
    expect(find.text('100'), findsWidgets);
    expect(find.text('this turn'), findsOneWidget);
    final kept = tester.getRect(find.byKey(const Key('kept-dice-row')));
    final caption = tester.getRect(find.byKey(const Key('hold-caption')));
    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    expect(caption.bottom, lessThanOrEqualTo(kept.top + 1));
    expect(kept.bottom, lessThanOrEqualTo(bank.top - 2));
    expect(kept.bottom, greaterThan(bank.top - 28));

    await tester.tap(find.byKey(const Key('kept-die-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(session.match!.dice[0].selected, isFalse);
    expect(find.byKey(const Key('kept-die-0')), findsNothing);
    expect(find.byKey(const Key('pit-die-0')), findsOneWidget);
  });

  testWidgets('kept dice lock after the next roll and stay out of the tray', (
    tester,
  ) async {
    view(tester, const Size(412, 915));
    final session = await play();
    final match = session.match!;
    await holdScoring(match);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('kept-die-0')), findsOneWidget);
    expect(match.roll(), isTrue);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(match.dice[0].locked, isTrue);
    expect(find.byKey(const Key('kept-die-0')), findsOneWidget);
    expect(find.byKey(const Key('pit-die-0')), findsNothing);
    expect(find.byKey(const Key('pit-die-4')), findsOneWidget);

    await tester.tap(find.byKey(const Key('kept-die-0')));
    await tester.pump();
    expect(match.dice[0].locked, isTrue);
    expect(find.byKey(const Key('kept-die-0')), findsOneWidget);
  });

  testWidgets('kept row clears on bank, and hot dice return all six', (
    tester,
  ) async {
    view(tester, const Size(800, 600));
    final session = await play(
      faces: const [1, 1, 1, 5, 5, 5, 1, 5, 2, 3, 4, 6],
    );
    final match = session.match!;
    match.players[0].onBoard = true;
    for (final die in match.dice) {
      match.toggleDie(die.id);
    }
    expect(match.selectionScore.valid, isTrue);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('kept-dice-row')), findsOneWidget);

    expect(match.roll(), isTrue);
    expect(match.dice.every((d) => !d.locked), isTrue);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('kept-dice-row')), findsNothing);

    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    expect(match.canBank, isTrue);
    match.bank();
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('kept-dice-row')), findsNothing);
  });

  testWidgets('kept row fits a 4-seat table', (tester) async {
    view(tester, const Size(412, 915));
    final session = await play(
      rules: HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 4,
      ),
    );
    await holdScoring(session.match!);
    session.match = session.match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('kept-dice-row')), findsOneWidget);
    expect(find.byKey(const Key('score-stand-p3')), findsOneWidget);
    expect(find.byKey(const Key('pit-die-4')), findsOneWidget);
    final kept = tester.getRect(find.byKey(const Key('kept-dice-row')));
    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    expect(kept.bottom, lessThanOrEqualTo(bank.top - 2));
  });

  testWidgets('eight-seat kept dice keep a 44 dp tap target', (tester) async {
    view(tester, const Size(412, 915));
    final session = await play(
      rules: HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
    );
    await holdScoring(session.match!);
    session.match = session.match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    final die = tester.getRect(find.byKey(const Key('kept-die-0')));
    expect(die.width, greaterThanOrEqualTo(44));
    expect(die.height, greaterThanOrEqualTo(44));
    final speaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    final leave = tester.getRect(find.byKey(const Key('leave-table')));
    final stand = tester.getRect(find.byKey(const Key('score-stand-p0')));
    expect(speaker.overlaps(leave), isFalse);
    expect(speaker.bottom, lessThanOrEqualTo(stand.top + 1));
  });

  testWidgets('kept strip sits above BANK on tablet landscape', (tester) async {
    view(tester, const Size(1024, 768));
    final session = await play();
    await holdScoring(session.match!);
    session.match = session.match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    final kept = tester.getRect(find.byKey(const Key('kept-dice-row')));
    final caption = tester.getRect(find.byKey(const Key('hold-caption')));
    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    final tray = tester.getRect(find.byKey(const Key('walnut-tray')));
    expect(caption.bottom, lessThanOrEqualTo(kept.top + 1));
    expect(kept.bottom, lessThanOrEqualTo(bank.top - 2));
    expect(tray.width, greaterThan(220));
    expect(tray.bottom, lessThanOrEqualTo(caption.top + 1));
  });

  testWidgets('eight stands stay visible with the kept strip above BANK', (
    tester,
  ) async {
    view(tester, const Size(412, 915));
    final session = await play(
      rules: HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
    );
    await holdScoring(session.match!);
    session.match = session.match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      final stand = tester.getRect(find.byKey(Key('score-stand-p$i')));
      expect(stand.top, greaterThanOrEqualTo(0));
      expect(stand.bottom, lessThan(915));
      expect(stand.left, greaterThanOrEqualTo(0));
      expect(stand.right, lessThanOrEqualTo(412));
    }
    final kept = tester.getRect(find.byKey(const Key('kept-dice-row')));
    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    expect(kept.bottom, lessThanOrEqualTo(bank.top - 2));
  });

  testWidgets('this toss and sitting stay honest beside the kept row', (
    tester,
  ) async {
    view(tester, const Size(1024, 768));
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 6, 6, 5, 2, 3, 4, 6]),
    );
    match.roll();
    for (final die in match.liveDice) {
      if (die.face == 1) match.toggleDie(die.id);
    }
    session.match = match;
    session.surface = AppSurface.play;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.text('+100 this toss'), findsOneWidget);
    expect(find.textContaining('sitting'), findsNothing);
    expect(find.byKey(const Key('kept-turn-score')), findsOneWidget);
    expect(find.text('100'), findsWidgets);

    expect(match.roll(), isTrue);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.text('100 sitting'), findsOneWidget);
    expect(find.text('+100 this toss'), findsNothing);
    expect(find.text('this turn'), findsOneWidget);
  });

  testWidgets('AI hold sits in the kept row', (tester) async {
    view(tester, const Size(412, 915));
    final session = await play();
    final match = session.match!;
    match.currentPlayer = 1;
    expect(match.actor.isAi, isTrue);
    await holdScoring(match);
    session.match = match;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('kept-dice-row')), findsOneWidget);
    expect(find.byKey(const Key('kept-die-0')), findsOneWidget);
    expect(find.byKey(const Key('pit-die-0')), findsNothing);
  });

  testWidgets('kept row frames', (tester) async {
    debugDisableShadows = true;
    await tester.runAsync(loadAppFonts);

    Future<void> frame(TableSession session, Size size, String name) async {
      view(tester, size);
      await tester.pumpWidget(listen(session, shot: const Key('kept-shot')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.byKey(const Key('kept-dice-row')), findsOneWidget);
      await _shoot(tester, name);
    }

    final portrait = await play();
    await holdScoring(portrait.match!);
    portrait.match = portrait.match;
    await frame(portrait, const Size(412, 915), 'farkle-kept-row-portrait');

    final locked = await play();
    await holdScoring(locked.match!);
    expect(locked.match!.roll(), isTrue);
    locked.match = locked.match;
    await frame(
      locked,
      const Size(412, 915),
      'farkle-kept-row-locked-portrait',
    );

    final eight = await play(
      rules: HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
    );
    await holdScoring(eight.match!);
    eight.match = eight.match;
    await frame(eight, const Size(412, 915), 'farkle-kept-row-8seat');

    final tablet = await play();
    await holdScoring(tablet.match!);
    tablet.match = tablet.match;
    await frame(tablet, const Size(1024, 768), 'farkle-kept-row-tablet');
  });
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('kept-shot')),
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
