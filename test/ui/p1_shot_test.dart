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
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/theme/looks.dart';
import 'package:lamp_table/theme/palette.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
import 'package:lamp_table/ui/shelf/shelf_model.dart';
import 'package:lamp_table/ui/shelf/shelf_setup_sheet.dart';
import 'package:lamp_table/ui/widgets/dice_sprites.dart';
import 'package:lamp_table/ui/widgets/physics_dice.dart';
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

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  Future<TableSession> play({
    HouseRules? rules,
    List<int> faces = const [1, 1, 1, 5, 2, 3, 5, 2, 4, 6, 3, 3],
  }) async {
    final session = await fresh();
    final match = FarkleMatch.newGame(
      rules ?? HouseRules.official,
      rng: ScriptedDiceRng(faces),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;
    return session;
  }

  Widget listen(TableSession session, Widget page) {
    return RepaintBoundary(
      key: const Key('p1-shot'),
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

  testWidgets('phase 1 frames', (tester) async {
    await tester.runAsync(loadAppFonts);
    await tester.runAsync(Looks.preload);

    final mid = await play();
    mid.diceInFlight = true;
    mid.rollEpoch = 1;
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(mid, FarklePage(session: mid)));
    await warm(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byType(TumblingDie), findsWidgets);
    await _shoot(tester, 'p1-farkle-portrait-midroll');

    final settled = await play();
    await holdScoring(settled.match!);
    settled.match = settled.match;
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(settled, FarklePage(session: settled)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const Key('kept-dice-row')), findsOneWidget);
    await _shoot(tester, 'p1-farkle-portrait-settled');

    view(tester, const Size(360, 360));
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('p1-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LampPalette.theme(),
          home: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/scenes/table_portrait.webp',
                fit: BoxFit.cover,
              ),
              const Center(
                child: IvoryDie(
                  face: 5,
                  held: false,
                  angle: 0.12,
                  blur: 0,
                  size: 168,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 80));
    await _shoot(tester, 'p1-dice-closeup');

    view(tester, const Size(360, 360));
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('p1-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LampPalette.theme(),
          home: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/scenes/table_portrait.webp',
                fit: BoxFit.cover,
              ),
              Center(
                child: Image.asset(
                  CupSprites.rest,
                  width: 220,
                  height: 220,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await warm(tester);
    await _shoot(tester, 'p1-cup');

    final tablet = await play();
    await holdScoring(tablet.match!);
    tablet.match = tablet.match;
    view(tester, const Size(1024, 768));
    await tester.pumpWidget(listen(tablet, FarklePage(session: tablet)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 320));
    await _shoot(tester, 'p1-farkle-tablet');

    final eight = await play(
      rules: HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
    );
    await holdScoring(eight.match!);
    eight.match = eight.match;
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(eight, FarklePage(session: eight)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 320));
    await _shoot(tester, 'p1-farkle-8seat');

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
    await _shoot(tester, 'p1-scorecard-rail');
    await _shoot(tester, 'p1-scorecard-chips');

    final setup = await fresh();
    await setup.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 2),
    );
    view(tester, const Size(412, 915));
    await tester.pumpWidget(
      listen(
        setup,
        Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showShelfSetup(context, setup, farkleEntry),
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _shoot(tester, 'p1-setup-names');
    await tester.tap(find.byKey(const Key('shelf-setup-close')));
    await tester.pumpAndSettle();

    final fish = await fresh();
    await fish.saveProfile(const SeatProfile(displayName: 'Ada', chipIndex: 2));
    await fish.startShelfTable(
      gameId: 'go-fish',
      seats: 3,
      mood: AiTemper.steady,
      lampSeats: const {1, 2},
    );
    fish.coachOpen = false;
    view(tester, const Size(412, 915));
    await tester.pumpWidget(listen(fish, FishPage(session: fish)));
    await warm(tester);
    await tester.pump(const Duration(milliseconds: 80));
    await _shoot(tester, 'p1-gofish-table');
  });
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('p1-shot')),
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
