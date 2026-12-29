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
import 'package:lamp_table/theme/palette.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/widgets/dice_sprites.dart';
import 'package:lamp_table/ui/widgets/physics_dice.dart';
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
      ..fishCoachSeen = true;
  }

  void view(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget listen(TableSession session, Widget page) {
    return RepaintBoundary(
      key: const Key('fx-shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LampPalette.theme(),
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => page,
        ),
      ),
    );
  }

  Future<void> warm(WidgetTester tester) async {
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await DiceSprites.precache(context);
      await precacheImage(const AssetImage(CupSprites.rest), context);
      await precacheImage(
        const AssetImage('assets/scenes/table_portrait.webp'),
        context,
      );
      await precacheImage(
        const AssetImage('assets/scenes/table_landscape.webp'),
        context,
      );
    });
    await tester.pump();
  }

  testWidgets('fix pass frames', (tester) async {
    await tester.runAsync(loadAppFonts);

    final tablet = await fresh();
    final held = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng(const [1, 1, 1, 5, 2, 3]),
    );
    held.roll();
    for (final die in held.liveDice) {
      if (die.face == 1 || die.face == 5) held.toggleDie(die.id);
    }
    tablet.match = held;
    tablet.surface = AppSurface.play;
    view(tester, const Size(1024, 768));
    await tester.pumpWidget(listen(tablet, FarklePage(session: tablet)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 320));
    await _shoot(tester, 'fx-farkle-tablet');

    final six = await fresh();
    final open = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng(const [1, 2, 3, 4, 6, 2]),
    );
    open.roll();
    six.match = open;
    six.surface = AppSurface.play;
    view(tester, const Size(1024, 768));
    await tester.pumpWidget(listen(six, FarklePage(session: six)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await _shoot(tester, 'fx-farkle-tablet-6dice');

    final portrait = await fresh();
    final settled = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng(const [1, 1, 1, 5, 2, 3]),
    );
    settled.roll();
    for (final die in settled.liveDice) {
      if (die.face == 1 || die.face == 5) settled.toggleDie(die.id);
    }
    portrait.match = settled;
    portrait.surface = AppSurface.play;
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(portrait, FarklePage(session: portrait)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 320));
    await _shoot(tester, 'fx-farkle-portrait-settled');

    Future<void> fishHand(List<FishCard> hand, String name) async {
      final session = await fresh();
      session.fish = FishMatch.testDeal(
        names: const ['Ada', 'Lamp'],
        humans: const [true, false],
        hands: [
          hand,
          [const FishCard(2, 0), const FishCard(4, 0)],
        ],
        stock: const [FishCard(6, 0)],
      );
      view(tester, const Size(412, 915));
      await tester.pumpWidget(listen(session, FishPage(session: session)));
      await warm(tester);
      await _shoot(tester, name);
    }

    await fishHand(const [
      FishCard(1, 0),
      FishCard(3, 0),
      FishCard(5, 0),
      FishCard(8, 0),
      FishCard(13, 1),
    ], 'fx-gofish-hand-5');
    await fishHand(const [
      FishCard(1, 0),
      FishCard(2, 0),
      FishCard(3, 0),
      FishCard(5, 0),
      FishCard(8, 0),
      FishCard(11, 0),
      FishCard(13, 1),
    ], 'fx-gofish-hand-7');

    final book = await fresh();
    final pond = FishMatch.testDeal(
      names: const ['Ada', 'Lamp 1'],
      humans: const [true, false],
      hands: [
        [const FishCard(3, 0), const FishCard(5, 0)],
        [const FishCard(3, 1), const FishCard(3, 2), const FishCard(3, 3)],
      ],
      stock: const [],
    );
    pond.actor = 1;
    pond.ask(0, 3);
    book.fish = pond;
    book.thinkPause = const Duration(seconds: 3);
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(book, FishPage(session: book)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    expect(find.text('A book of Owls!'), findsOneWidget);
    await _shoot(tester, 'fx-gofish-book-beat');

    final pad = await fresh();
    await pad.saveProfile(const SeatProfile(displayName: 'Ada', chipIndex: 2));
    pad.setScorecardOnly(true);
    pad.setSetupCount(2);
    pad.setSeatName(0, 'Ada');
    pad.setSeatName(1, 'Alex');
    await pad.dealMeIn();
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(pad, ScorecardPage(session: pad)));
    await warm(tester);
    await _shoot(tester, 'fx-scorecard-rail');
  });
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('fx-shot')),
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
