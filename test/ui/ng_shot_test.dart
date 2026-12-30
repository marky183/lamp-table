import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/theme/looks.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/run/run_page.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/widgets/dice_sprites.dart';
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

  Widget frame(TableSession session, Widget Function() page) {
    return MaterialApp(
      theme: ThemeData(fontFamily: 'Outfit'),
      home: RepaintBoundary(
        key: const Key('shot'),
        child: ColoredBox(
          color: NightPalette.walnut,
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) => page(),
          ),
        ),
      ),
    );
  }

  void size(WidgetTester tester, Size logical) {
    tester.view.physicalSize = logical;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('new game stills', (tester) async {
    await tester.runAsync(loadAppFonts);

    size(tester, const Size(412, 915));
    final farkle = await fresh();
    farkle.match = FarkleMatch.newGame(HouseRules.official)..roll();
    farkle.surface = AppSurface.play;
    farkle.foreground = 'farkle';
    await tester.pumpWidget(frame(farkle, () => FarklePage(session: farkle)));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      await DiceSprites.precache(context);
    });
    await tester.pump();
    await shot(tester, 'ng-farkle-phone.png');
    await tester.tap(find.byKey(const Key('new-game')));
    await tester.pump();
    expect(find.byKey(const Key('new-game-confirm')), findsOneWidget);
    await shot(tester, 'ng-confirm-phone.png');

    final eight = await fresh();
    eight.setSetupCount(8);
    await eight.dealMeIn();
    eight.skipCoach();
    eight.match!.roll();
    await tester.pumpWidget(frame(eight, () => FarklePage(session: eight)));
    await shot(tester, 'ng-farkle-8seat.png');

    final fish = await fresh();
    await fish.startShelfTable(
      gameId: 'go-fish',
      seats: 2,
      mood: fish.draft.aiTemper,
      lampSeats: const {},
      seatNames: const ['Ada', 'Bea'],
    );
    fish.skipCoach();
    await tester.pumpWidget(frame(fish, () => FishPage(session: fish)));
    await shot(tester, 'ng-gofish-phone.png');

    final run = await fresh();
    await run.startShelfTable(
      gameId: 'run',
      seats: 2,
      mood: run.draft.aiTemper,
      lampSeats: const {},
      seatNames: const ['Ada', 'Bea'],
    );
    run.skipCoach();
    await tester.pumpWidget(frame(run, () => RunPage(session: run)));
    await shot(tester, 'ng-run-phone.png');

    final card = await fresh();
    card.setScorecardOnly(true);
    card.setSetupCount(2);
    await card.dealMeIn();
    await tester.pumpWidget(frame(card, () => ScorecardPage(session: card)));
    await shot(tester, 'ng-scorecard-phone.png');

    size(tester, const Size(1280, 800));
    final tablet = await fresh();
    tablet.match = FarkleMatch.newGame(HouseRules.official)..roll();
    tablet.surface = AppSurface.play;
    tablet.foreground = 'farkle';
    await tester.pumpWidget(frame(tablet, () => FarklePage(session: tablet)));
    await shot(tester, 'ng-farkle-tablet.png');
  });
}
