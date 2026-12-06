import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/ui/widgets/physics_dice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tumbling cube paints visible faces without crashing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CustomPaint(
              size: const Size(56, 56),
              painter: TumblingCubePainter(
                rx: 0.4,
                ry: 1.1,
                rz: 0.7,
                held: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CustomPaint(
              size: const Size(56, 56),
              painter: TumblingCubePainter(
                rx: 2.2,
                ry: -0.8,
                rz: 3.4,
                held: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('dice cup shake beat runs without crashing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: DiceCup(epoch: 1, pouring: true, width: 72, height: 72),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('dice-cup')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pour settles to ivory faces when flight ends', (tester) async {
    final dice = List.generate(6, (i) => TableDie(id: i, face: i + 1));
    await tester.pumpWidget(
      _pit(dice, inFlight: true, epoch: 1),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 380));
    expect(find.byType(TumblingDie), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _pit(dice, inFlight: false, epoch: 1),
    );
    await tester.pump();
    expect(find.byType(IvoryDie), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('locked dice stay put while others pour', (tester) async {
    final dice = [
      TableDie(id: 0, face: 1, locked: true),
      TableDie(id: 1, face: 5, locked: true),
      TableDie(id: 2, face: 2),
      TableDie(id: 3, face: 3),
      TableDie(id: 4, face: 4),
      TableDie(id: 5, face: 6),
    ];
    await tester.pumpWidget(
      _pit(dice, inFlight: false, epoch: 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(IvoryDie), findsNWidgets(6));

    await tester.pumpWidget(
      _pit(dice, inFlight: true, epoch: 2),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(IvoryDie), findsAtLeast(2));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _pit(dice, inFlight: false, epoch: 2),
    );
    await tester.pump();
    expect(find.byType(IvoryDie), findsNWidgets(6));
  });

  testWidgets('reduced-motion pour crossfades settled ivory without tumble', (
    tester,
  ) async {
    final dice = List.generate(6, (i) => TableDie(id: i, face: i + 1));
    await tester.pumpWidget(
      _pit(dice, inFlight: true, epoch: 4, reducedMotion: true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byType(TumblingDie), findsNothing);
    expect(find.byType(IvoryDie), findsNWidgets(6));
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byType(TumblingDie), findsNothing);
    expect(find.byType(IvoryDie), findsNWidgets(6));

    await tester.pumpWidget(
      _pit(dice, inFlight: false, epoch: 4, reducedMotion: true),
    );
    await tester.pump();
    expect(find.byType(IvoryDie), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('scoring glow stays off while dice are still tumbling', (
    tester,
  ) async {
    final dice = List.generate(6, (i) => TableDie(id: i, face: i == 0 ? 1 : 2));
    await tester.pumpWidget(
      _pit(dice, inFlight: true, epoch: 7, hintIds: const {0}),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 380));
    expect(find.byType(TumblingDie), findsWidgets);
    for (final die in tester.widgetList<TumblingDie>(find.byType(TumblingDie))) {
      expect(die.hint, isFalse);
    }
    expect(tester.takeException(), isNull);
  });

  test('pour beat shake is 120–280ms and tip is 80–160ms', () {
    const ms = DicePourBeat.durationMs;
    var shakeEnd = 0;
    var tipStartMs = -1;
    var tipPeakMs = -1;
    var tipRise = 0.0;
    for (var i = 0; i <= 80; i++) {
      final t = i / 80;
      final p = DicePourBeat.pose(t);
      final at = (t * ms).round();
      if (t < 0.38 && p.dx.abs() + (p.rot - p.tip * 0.54).abs() > 0.002) {
        shakeEnd = at;
      }
      if (p.tip > 0 && tipStartMs < 0) tipStartMs = at;
      if (p.tip >= tipRise) {
        tipRise = p.tip;
        tipPeakMs = at;
      }
    }
    expect(shakeEnd, greaterThanOrEqualTo(120));
    expect(shakeEnd, lessThanOrEqualTo(280));
    expect(tipPeakMs - tipStartMs, greaterThanOrEqualTo(80));
    expect(tipPeakMs - tipStartMs, lessThanOrEqualTo(160));
  });

  testWidgets('tapping a scoring die in the pit registers the hold', (
    tester,
  ) async {
    final tapped = <int>[];
    final dice = [
      TableDie(id: 0, face: 1),
      TableDie(id: 1, face: 2),
      TableDie(id: 2, face: 5),
      TableDie(id: 3, face: 3),
      TableDie(id: 4, face: 4),
      TableDie(id: 5, face: 6),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 280,
            child: PhysicsDicePit(
              dice: dice,
              inFlight: false,
              epoch: 0,
              pourFromCup: true,
              cupReserve: 86,
              enabled: true,
              hintIds: const {0, 2},
              onTapDie: tapped.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('pit-die-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pit-die-0')));
    await tester.pump();
    expect(tapped, [0]);
    await tester.tap(find.byKey(const Key('pit-die-1')));
    await tester.pump();
    expect(tapped, [0, 1]);
  });

  test('dice cup PNG is a cutout with transparent corners', () async {
    final data = await rootBundle.load('assets/props/dice_cup.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(bytes, isNotNull);
    int alpha(int x, int y) => bytes!.getUint8((y * img.width + x) * 4 + 3);
    expect(alpha(0, 0), 0);
    expect(alpha(img.width - 1, 0), 0);
    expect(alpha(0, img.height - 1), 0);
    expect(alpha(img.width - 1, img.height - 1), 0);
    expect(alpha(img.width ~/ 2, img.height ~/ 2), greaterThan(200));
  });
}

Widget _pit(
  List<TableDie> dice, {
  required bool inFlight,
  required int epoch,
  bool reducedMotion = false,
  Set<int> hintIds = const {},
}) {
  return MaterialApp(
    builder: (context, child) {
      final mq = MediaQuery.of(context);
      return MediaQuery(
        data: mq.copyWith(disableAnimations: reducedMotion),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: Scaffold(
      body: SizedBox(
        width: 420,
        height: 280,
        child: PhysicsDicePit(
          dice: dice,
          inFlight: inFlight,
          epoch: epoch,
          pourFromCup: true,
          cupReserve: 86,
          hintIds: hintIds,
          onTapDie: (_) {},
        ),
      ),
    ),
  );
}
