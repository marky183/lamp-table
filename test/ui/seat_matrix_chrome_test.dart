import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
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
      ..tossPause = Duration.zero;
  }

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
  }

  Widget play(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => FarklePage(session: session),
      ),
    );
  }

  Widget rules(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => HouseRulesPage(session: session),
      ),
    );
  }

  Future<void> smokePlay(
    WidgetTester tester,
    TableSession session, {
    required int seats,
    required int humans,
    required int ai,
  }) async {
    await tester.pumpWidget(play(session));
    await tester.pump();
    final match = session.match!;
    expect(match.players.length, seats);
    expect(match.players.where((p) => !p.isAi).length, humans);
    expect(match.players.where((p) => p.isAi).length, ai);

    if (session.coachVisible) {
      expect(find.byKey(const Key('coach-slip-0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('coach-skip')));
      await tester.pump();
      expect(session.coachOpen, isFalse);
    }

    expect(find.byKey(const Key('help-plaque')), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-plaque')));
    await tester.pump();
    expect(find.byKey(const Key('help-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('help-close')));
    await tester.pump();
    expect(session.helpOpen, isFalse);

    expect(find.byKey(const Key('bank-plaque')), findsOneWidget);
    expect(find.byKey(const Key('roll-plaque')), findsOneWidget);
    expect(find.byKey(const Key('leave-table')), findsOneWidget);

    if (match.canRoll && session.canHumanAct) {
      await tester.tap(find.byKey(const Key('roll-plaque')));
      await tester.pump();
      expect(session.match, isNotNull);
      expect(session.match!.isOver, isFalse);
    }

    for (var i = 0; i < seats; i++) {
      expect(find.byKey(Key('score-stand-p$i')), findsOneWidget);
    }
  }

  testWidgets('live smoke: 2 / 4 / 8 human pass + Help/coach', (tester) async {
    phoneView(tester);
    for (final seats in [2, 4, 8]) {
      final session = await fresh();
      session.draft = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: seats,
      );
      session.match = FarkleMatch.newGame(
        session.draft,
        rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
      );
      session.surface = AppSurface.play;
      session.maybeStartCoach();
      await smokePlay(tester, session, seats: seats, humans: seats, ai: 0);
    }
  });

  testWidgets('live smoke: You vs Lamp × Cozy / Steady / Sharp', (tester) async {
    phoneView(tester);
    for (final temper in AiTemper.values) {
      final session = await fresh();
      session.draft = HouseRules.official.copyWith(aiTemper: temper);
      session.match = FarkleMatch.newGame(
        session.draft,
        rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
      );
      session.surface = AppSurface.play;
      session.maybeStartCoach();
      await smokePlay(tester, session, seats: 2, humans: 1, ai: 1);
      expect(session.match!.rules.aiTemper, temper);
      expect(session.ai.temper, temper);
    }
  });

  testWidgets('session dealMeIn matrix: pass, fill Lamp, half, Lamp ×3', (
    tester,
  ) async {
    phoneView(tester);
    for (var seats = 2; seats <= 8; seats++) {
      final session = await fresh();
      session.editDraft(
        HouseRules.official.copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: seats,
        ),
      );
      await session.dealMeIn();
      expect(session.match!.players.length, seats);
      expect(session.match!.players.every((p) => !p.isAi), isTrue);
      expect(session.surface, AppSurface.play);
      expect(session.coachOpen, isTrue);
      session.skipCoach();
      session.openHelp();
      expect(session.helpOpen, isTrue);
      session.hideHelp();
      await session.roll();
      expect(session.match!.phase, isNot(TurnPhase.awaitingRoll));
    }

    for (var seats = 2; seats <= 8; seats++) {
      final session = await fresh();
      session.editDraft(
        HouseRules.official.withSeatTotal(seats).withFillRestLamp(),
      );
      await session.dealMeIn();
      expect(session.match!.players.length, seats);
      expect(session.match!.players.where((p) => p.isAi).length, seats - 1);
      session.skipCoach();
      await session.roll();
      expect(session.match!.phase, isNot(TurnPhase.awaitingRoll));
    }

    for (final seats in [4, 6, 8]) {
      final session = await fresh();
      final start = seats ~/ 2;
      session.editDraft(
        HouseRules.official.copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: seats,
          aiSeats: [for (var i = start; i < seats; i++) i],
        ),
      );
      await session.dealMeIn();
      expect(session.match!.players.where((p) => p.isAi).length, seats ~/ 2);
      expect(session.match!.players.where((p) => !p.isAi).length, seats ~/ 2);
    }

    for (final temper in AiTemper.values) {
      final session = await fresh();
      session.editDraft(HouseRules.official.copyWith(aiTemper: temper));
      await session.dealMeIn();
      expect(session.match!.players.map((p) => p.isAi).toList(), [false, true]);
      expect(session.ai.temper, temper);
      session.skipCoach();
      await session.roll();
      expect(session.match!.phase, isNot(TurnPhase.awaitingRoll));
    }
  });

  testWidgets('live smoke: 2 / 4 / 8 mixed + Help/coach', (tester) async {
    phoneView(tester);
    final mixes = <(HouseRules, int, int)>[
      (HouseRules.official, 1, 1),
      (
        HouseRules.official.copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: 4,
          aiSeats: const [2, 3],
        ),
        2,
        2,
      ),
      (
        HouseRules.official.copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: 8,
          aiSeats: const [4, 5, 6, 7],
        ),
        4,
        4,
      ),
    ];
    for (final (rules, humans, ai) in mixes) {
      final session = await fresh();
      session.draft = rules;
      session.match = FarkleMatch.newGame(
        session.draft,
        rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
      );
      session.surface = AppSurface.play;
      session.maybeStartCoach();
      await smokePlay(
        tester,
        session,
        seats: humans + ai,
        humans: humans,
        ai: ai,
      );
    }
  });

  testWidgets('house pad offers All human and Fill rest with Lamp', (
    tester,
  ) async {
    phoneView(tester);
    final session = await fresh();
    session.surface = AppSurface.rules;
    await tester.pumpWidget(rules(session));
    await tester.pump();
    expect(find.text('You + Lamp'), findsOneWidget);
    expect(find.byKey(const Key('rule-chair-mix')), findsOneWidget);
    expect(find.byKey(const Key('rule-ai-temper')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('rule-all-human')));
    await tester.tap(find.byKey(const Key('rule-all-human')));
    await tester.pump();
    expect(session.draft.lampCount, 0);

    for (var seats = 3; seats <= 8; seats++) {
      await tester.ensureVisible(find.byKey(const Key('rule-players')));
      await tester.tap(find.byKey(const Key('rule-players')));
      await tester.pump();
      expect(session.draft.mode, PlayMode.passAndPlay);
      expect(session.draft.seatCount, seats);
    }

    await tester.ensureVisible(find.byKey(const Key('rule-fill-lamp')));
    await tester.tap(find.byKey(const Key('rule-fill-lamp')));
    await tester.pump();
    expect(session.draft.seatCount, 8);
    expect(session.draft.resolvedAiSeats, [1, 2, 3, 4, 5, 6, 7]);
    expect(find.text('8 · fill Lamp'), findsOneWidget);
    expect(find.byKey(const Key('rule-ai-temper')), findsOneWidget);
  });
}
