import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/audio/table_audio.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/engine/run_rules.dart';
import 'package:lamp_table/engine/scorecard.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TableSession session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  });

  test(
    'house-rule knobs apply to the dealt match until the first die hits',
    () async {
      await session.dealMeIn();
      expect(session.match!.rules.onTheBoard, 500);
      expect(session.match!.rulesLocked, isFalse);

      session.applyPreset(RulesPreset.kids);
      expect(session.draft.playTo, 5000);
      expect(session.match!.rules.playTo, 5000);
      expect(session.match!.rules.onTheBoard, 0);
      expect(session.match!.players.first.onBoard, isTrue);
      expect(session.match!.rulesLocked, isFalse);
    },
  );

  test(
    'house rules lock on the first roll and ignore later pad edits',
    () async {
      session.match = FarkleMatch.newGame(
        HouseRules.official,
        rng: ScriptedDiceRng([1, 2, 3, 4, 5, 6]),
      );
      session.draft = HouseRules.official;
      session.surface = AppSurface.play;

      await session.roll();
      expect(session.match!.rulesLocked, isTrue);
      expect(session.match!.rules.playTo, 10000);

      session.applyPreset(RulesPreset.kids);
      session.editDraft(HouseRules.kids);
      expect(session.match!.rules.playTo, 10000);
      expect(session.match!.rules.onTheBoard, 500);
      expect(session.draft.playTo, 10000);
    },
  );

  test('dealMeIn starts fresh instead of resuming a locked match', () async {
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    session.match!.roll();
    expect(session.match!.rulesLocked, isTrue);
    final locked = session.match;
    await session.dealMeIn();
    expect(identical(session.match, locked), isFalse);
    expect(session.match!.rulesLocked, isFalse);
    expect(session.match!.players.every((p) => p.score == 0), isTrue);
  });

  test('seating change before the first roll rebuilds the chairs', () async {
    await session.dealMeIn();
    expect(session.match!.players.map((p) => p.name).toList(), ['You', 'Lamp']);
    session.editDraft(
      session.draft.copyWith(mode: PlayMode.passAndPlay, humanCount: 3),
    );
    expect(session.match!.players.map((p) => p.name).toList(), [
      'You',
      'Alex',
      'Sam',
    ]);
    expect(session.match!.players.every((p) => !p.isAi), isTrue);
    session.editDraft(session.draft.withFillRestLamp());
    expect(session.match!.players.map((p) => p.isAi).toList(), [
      false,
      true,
      true,
    ]);
    expect(session.match!.players.map((p) => p.name).toList(), [
      'You',
      'Lamp 1',
      'Lamp 2',
    ]);
  });

  test('mixed chairs persist on last pad and hydrate', () async {
    session.editDraft(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 4,
        aiSeats: const [2, 3],
        aiTemper: AiTemper.cozy,
      ),
    );
    await session.dealMeIn();
    expect(session.match!.players.where((p) => p.isAi).length, 2);
    expect((await session.store.loadLastRules())!.resolvedAiSeats, [2, 3]);

    final cold = TableSession(session.store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await cold.hydrate();
    expect(cold.draft.seatCount, 4);
    expect(cold.draft.resolvedAiSeats, [2, 3]);
    expect(cold.draft.aiTemper, AiTemper.cozy);
    expect(cold.draft.tableHumans, 2);
  });

  test('session leftover toss Farkles and ROLL stays dead', () async {
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 5, 1, 2, 3, 6, 4, 6, 4]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    final match = session.match!;
    expect(match.phase, TurnPhase.selecting);
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) {
        await session.toggleDie(die.id);
      }
    }
    expect(match.pendingTurnTotal, 250);
    await session.roll();
    expect(match.phase, TurnPhase.farkled);
    expect(match.canRoll, isFalse);
    await session.roll();
    expect(match.phase, TurnPhase.farkled);
    expect(match.currentPlayer, 0);
  });

  test(
    'pass-and-play bank goes to the handoff beat, not the next roll',
    () async {
      session.draft = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
      );
      session.match = FarkleMatch.newGame(
        session.draft,
        rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
      );
      session.surface = AppSurface.play;
      await session.roll();
      final match = session.match!;
      for (final die in match.liveDice) {
        if (die.face == 1 || die.face == 5) {
          await session.toggleDie(die.id);
        }
      }
      await session.bank();
      expect(match.phase, TurnPhase.handingOff);
      expect(match.actor.name, 'Alex');
      expect(match.canRoll, isFalse);
      await session.acknowledgeHandoff();
      expect(match.phase, TurnPhase.awaitingRoll);
    },
  );

  test('park from leave confirm keeps the match on the tray', () async {
    await session.dealMeIn();
    session.askToLeaveTable();
    expect(session.leavingConfirm, isTrue);
    session.putTheTrayDown();
    expect(session.leavingConfirm, isFalse);
    expect(session.match, isNotNull);
    expect(session.surface, AppSurface.room);
  });

  test('leave before the first roll asks to confirm, then saves', () async {
    await session.dealMeIn();
    expect(session.matchInProgress, isFalse);
    expect(session.match, isNotNull);
    expect(session.match!.isOver, isFalse);
    session.askToLeaveTable();
    expect(session.leavingConfirm, isTrue);
    expect(session.match, isNotNull);
    session.cancelLeave();
    expect(session.leavingConfirm, isFalse);
    expect(session.match, isNotNull);
    session.askToLeaveTable();
    await session.confirmLeave();
    expect(session.match, isNull);
    expect(session.surface, AppSurface.room);
  });

  test('leave after a roll asks to confirm, then saves', () async {
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 5, 6]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    expect(session.matchInProgress, isTrue);
    session.askToLeaveTable();
    expect(session.leavingConfirm, isTrue);
    expect(session.match, isNotNull);
    session.cancelLeave();
    expect(session.leavingConfirm, isFalse);
    expect(session.match, isNotNull);
    session.askToLeaveTable();
    await session.confirmLeave();
    expect(session.match, isNull);
    expect(session.surface, AppSurface.room);
  });

  test(
    'eight-seat pass-and-play rebuilds chairs before the first roll',
    () async {
      await session.dealMeIn();
      session.editDraft(
        session.draft.copyWith(mode: PlayMode.passAndPlay, humanCount: 8),
      );
      expect(session.match!.players.map((p) => p.name).toList(), [
        ...HouseRules.passSeatNames,
      ]);
      expect(session.match!.players.every((p) => !p.isAi), isTrue);
    },
  );

  test('Our house preset applies opening 0 when none is saved', () async {
    await session.dealMeIn();
    expect(session.match!.rules.onTheBoard, 500);
    session.applyPreset(RulesPreset.ourHouse);
    expect(session.draft.onTheBoard, 0);
    expect(session.match!.rules.onTheBoard, 0);
    expect(session.match!.players.first.onBoard, isTrue);
    expect(session.preset, RulesPreset.ourHouse);
  });

  test('Kids opening 0 lets a 350 hold bank', () async {
    session.draft = HouseRules.kids;
    session.match = FarkleMatch.newGame(
      HouseRules.kids,
      rng: ScriptedDiceRng([3, 3, 3, 5, 2, 4]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    final match = session.match!;
    for (final die in match.liveDice) {
      if (die.face == 3 || die.face == 5) {
        await session.toggleDie(die.id);
      }
    }
    expect(match.pendingTurnTotal, 350);
    expect(match.canBank, isTrue);
    await session.bank();
    expect(match.players.first.score, 350);
  });

  test('finished match records a win and survives a cold hydrate', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final live = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await live.hydrate();
    await live.sitDown();
    await live.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    live.draft = HouseRules.official;
    live.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 1, 1, 1]),
    );
    live.match!.players.first.score = 9000;
    live.match!.players.first.onBoard = true;
    live.surface = AppSurface.play;
    await live.store.saveEnvelope(live.envelope!);
    await live.roll();
    final match = live.match!;
    for (final die in match.liveDice) {
      await live.toggleDie(die.id);
    }
    await live.bank();
    expect(match.isOver, isTrue);
    expect(live.youWins, 1);
    expect(live.youHighScore, 13000);
    expect(live.ledger.results, isNotEmpty);

    final cold = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await cold.hydrate();
    expect(cold.match, isNotNull);
    expect(cold.match!.isOver, isTrue);
    expect(cold.surface, AppSurface.play);
    expect(cold.youWins, 1);
    expect(cold.youHighScore, 13000);
    expect(cold.ledger.results.single.winnerName, 'Blair');

    await cold.dealMeIn();
    expect(cold.match!.isOver, isFalse);
    expect(cold.youWins, 1);
  });

  test('in-progress hydrate lands on the felt, not the room', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final live = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await live.hydrate();
    await live.sitDown();
    await live.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    live.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 5, 6]),
    );
    await live.roll();
    await live.store.saveEnvelope(live.envelope!);

    final cold = TableSession(store);
    await cold.hydrate();
    expect(cold.match, isNotNull);
    expect(cold.match!.isOver, isFalse);
    expect(cold.match!.rulesLocked, isTrue);
    expect(cold.surface, AppSurface.play);
  });

  test('Lamp mood persists in Our house and last pad', () async {
    session.editDraft(HouseRules.official.copyWith(aiTemper: AiTemper.sharp));
    expect(session.draft.aiTemper, AiTemper.sharp);
    session.applyPreset(RulesPreset.kids);
    expect(session.draft.playTo, 5000);
    expect(session.draft.aiTemper, AiTemper.sharp);
    expect(session.store.loadAiTemper(), AiTemper.sharp);

    final cold = TableSession(session.store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await cold.hydrate();
    expect(cold.draft.aiTemper, AiTemper.sharp);
    expect(cold.draft.playTo, 5000);
  });

  test('goBack closes Help then the sit-down coach', () async {
    session.surface = AppSurface.play;
    session.openHelp();
    expect(session.helpOpen, isTrue);
    session.goBack();
    expect(session.helpOpen, isFalse);
    session.startCoach();
    expect(session.coachOpen, isTrue);
    session.goBack();
    expect(session.coachOpen, isFalse);
    expect(session.surface, AppSurface.play);
  });

  test('typing Lamp on a chair seats her — no fake human Hand-to', () async {
    session.setRunTable(true);
    session.setSetupCount(4);
    session.editDraft(session.draft.withAllHuman());
    expect(session.draft.seatIsAi(2), isFalse);
    session.setSeatName(2, 'Lamp');
    expect(session.draft.seatIsAi(2), isTrue);
    expect(session.draft.playerNames[2].toLowerCase(), contains('lamp'));
    session.setSeatName(3, 'the lamp');
    expect(session.draft.seatIsAi(3), isTrue);
    session.setSeatName(1, 'Blair');
    expect(session.draft.seatIsAi(1), isFalse);
    expect(session.draft.playerNames[1], 'Blair');
  });

  test(
    'cold hydrate of a live Run still greets if the coach was never dismissed',
    () async {
      await session.hydrate();
      await session.sitDown();
      await session.saveProfile(
        const SeatProfile(displayName: 'Blair', chipIndex: 2),
      );
      session.setRunTable(true);
      session.setSetupCount(2);
      await session.dealMeIn();
      expect(session.coachOpen, isTrue);
      session.skipCoach();
      expect(session.runCoachSeen, isFalse);

      final cold = TableSession(session.store)
        ..thinkPause = Duration.zero
        ..tossPause = Duration.zero;
      await cold.hydrate();
      expect(cold.run, isNotNull);
      expect(cold.surface, AppSurface.play);
      expect(cold.coachOpen, isTrue);
      expect(cold.runCoachSeen, isFalse);
    },
  );

  test('Run deals every Official seat shape from the tray', () async {
    const rows = <(int, RunShape, int, int, List<int>)>[
      (2, RunShape.solo, 7, 2, [0, 1]),
      (3, RunShape.solo, 6, 3, [0, 1, 2]),
      (4, RunShape.pairs, 6, 2, [0, 1, 0, 1]),
      (5, RunShape.solo, 5, 5, [0, 1, 2, 3, 4]),
      (6, RunShape.pairs, 5, 3, [0, 1, 2, 0, 1, 2]),
      (6, RunShape.fours, 5, 2, [0, 1, 0, 1, 0, 1]),
      (7, RunShape.solo, 5, 7, [0, 1, 2, 3, 4, 5, 6]),
      (8, RunShape.pairs, 4, 4, [0, 1, 2, 3, 0, 1, 2, 3]),
      (8, RunShape.fours, 4, 2, [0, 1, 0, 1, 0, 1, 0, 1]),
    ];
    for (final row in rows) {
      final (seats, shape, hand, teams, map) = row;
      session.setRunTable(true);
      session.setSetupCount(seats);
      session.setRunShape(shape);
      await session.dealMeIn();
      final match = session.run!;
      expect(session.match, isNull, reason: '$seats $shape stays off Farkle');
      expect(match.players.length, seats, reason: '$seats $shape');
      expect(match.players.every((p) => p.hand.length == hand), isTrue);
      expect(match.rules.teamCount, teams);
      expect(match.players.map((p) => p.teamId), map);
      expect(match.currentPlayer, 0);
      await session.clearTable();
    }
  });

  test('eight-chair 4v4 survives a cold hydrate', () async {
    session.setRunTable(true);
    session.setSetupCount(8);
    session.setRunShape(RunShape.fours);
    await session.dealMeIn();
    expect(session.run!.rules.shape, RunShape.fours);

    final cold = TableSession(session.store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await cold.hydrate();
    expect(cold.run, isNotNull);
    expect(cold.run!.rules.shape, RunShape.fours);
    expect(cold.run!.rules.teamCount, 2);
    expect(cold.draft.runShape, 'fours');
    expect(cold.match, isNull);
  });

  test('You vs Lamp Run: Lamp plays herself, no Hand to', () async {
    session.setRunTable(true);
    session.setSetupCount(2);
    session.toggleSetupLamp(1);
    await session.dealMeIn();
    final board = session.run!;
    expect(board.players[0].isAi, isFalse);
    expect(board.players[1].isAi, isTrue);
    expect(board.players[1].name, 'Lamp');
    final card = board.actor.hand.firstWhere(
      (c) =>
          board.legalPlaces(c).isNotEmpty || board.legalRemoves(c).isNotEmpty,
    );
    final at = board.legalPlaces(card).isNotEmpty
        ? board.legalPlaces(card).first
        : board.legalRemoves(card).first;
    await session.playRunCard(card, at);
    expect(session.run!.phase, isNot(RunPhase.handingOff));
    expect(session.run!.isOver || session.run!.actor.id == 'p0', isTrue);
    expect(session.aiBusy, isFalse);
  });

  test(
    'mixed 2v2 Run: fill rest with Lamp, human turn does not hang',
    () async {
      session.setRunTable(true);
      session.setSetupCount(4);
      session.setRunShape(RunShape.pairs);
      session.editDraft(session.draft.withFillRestLamp());
      await session.dealMeIn();
      final board = session.run!;
      expect(board.players.where((p) => p.isAi).length, 3);
      expect(board.players[0].isAi, isFalse);
      expect(board.needsHandoff, isFalse);
      final card = board.actor.hand.firstWhere(
        (c) =>
            board.legalPlaces(c).isNotEmpty || board.legalRemoves(c).isNotEmpty,
      );
      final at = board.legalPlaces(card).isNotEmpty
          ? board.legalPlaces(card).first
          : board.legalRemoves(card).first;
      await session.playRunCard(card, at);
      expect(session.run!.phase, isNot(RunPhase.handingOff));
      expect(session.aiBusy, isFalse);
      expect(session.run!.isOver || session.run!.actor.id == 'p0', isTrue);
    },
  );

  test(
    'Run layout picker deals Official / shuffle / presets; locks on play',
    () async {
      session.setRunTable(true);
      session.setSetupCount(2);
      expect(session.draftRunLayout, RunLayout.official);
      expect(session.runPreset, RulesPreset.official);

      session.setRunLayout(RunLayout.shuffle);
      await session.dealMeIn();
      expect(session.run!.board.layout, RunLayout.shuffle);
      expect(session.run!.board.isLegal, isTrue);
      expect(session.run!.board.codes, isNot(OfficialBoard.codes));
      expect(session.runLayoutLocked, isFalse);
      expect(session.rulesAreLocked, isTrue);

      session.setRunLayout(RunLayout.mirror);
      expect(session.run!.board.layout, RunLayout.mirror);
      expect(session.run!.board.codes, RunBoard.mirror.codes);

      session.applyRunNight(RulesPreset.kids);
      expect(session.draftRunLayout, RunLayout.lantern);
      expect(session.run!.board.codes, RunBoard.lantern.codes);

      session.applyRunNight(RulesPreset.official);
      expect(session.run!.board.codes, OfficialBoard.codes);

      final card = session.run!.actor.hand.firstWhere(
        (c) => session.run!.legalPlaces(c).isNotEmpty,
      );
      await session.playRunCard(card, session.run!.legalPlaces(card).first);
      expect(session.runLayoutLocked, isTrue);
      session.setRunLayout(RunLayout.rotate);
      expect(session.run!.board.codes, OfficialBoard.codes);
    },
  );

  test('Our house remembers a kept Run picture', () async {
    session.setRunTable(true);
    session.setSetupCount(2);
    session.setRunLayout(RunLayout.lantern);
    await session.dealMeIn();
    session.keepRunPicture();
    expect(session.draftRunLayout, RunLayout.custom);
    expect(session.hasSavedRunPicture, isTrue);
    expect(session.ourHouse?.runLayout, 'custom');
    await session.clearTable();
    session.setRunTable(true);
    session.applyRunNight(RulesPreset.ourHouse);
    await session.dealMeIn();
    expect(session.run!.board.layout, RunLayout.custom);
    expect(session.run!.board.codes, RunBoard.lantern.codes);
  });

  test('Run play cues card+chip, lock, lift, dead trade, and win', () async {
    TableAudio.instance.debugCues.clear();

    final placeCard = OfficialBoard.at(5, 5).card!;
    session.run = RunMatch.scripted(
      rules: RunRules.official2,
      players: [
        RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [placeCard]),
        RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
      ],
    );
    await session.playRunCard(placeCard, const BoardCoord(5, 5));
    expect(TableAudio.instance.debugCues, [
      TableSfx.cardPlay,
      TableSfx.chipPlace,
    ]);

    TableAudio.instance.debugCues.clear();
    final occ = List<int?>.filled(100, null);
    occ[const BoardCoord(0, 1).index] = 0;
    occ[const BoardCoord(0, 2).index] = 0;
    occ[const BoardCoord(0, 3).index] = 0;
    final lockCard = OfficialBoard.at(0, 4).card!;
    session.run = RunMatch.scripted(
      rules: RunRules.official2,
      players: [
        RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [lockCard]),
        RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
      ],
      occupancy: occ,
    );
    await session.playRunCard(lockCard, const BoardCoord(0, 4));
    expect(TableAudio.instance.debugCues, [TableSfx.runLock]);

    TableAudio.instance.debugCues.clear();
    final liftOcc = List<int?>.filled(100, null);
    liftOcc[const BoardCoord(1, 1).index] = 1;
    const jack = RunCard(RunSuit.spades, RunRank.jack);
    session.run = RunMatch.scripted(
      rules: RunRules.official2,
      players: [
        RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [jack]),
        RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
      ],
      occupancy: liftOcc,
    );
    await session.playRunCard(jack, const BoardCoord(1, 1));
    expect(TableAudio.instance.debugCues, [TableSfx.chipLift]);

    TableAudio.instance.debugCues.clear();
    final deadOcc = List<int?>.filled(100, null);
    for (final at in OfficialBoard.squaresFor(
      const RunCard(RunSuit.clubs, RunRank.two),
    )) {
      deadOcc[at.index] = 1;
    }
    session.run = RunMatch.scripted(
      rules: RunRules.official2,
      players: [
        RunPlayer(
          id: 'p0',
          name: 'You',
          teamId: 0,
          hand: [const RunCard(RunSuit.clubs, RunRank.two)],
        ),
        RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
      ],
      occupancy: deadOcc,
      deck: [const RunCard(RunSuit.diamonds, RunRank.ace)],
    );
    await session.exchangeRunDead(const RunCard(RunSuit.clubs, RunRank.two));
    expect(TableAudio.instance.debugCues, [TableSfx.deadTrade]);

    TableAudio.instance.debugCues.clear();
    session.run = RunMatch.scripted(
      rules: RunRules.official2,
      players: [
        RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [placeCard]),
        RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
      ],
      runs: [
        const RunLine(
          teamId: 0,
          cells: [
            BoardCoord(5, 1),
            BoardCoord(5, 2),
            BoardCoord(5, 3),
            BoardCoord(5, 4),
            BoardCoord(5, 5),
          ],
        ),
      ],
    );
    // Second run on another line closes 1v1.
    final winOcc = List<int?>.filled(100, null);
    winOcc[const BoardCoord(0, 1).index] = 0;
    winOcc[const BoardCoord(0, 2).index] = 0;
    winOcc[const BoardCoord(0, 3).index] = 0;
    final winCard = OfficialBoard.at(0, 4).card!;
    session.run = RunMatch.scripted(
      rules: RunRules.official2,
      players: [
        RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [winCard]),
        RunPlayer(id: 'p1', name: 'Alex', teamId: 1, hand: const []),
      ],
      occupancy: winOcc,
      runs: [
        const RunLine(
          teamId: 0,
          cells: [
            BoardCoord(5, 1),
            BoardCoord(5, 2),
            BoardCoord(5, 3),
            BoardCoord(5, 4),
            BoardCoord(5, 5),
          ],
        ),
      ],
    );
    await session.playRunCard(winCard, const BoardCoord(0, 4));
    expect(session.run!.isOver, isTrue);
    expect(TableAudio.instance.debugCues, [TableSfx.win]);
  });

  test('goBack closes the score pad before leaving the table', () async {
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 5, 6]),
    );
    session.surface = AppSurface.play;
    session.openScorePad();
    expect(session.scorePadOpen, isTrue);
    session.goBack();
    expect(session.scorePadOpen, isFalse);
    expect(session.surface, AppSurface.play);
    expect(session.match, isNotNull);
  });

  test('Lamp Farkle stays on the miss until a human taps through', () async {
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([2, 3, 4, 6, 2, 3]),
    );
    session.match!.currentPlayer = 1;
    session.surface = AppSurface.play;
    expect(session.match!.actor.isAi, isTrue);
    await session.driveAiSeat();
    expect(session.match!.phase, TurnPhase.farkled);
    expect(session.match!.currentPlayer, 1);
    expect(session.match!.actor.name, 'Lamp');
    expect(session.match!.actor.farklesThisGame, 1);
    expect(session.aiBusy, isFalse);

    await session.acknowledgeFarkle();
    expect(session.match!.phase, TurnPhase.awaitingRoll);
    expect(session.match!.currentPlayer, 0);
    expect(session.match!.actor.isAi, isFalse);
  });

  test(
    'mixed table: Lamp Farkle names the next chair, then You can pour',
    () async {
      session.draft = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 3,
        aiSeats: const [2],
      );
      session.match = FarkleMatch.newGame(
        session.draft,
        rng: ScriptedDiceRng([2, 3, 4, 6, 2, 4]),
      );
      session.match!.currentPlayer = 2;
      session.surface = AppSurface.play;
      expect(session.match!.actor.isAi, isTrue);
      await session.driveAiSeat();
      expect(session.match!.phase, TurnPhase.farkled);
      expect(session.match!.currentPlayer, 2);
      expect(session.handoffPrompt, contains('Hand to'));

      await session.acknowledgeFarkle();
      expect(session.match!.phase, TurnPhase.awaitingRoll);
      expect(session.match!.currentPlayer, 0);
      expect(session.match!.canRoll, isTrue);
    },
  );

  test('sitDown from the Run box opens Run count after a named seat', () async {
    await session.hydrate();
    await session.sitDown(runBox: true);
    expect(session.surface, AppSurface.profile);
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    expect(session.surface, AppSurface.setup);
    expect(session.draft.runTable, isTrue);
  });

  test(
    'sitDown from the scorecard pad opens scorecard count after a named seat',
    () async {
      await session.hydrate();
      await session.sitDown(scorecardPad: true);
      expect(session.surface, AppSurface.profile);
      await session.saveProfile(
        const SeatProfile(displayName: 'Blair', chipIndex: 2),
      );
      expect(session.surface, AppSurface.setup);
      expect(session.draft.scorecardOnly, isTrue);
      expect(session.draft.runTable, isFalse);
    },
  );

  test('openScorecardSetup resumes a parked pad', () async {
    session.scorecard = ScorecardMatch.newGame(HouseRules.official);
    session.surface = AppSurface.room;
    session.openScorecardSetup();
    expect(session.surface, AppSurface.play);
    expect(session.scorecard, isNotNull);
  });

  test('pass-and-play opening bank remarks on the felt', () async {
    session.draft = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 2,
    );
    session.match = FarkleMatch.newGame(
      session.draft,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    for (final die in session.match!.liveDice) {
      if (die.face == 1 || die.face == 5) {
        await session.toggleDie(die.id);
      }
    }
    await session.bank();
    expect(session.feltNote, contains('on the board'));
    expect(session.railTalkLine, contains('on the board'));
    expect(session.feltNote, isNot(contains('Sequence')));
  });

  test('six-die Farkle and Lamp miss both write a felt line', () async {
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([2, 3, 4, 6, 2, 3]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    expect(session.match!.sixDieFarkle, isTrue);
    expect(session.feltNote, contains('Six-die Farkle'));

    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([2, 3, 4, 6, 2, 4]),
    );
    session.match!.currentPlayer = 1;
    session.surface = AppSurface.play;
    await session.driveAiSeat();
    expect(session.match!.phase, TurnPhase.farkled);
    expect(session.feltNote, contains('Lamp'));
    expect(session.feltNote!.toLowerCase(), contains('farkle'));
  });

  test('closed pad night note names winner, chase, bank, and Farkles', () {
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.passAndPlay, humanCount: 3),
    );
    match.players[0].score = 11000;
    match.players[0].onBoard = true;
    match.players[0].bestBankThisGame = 2000;
    match.players[1].score = 9000;
    match.players[1].onBoard = true;
    match.players[1].farklesThisGame = 5;
    match.players[2].score = 400;
    match.winnerId = match.players[0].id;
    match.winnerIds = [match.players[0].id];
    match.phase = TurnPhase.gameOver;
    session.match = match;
    expect(session.nightNote, contains('take the pad'));
    expect(session.nightNote, contains('closest'));
    expect(session.nightNote, contains('biggest bank'));
    expect(session.nightNote, contains('most Farkles'));
  });

  test('sitDown from kids Go Fish deals the pond after a named seat', () async {
    await session.hydrate();
    await session.sitDown(goFish: true);
    expect(session.surface, AppSurface.profile);
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    expect(session.surface, AppSurface.play);
    expect(session.fish, isNotNull);
    expect(session.fish!.seatCount, 2);
    expect(session.fish!.seats.first.name, 'Blair');
    expect(session.gameId, 'go-fish');
  });

  test('openGoFish resumes a parked pond', () async {
    await session.openGoFish();
    expect(session.fish, isNotNull);
    final first = session.fish!.seats.first.hand.map((c) => c.code).toList();
    session.putTheTrayDown();
    expect(session.surface, AppSurface.room);
    expect(session.matchInProgress, isTrue);
    await session.openGoFish();
    expect(session.surface, AppSurface.play);
    expect(session.fish!.seats.first.hand.map((c) => c.code), first);
  });

  test('parked Go Fish hydrates back onto the felt', () async {
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    await session.openGoFish(seats: 3);
    expect(session.fish!.seatCount, 3);
    session.putTheTrayDown();
    final cold = TableSession(session.store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await cold.hydrate();
    expect(cold.fish, isNotNull);
    expect(cold.fish!.seatCount, 3);
    expect(cold.surface, AppSurface.play);
  });

  test('ask from the session hands the phone after a miss', () async {
    session.fish = FishMatch.testDeal(
      names: const ['Blair', 'Alex'],
      hands: [
        [const FishCard(4, 0)],
        [const FishCard(5, 0)],
      ],
      stock: const [FishCard(6, 0)],
    );
    session.surface = AppSurface.play;
    await session.askFish(1, 4);
    expect(session.fish!.phase, FishPhase.handingOff);
    await session.acknowledgeHandoff();
    expect(session.fish!.actor, 1);
  });
}
