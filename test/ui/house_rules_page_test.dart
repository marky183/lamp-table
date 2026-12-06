import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/rules/house_rules_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero
      ..surface = AppSurface.rules;
  }

  Widget listen(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => HouseRulesPage(session: session),
      ),
    );
  }

  testWidgets('opening knob names 0 already on and 500 Official', (tester) async {
    final session = await fresh();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.text('Opening'), findsWidgets);
    expect(find.text('500 · Official'), findsOneWidget);
    expect(
      find.textContaining('Official 500 · Our house and Kids already on'),
      findsOneWidget,
    );
    expect(find.textContaining('2–8, then Friend'), findsOneWidget);
    expect(find.byKey(const Key('rule-last-round')), findsOneWidget);
    expect(find.text('On · Official'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rule-opening')));
    await tester.pump();
    expect(session.draft.onTheBoard, 1000);
    expect(find.text('1,000'), findsWidgets);

    await tester.tap(find.byKey(const Key('rule-opening')));
    await tester.pump();
    expect(session.draft.onTheBoard, 0);
    expect(find.text('0 · already on'), findsOneWidget);
  });

  testWidgets('players knob reaches 8 before Friend · async', (tester) async {
    final session = await fresh();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('rule-players')));
    await tester.pump();
    expect(find.text('You + Lamp'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rule-players')));
    await tester.pump();
    expect(session.draft.mode, PlayMode.passAndPlay);
    expect(session.draft.humanCount, 2);
    expect(find.text('2 · pass'), findsOneWidget);

    for (var seats = 3; seats <= 8; seats++) {
      await tester.tap(find.byKey(const Key('rule-players')));
      await tester.pump();
      expect(session.draft.mode, PlayMode.passAndPlay, reason: '$seats');
      expect(session.draft.seatCount, seats);
      expect(find.text('$seats · pass'), findsOneWidget);
    }

    await tester.tap(find.byKey(const Key('rule-players')));
    await tester.pump();
    expect(session.draft.mode, PlayMode.friendAsync);
    expect(find.text('Friend · async'), findsOneWidget);
  });

  testWidgets('Kids and Our house presets change opening and play-to', (
    tester,
  ) async {
    final session = await fresh();
    await tester.pumpWidget(listen(session));
    await tester.pump();

    await tester.tap(find.text('Kids'));
    await tester.pump();
    expect(session.draft.playTo, 5000);
    expect(session.draft.onTheBoard, 0);
    expect(find.text('0 · already on'), findsOneWidget);
    expect(find.text('5,000'), findsOneWidget);

    await tester.tap(find.text('Our house'));
    await tester.pump();
    expect(session.draft.playTo, 10000);
    expect(session.draft.onTheBoard, 0);
    expect(find.text('10,000'), findsOneWidget);
    expect(session.preset, RulesPreset.ourHouse);
  });

  testWidgets('You vs Lamp shows Cozy / Steady / Sharp and keeps it on Official', (
    tester,
  ) async {
    final session = await fresh();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('rule-ai-temper')));
    await tester.pump();
    expect(find.text('Lamp mood'), findsOneWidget);
    expect(find.textContaining('Lamp'), findsWidgets);
    expect(find.text('Steady'), findsWidgets);

    await tester.tap(find.byKey(const Key('rule-ai-sharp')));
    await tester.pump();
    expect(session.draft.aiTemper, AiTemper.sharp);
    expect(session.preset, RulesPreset.official);

    await tester.tap(find.text('Kids'));
    await tester.pump();
    expect(session.draft.playTo, 5000);
    expect(session.draft.aiTemper, AiTemper.sharp);

    await tester.ensureVisible(find.byKey(const Key('rule-players')));
    await tester.tap(find.byKey(const Key('rule-players')));
    await tester.pump();
    expect(session.draft.mode, PlayMode.passAndPlay);
    expect(find.byKey(const Key('rule-ai-temper')), findsNothing);
  });

  testWidgets('chairs: All human, Fill rest with Lamp, tap a Lamp seat', (
    tester,
  ) async {
    final session = await fresh();
    await tester.pumpWidget(listen(session));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('rule-chair-mix')));
    await tester.pump();
    expect(find.byKey(const Key('rule-fill-lamp')), findsOneWidget);
    expect(session.draft.isFillRestLamp, isTrue);

    await tester.ensureVisible(find.byKey(const Key('rule-all-human')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('rule-all-human')));
    await tester.pump();
    expect(session.draft.mode, PlayMode.passAndPlay);
    expect(session.draft.seatCount, 2);
    expect(session.draft.lampCount, 0);
    expect(find.byKey(const Key('rule-ai-temper')), findsNothing);

    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(find.byKey(const Key('rule-players')));
      await tester.tap(find.byKey(const Key('rule-players')));
      await tester.pump();
    }
    expect(session.draft.seatCount, 4);
    expect(find.text('4 · pass'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('rule-fill-lamp')));
    await tester.tap(find.byKey(const Key('rule-fill-lamp')));
    await tester.pump();
    expect(session.draft.isFillRestLamp, isTrue);
    expect(session.draft.resolvedAiSeats, [1, 2, 3]);
    expect(find.text('4 · fill Lamp'), findsOneWidget);
    expect(find.byKey(const Key('rule-ai-temper')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('rule-chair-p2')));
    await tester.tap(find.byKey(const Key('rule-chair-p2')));
    await tester.pump();
    expect(session.draft.seatIsAi(2), isFalse);
    expect(session.draft.resolvedAiSeats, [1, 3]);
    expect(find.text('4 · 2 Lamp'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rule-chair-p0')));
    await tester.pump();
    expect(session.draft.seatIsAi(0), isFalse);
  });

  testWidgets('Run pad picks Official / Shuffle / Mirror / Rotate / Lantern', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('run-rules-layout')), findsOneWidget);
    expect(find.byKey(const Key('run-rules-layout-official')), findsOneWidget);
    expect(find.byKey(const Key('run-rules-preset-official')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('run-rules-layout-shuffle')));
    await tester.tap(find.byKey(const Key('run-rules-layout-shuffle')));
    await tester.pump();
    expect(session.draftRunLayout, RunLayout.shuffle);
    expect(session.runPreset, RulesPreset.ourHouse);

    await tester.ensureVisible(find.byKey(const Key('run-rules-layout-mirror')));
    await tester.tap(find.byKey(const Key('run-rules-layout-mirror')));
    await tester.pump();
    expect(session.draftRunLayout, RunLayout.mirror);

    await tester.ensureVisible(find.byKey(const Key('run-rules-layout-rotate')));
    await tester.tap(find.byKey(const Key('run-rules-layout-rotate')));
    await tester.pump();
    expect(session.draftRunLayout, RunLayout.rotate);

    await tester.ensureVisible(find.byKey(const Key('run-rules-preset-kids')));
    await tester.tap(find.byKey(const Key('run-rules-preset-kids')));
    await tester.pump();
    expect(session.draftRunLayout, RunLayout.lantern);
    expect(session.runPreset, RulesPreset.kids);

    await tester.ensureVisible(find.byKey(const Key('run-rules-preset-official')));
    await tester.tap(find.byKey(const Key('run-rules-preset-official')));
    await tester.pump();
    expect(session.draftRunLayout, RunLayout.official);
    expect(find.textContaining('Sequence'), findsNothing);
  });
}
