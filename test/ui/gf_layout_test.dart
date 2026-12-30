import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/fish/fish_page.dart';
import 'package:lamp_table/ui/fish/fish_voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('Go Fish start rail keeps speaker and gear at 44 dp', (
    tester,
  ) async {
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
    await session.openGoFish(seats: 2);
    session.skipCoach();

    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FishPage(session: session),
        ),
      ),
    );
    await tester.pump();

    final speaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    final gear = tester.getRect(find.byKey(const Key('table-settings')));
    expect(speaker.width, greaterThanOrEqualTo(44));
    expect(speaker.height, greaterThanOrEqualTo(44));
    expect(gear.width, greaterThanOrEqualTo(44));
    expect(gear.height, greaterThanOrEqualTo(44));
    expect(speaker.overlaps(gear), isFalse);
    final seats = tester.getRect(find.byKey(const Key('fish-seats-2')));
    expect(seats.height, greaterThanOrEqualTo(44));
  });

  testWidgets('seven-card names stay in the uncovered strip', (tester) async {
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
    const seven = [
      FishCard(1, 0),
      FishCard(2, 0),
      FishCard(3, 0),
      FishCard(5, 0),
      FishCard(8, 0),
      FishCard(11, 0),
      FishCard(12, 0),
    ];
    session.fish = FishMatch.testDeal(
      names: const ['Ada', 'Bea'],
      humans: const [true, true],
      hands: [
        seven,
        [const FishCard(4, 0), const FishCard(6, 0)],
      ],
      stock: const [FishCard(7, 0)],
    );
    session.skipCoach();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FishPage(session: session),
        ),
      ),
    );
    await tester.pump();

    final codes = ['AC', '2C', '3C', '5C', '8C', 'JC', 'QC'];
    for (var i = 0; i < codes.length; i++) {
      final card = tester.getRect(find.byKey(Key('fish-card-${codes[i]}')));
      final name = tester.getRect(
        find.descendant(
          of: find.byKey(Key('fish-card-${codes[i]}')),
          matching: find.byType(Text),
        ),
      );
      expect(name.height, greaterThan(8), reason: codes[i]);
      expect(name.left, greaterThanOrEqualTo(card.left - 0.5));
      if (i < codes.length - 1) {
        final next = tester.getRect(
          find.byKey(Key('fish-card-${codes[i + 1]}')),
        );
        expect(
          name.right,
          lessThanOrEqualTo(next.left + 0.5),
          reason: '${codes[i]} name covered',
        );
      } else {
        expect(name.right, lessThanOrEqualTo(card.right + 0.5));
      }
    }
  });
}
