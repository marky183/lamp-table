import 'package:flutter/material.dart';

import '../../engine/match.dart';
import '../../engine/score_copy.dart';
import '../../audio/table_audio.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../coach/sit_down_coach.dart';
import '../help/help_sheet.dart';
import '../widgets/dice_sprites.dart';
import '../widgets/physics_dice.dart';
import '../widgets/plaques.dart';
import '../widgets/shake_listener.dart';
import '../settings/table_settings.dart';
import '../widgets/table_stage.dart';
import 'kept_dice.dart';
import 'score_pad.dart';
import 'table_talk_pad.dart';

class FarklePage extends StatelessWidget {
  const FarklePage({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final match = session.match;
    if (match == null) return const SizedBox.shrink();
    session.tossPauseOverride = MediaQuery.disableAnimationsOf(context)
        ? const Duration(milliseconds: 360)
        : null;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final landscape = size.width > size.height;
    final phone = !landscape && size.shortestSide < 600;
    final canAct = session.canHumanAct;
    final actionH = phone ? 88.0 : 72.0;

    final table = TableStage(
      round: !landscape,
      topHeavy: !landscape,
      compact: phone,
      crownLeft: landscape
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WayfindPlaque(
                  key: session.scorePadOpen || session.talkPadOpen
                      ? const Key('back-table')
                      : const Key('leave-table'),
                  label: session.scorePadOpen || session.talkPadOpen
                      ? 'BACK'
                      : 'LEAVE',
                  mark: session.scorePadOpen || session.talkPadOpen
                      ? RailMark.back
                      : RailMark.leave,
                  onTap: session.goBack,
                ),
                const SizedBox(width: 8),
                WayfindPlaque(
                  key: const Key('new-game'),
                  label: 'NEW',
                  mark: RailMark.back,
                  compact: true,
                  showMark: false,
                  onTap: session.askNewGame,
                ),
              ],
            )
          : null,
      crownRight: landscape
          ? Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TableChrome(session: session),
                const SizedBox(width: 8),
                if (session.tableTalkEnabled) ...[
                  WayfindPlaque(
                    key: const Key('talk-plaque'),
                    label: 'TALK',
                    mark: RailMark.talk,
                    onTap: session.openTalkPad,
                  ),
                  const SizedBox(width: 8),
                ],
                if (!session.diceInFlight) ...[
                  WayfindPlaque(
                    key: const Key('help-plaque'),
                    label: 'HELP',
                    mark: RailMark.help,
                    compact: true,
                    onTap: session.openHelp,
                  ),
                  const SizedBox(width: 8),
                ],
                WayfindPlaque(
                  key: const Key('score-plaque'),
                  label: 'SCORE',
                  mark: RailMark.score,
                  compact: true,
                  onTap: session.openScorePad,
                ),
              ],
            )
          : null,
      foot: Row(
        children: [
          Expanded(
            child: BankPlaque(
              key: const Key('bank-plaque'),
              label: 'BANK',
              amount: match.canBank
                  ? ScoreCopy.comma(match.pendingTurnTotal)
                  : null,
              enabled: match.canBank && canAct,
              height: actionH,
              onTap: session.bank,
            ),
          ),
          SizedBox(width: phone ? 10 : 14),
          Expanded(
            child: RollPlaque(
              key: const Key('roll-plaque'),
              label: session.aiBusy ? 'LAMP' : match.rollLabel,
              enabled: match.canRoll && canAct,
              height: actionH,
              onTap: session.roll,
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          _RaceAndStands(session: session, match: match, phone: phone),
          Expanded(
            child: DicePourTable(
              dice: match.dice.any((d) => d.face != null)
                  ? match.dice
                  : const [],
              inFlight: session.diceInFlight,
              epoch: session.rollEpoch,
              enabled: canAct && match.phase == TurnPhase.selecting,
              hintIds: match.scoringLiveIds,
              badIds: match.problemHoldIds,
              asideIds: keptDieIds(match),
              onTapDie: session.toggleDie,
              cupSize: landscape ? 104 : (phone ? 78 : 92),
              tray: const WalnutTrayRing(child: SizedBox.expand()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4, top: 2),
            child: FeltSlip(
              key: const Key('hold-slip'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Text(
                session.diceInFlight ? 'Dice in the air' : match.holdCaption,
                key: const Key('hold-caption'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: NightPalette.ivoryOnWalnut(size: 12, letterSpacing: 0.3),
              ),
            ),
          ),
          _BankSlide(
            banked: match.phase == TurnPhase.handingOff,
            child: KeptDiceRow(
              match: match,
              canReturn: canAct && match.phase == TurnPhase.selecting,
              onReturn: session.toggleDie,
              compact: phone,
              dense: match.players.length >= 5,
            ),
          ),
        ],
      ),
    );

    return DiceSpriteWarmup(
      child: ShakeListener(
        enabled: match.canRoll && canAct && match.phase != TurnPhase.handingOff,
        onShake: session.roll,
        child: RoomAtmosphere(
          landscape: landscape,
          dim: session.lampDim,
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: size.height * (landscape ? 0.04 : 0.06),
                  width: landscape ? size.width * 0.36 : size.width * 0.42,
                  height: landscape ? size.height * 0.28 : size.height * 0.16,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: session.toggleNeedle,
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      landscape ? 6 : 8,
                      phone ? 4 : (landscape ? 4 : 8),
                      landscape ? 6 : 8,
                      (phone
                          ? (pad.bottom < 16 ? 16.0 : pad.bottom) + 10
                          : (pad.bottom < 8 ? 8.0 : pad.bottom) + 8),
                    ),
                    child: table,
                  ),
                ),
                if (session.scorePadOpen)
                  Positioned.fill(child: ScorePadSheet(session: session)),
                if (match.phase == TurnPhase.handingOff && !session.onlineAsync)
                  Positioned.fill(
                    child: _HandoffBeat(
                      name: session.labelFor(match.actor),
                      onTap: session.acknowledgeHandoff,
                      pads: match.players.length >= 5
                          ? _RaceAndStands(
                              session: session,
                              match: match,
                              phone: phone,
                              onCurtain: true,
                            )
                          : null,
                    ),
                  ),
                if (session.waitingForOtherChair &&
                    match.phase != TurnPhase.gameOver &&
                    !session.diceInFlight)
                  Positioned.fill(
                    child: _EmptyChair(
                      session: session,
                      name: session.labelFor(match.actor),
                      empty:
                          session.friendTable?.claimForPlayer(match.actor.id) ==
                          null,
                      code: session.friendTable?.code ?? '',
                    ),
                  ),
                if (match.phase == TurnPhase.gameOver)
                  Positioned.fill(
                    child: _GameOver(session: session, match: match),
                  ),
                if (match.phase == TurnPhase.farkled && !session.diceInFlight)
                  Positioned.fill(
                    child: match.actor.isAi
                        ? _AiFarkleBeat(
                            session: session,
                            match: match,
                            pads: match.players.length >= 5
                                ? _RaceAndStands(
                                    session: session,
                                    match: match,
                                    phone: phone,
                                    onCurtain: true,
                                  )
                                : null,
                          )
                        : _CardOverlay(
                            title: match.sixDieFarkle
                                ? 'Six-die Farkle'
                                : 'Farkle',
                            body: match.sixDieFarkle
                                ? 'A six-die Farkle — the rarest of all Farkles!'
                                : (match.farkleNote ?? 'The turn is gone.'),
                            action: session.handoffPrompt,
                            onTap: session.acknowledgeFarkle,
                            useHandOff: true,
                            extra:
                                session.tableTalkEnabled &&
                                    session.canReactAtTable
                                ? GoldPill(
                                    key: const Key('farkle-talk'),
                                    label: 'Say something',
                                    selected: false,
                                    onTap: session.openTalkPad,
                                  )
                                : null,
                          ),
                  ),
                if (session.isOnlineMatch &&
                    session.airplaneMode &&
                    !session.waitingForOtherChair)
                  Positioned.fill(
                    child: _CardOverlay(
                      title: 'No connection',
                      body: 'Friend async is paused. You vs Lamp and pass-and-play still work from the tray.',
                      action: 'Put the tray down',
                      onTap: session.putTheTrayDown,
                    ),
                  ),
                if (session.talkPadOpen)
                  Positioned.fill(child: TableTalkSheet(session: session)),
                if (!landscape)
                  Positioned(
                    left: landscape ? 16 : 8,
                    top: pad.top + (landscape ? 4 : 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WayfindPlaque(
                          key: session.scorePadOpen || session.talkPadOpen
                              ? const Key('back-table')
                              : const Key('leave-table'),
                          label: session.scorePadOpen || session.talkPadOpen
                              ? 'BACK'
                              : 'LEAVE',
                          mark: session.scorePadOpen || session.talkPadOpen
                              ? RailMark.back
                              : RailMark.leave,
                          compact: true,
                          onTap: session.goBack,
                        ),
                        if (!session.scorePadOpen && !session.talkPadOpen) ...[
                          const SizedBox(width: 6),
                          WayfindPlaque(
                            key: const Key('new-game'),
                            label: 'NEW',
                            mark: RailMark.back,
                            compact: true,
                            showMark: false,
                            onTap: session.askNewGame,
                          ),
                        ],
                      ],
                    ),
                  ),
                if (!landscape)
                  Positioned(
                    right: landscape ? 16 : 8,
                    top: pad.top + (landscape ? 4 : 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TableChrome(session: session),
                        const SizedBox(width: 6),
                        if (session.tableTalkEnabled) ...[
                          WayfindPlaque(
                            key: const Key('talk-plaque'),
                            label: 'TALK',
                            mark: RailMark.talk,
                            onTap: session.openTalkPad,
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (!session.diceInFlight) ...[
                          WayfindPlaque(
                            key: const Key('help-plaque'),
                            label: 'HELP',
                            mark: RailMark.help,
                            compact: true,
                            onTap: session.openHelp,
                          ),
                          const SizedBox(width: 6),
                        ],
                        WayfindPlaque(
                          key: const Key('score-plaque'),
                          label: 'SCORE',
                          mark: RailMark.score,
                          compact: true,
                          onTap: session.openScorePad,
                        ),
                      ],
                    ),
                  ),
                if (session.leavingConfirm)
                  Positioned.fill(
                    child: LeaveTableConfirm(
                      onStay: session.cancelLeave,
                      onPark: session.putTheTrayDown,
                      onLeave: session.confirmLeave,
                      note: session.nightNote,
                    ),
                  ),
                if (session.newGameConfirm)
                  Positioned.fill(
                    child: NewGameConfirm(
                      onRestart: session.restartSameGame,
                      onSetup: session.backToSetupFromNewGame,
                      onKeep: session.keepPlaying,
                    ),
                  ),
                if (session.helpOpen)
                  Positioned.fill(child: HelpSheet(session: session)),
                if (session.coachVisible)
                  Positioned(
                    left: phone ? 10 : 16,
                    right: phone ? 10 : 16,
                    bottom:
                        pad.bottom +
                        actionH +
                        (phone ? 14 : 18) +
                        (keptDiceOf(match).isEmpty ? 0 : 58),
                    child: SitDownCoach(session: session),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _chairShort(TableSession session, FarkleMatch match) {
    if (match.actor.isAi) return "LAMP'S CHAIR";
    final name = session.labelFor(match.actor);
    if (name.toLowerCase() == 'you') return 'YOUR CHAIR';
    return "${name.toUpperCase()}'S CHAIR";
  }
}

/// Race slip + score stands. On the felt, and again on 5–8 Hand to so pads stay readable.
class _RaceAndStands extends StatelessWidget {
  const _RaceAndStands({
    required this.session,
    required this.match,
    required this.phone,
    this.onCurtain = false,
  });

  final TableSession session;
  final FarkleMatch match;
  final bool phone;
  final bool onCurtain;

  @override
  Widget build(BuildContext context) {
    final many = match.players.length >= 5;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(phone ? 4 : 0, 0, phone ? 4 : 0, 4),
          child: Column(
            children: [
              GestureDetector(
                onTap: onCurtain ? null : session.openRules,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CreamSlip(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 5),
                    child: Column(
                      children: [
                        Text(
                          '${session.playToLine.toUpperCase()}  ·  ${FarklePage._chairShort(session, match)}',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NightPalette.inkOnCream(
                            size: phone ? 9 : 10,
                            letterSpacing: 1.2,
                          ),
                        ),
                        if (match.inFinalRound)
                          Text(
                            'LAST ROUND',
                            key: const Key('last-round-slip'),
                            textAlign: TextAlign.center,
                            style: NightPalette.inkOnCream(
                              size: 10,
                              letterSpacing: 1.6,
                              weight: FontWeight.w700,
                            ),
                          ),
                        Text(
                          session.raceLine,
                          key: Key(
                            onCurtain ? 'handoff-race-line' : 'race-line',
                          ),
                          textAlign: TextAlign.center,
                          style: NightPalette.inkOnCream(
                            size: phone ? 12 : 13,
                            letterSpacing: 0.4,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!onCurtain && session.railTalkLine != null) ...[
                const SizedBox(height: 4),
                FeltSlip(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    session.railTalkLine!,
                    key: const Key('table-talk-slip'),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NightPalette.ivoryOnWalnut(
                      size: 12,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Wrap(
          spacing: many ? 5 : (phone ? 8 : 10),
          runSpacing: many ? 4 : 8,
          alignment: WrapAlignment.center,
          children: [
            for (final player in match.players)
              ScoreStand(
                key: Key(
                  onCurtain
                      ? 'handoff-stand-${player.id}'
                      : 'score-stand-${player.id}',
                ),
                name: session.labelFor(player),
                score: player.score,
                active: player.id == match.actor.id,
                compact: phone || match.players.length >= 3,
                dense: many,
                chip: session.chipFor(player),
                turn:
                    !onCurtain &&
                        !phone &&
                        player.id == match.actor.id &&
                        match.phase != TurnPhase.farkled &&
                        match.phase != TurnPhase.handingOff
                    ? match.thisTossPoints
                    : null,
                sitting:
                    !onCurtain &&
                        !phone &&
                        player.id == match.actor.id &&
                        match.phase != TurnPhase.farkled &&
                        match.phase != TurnPhase.handingOff
                    ? match.turnScore
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}

/// Full-screen pass-and-play beat — not a tiny dialog.
/// At 5–8 seats the race and stands stay on the curtain.
/// Lamp (or any AI) Farkle — full curtain so the miss is seen before the next pour.
class _AiFarkleBeat extends StatefulWidget {
  const _AiFarkleBeat({required this.session, required this.match, this.pads});

  final TableSession session;
  final FarkleMatch match;
  final Widget? pads;

  @override
  State<_AiFarkleBeat> createState() => _AiFarkleBeatState();
}

class _AiFarkleBeatState extends State<_AiFarkleBeat> {
  static const _hold = Duration(milliseconds: 720);
  var _ready = false;

  @override
  void initState() {
    super.initState();
    widget.session.hearAiFarkle();
    Future<void>.delayed(_hold, () {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final match = widget.match;
    final keepPads = widget.pads != null;
    final who = session.labelFor(match.actor);
    final next = session.handoffSeat;
    final nextName = next == null ? 'the next chair' : session.labelFor(next);
    final nextIsAi = next?.isAi ?? false;
    final title = match.sixDieFarkle
        ? '$who Farkled · six-die'
        : '$who Farkled';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        key: const Key('ai-farkle-beat'),
        color: const Color(0xEE0C0604),
        child: FeltBackdrop(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                keepPads ? 12 : 24,
                keepPads ? 8 : 24,
                keepPads ? 12 : 24,
                20,
              ),
              child: Column(
                children: [
                  if (keepPads) ...[widget.pads!, const SizedBox(height: 12)],
                  const Spacer(),
                  Text(
                    title.toUpperCase(),
                    key: const Key('ai-farkle-title'),
                    textAlign: TextAlign.center,
                    style: NightPalette.ivoryOnWalnut(
                      size: 15,
                      letterSpacing: 2.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '◆',
                    style: TextStyle(
                      color: NightPalette.brass.withValues(alpha: 0.8),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    who,
                    key: const Key('ai-farkle-who'),
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: keepPads ? 36 : 52,
                      weight: FontWeight.w700,
                      color: NightPalette.ivory,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'The turn is gone.',
                    key: const Key('ai-farkle-note'),
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: 20,
                      weight: FontWeight.w600,
                      color: NightPalette.ivory,
                    ),
                  ),
                  if (match.farkleNote != null &&
                      match.farkleNote != 'The turn is gone.') ...[
                    const SizedBox(height: 6),
                    Text(
                      match.farkleNote!,
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(
                        size: 15,
                        weight: FontWeight.w400,
                        style: FontStyle.italic,
                        color: NightPalette.ivory,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Text(
                    nextIsAi ? '$nextName pours next' : 'Hand the cup to',
                    key: const Key('ai-farkle-next-label'),
                    style: NightPalette.ivoryOnWalnut(
                      size: 14,
                      letterSpacing: 2.0,
                    ),
                  ),
                  if (!nextIsAi) ...[
                    const SizedBox(height: 6),
                    Text(
                      nextName,
                      key: const Key('ai-farkle-next'),
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(
                        size: keepPads ? 30 : 40,
                        weight: FontWeight.w700,
                        color: NightPalette.ivory,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                  const Spacer(),
                  HandOffBar(
                    key: const Key('handoff-bar'),
                    enabled: _ready,
                    label: !_ready
                        ? 'The miss stays a moment'
                        : (nextIsAi
                              ? 'Let $nextName pour'
                              : "I'm $nextName — start the turn"),
                    onTap: session.acknowledgeFarkle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HandoffBeat extends StatelessWidget {
  const _HandoffBeat({required this.name, required this.onTap, this.pads});

  final String name;
  final VoidCallback onTap;
  final Widget? pads;

  @override
  Widget build(BuildContext context) {
    final keepPads = pads != null;
    final nameSize = keepPads ? 40.0 : 56.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        key: const Key('handoff-beat'),
        color: const Color(0xE6120A06),
        child: FeltBackdrop(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                keepPads ? 12 : 24,
                keepPads ? 8 : 24,
                keepPads ? 12 : 24,
                20,
              ),
              child: Column(
                children: [
                  if (keepPads) ...[pads!, const SizedBox(height: 12)],
                  const Spacer(),
                  Text(
                    'Hand to',
                    style: NightPalette.ivoryOnWalnut(
                      size: 16,
                      letterSpacing: 2.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '◆',
                    style: TextStyle(
                      color: NightPalette.brass.withValues(alpha: 0.8),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: nameSize,
                      weight: FontWeight.w700,
                      color: NightPalette.ivory,
                      letterSpacing: 1.2,
                    ),
                  ),
                  if (!keepPads) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Scores stay on the pads.',
                      style: NightPalette.serif(
                        size: 16,
                        weight: FontWeight.w400,
                        style: FontStyle.italic,
                        color: NightPalette.ivory,
                      ),
                    ),
                  ],
                  const Spacer(),
                  HandOffBar(
                    key: const Key('handoff-bar'),
                    label: "I'm $name — start the turn",
                    onTap: onTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyChair extends StatelessWidget {
  const _EmptyChair({
    required this.session,
    required this.name,
    required this.empty,
    required this.code,
  });

  final TableSession session;
  final String name;
  final bool empty;
  final String code;

  @override
  Widget build(BuildContext context) {
    final chairNote = empty
        ? session.tableTalk.chairNoteFor(session.emptyChairSeatId ?? '')
        : session.chairNoteWaiting;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        key: const Key('empty-chair'),
        color: const Color(0xE6120A06),
        child: FeltBackdrop(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
              child: Column(
                children: [
                  const Spacer(),
                  Text(
                    empty ? 'That chair is empty' : 'Waiting on',
                    style: NightPalette.serif(
                      size: 18,
                      letterSpacing: 2.4,
                      color: const Color(0xFFE8D5A3),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '◆',
                    style: TextStyle(
                      color: NightPalette.brass.withValues(alpha: 0.8),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    empty ? 'Share $code' : name,
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: empty ? 36 : 56,
                      weight: FontWeight.w700,
                      color: NightPalette.ivory,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    empty
                        ? 'Deal still happens. The other pad joins when they sit.'
                        : 'Their pad, their dice. This phone waits.',
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: 16,
                      weight: FontWeight.w400,
                      style: FontStyle.italic,
                      color: const Color(0xFFE8D5A3),
                    ),
                  ),
                  if (chairNote != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      chairNote.text,
                      key: const Key('empty-chair-note'),
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(
                        size: 18,
                        weight: FontWeight.w600,
                        color: NightPalette.ivory,
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (session.canLeaveChairNote)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: GoldPill(
                        key: const Key('empty-chair-talk'),
                        label: 'Leave a note in their chair',
                        selected: true,
                        onTap: session.openTalkPad,
                      ),
                    ),
                  WalnutToken(
                    label: 'PUT TRAY\nDOWN',
                    onTap: session.putTheTrayDown,
                    size: 112,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardOverlay extends StatelessWidget {
  const _CardOverlay({
    required this.title,
    required this.body,
    required this.action,
    required this.onTap,
    this.extra,
    this.useHandOff = false,
  });

  final String title;
  final String body;
  final String action;
  final VoidCallback onTap;
  final Widget? extra;
  final bool useHandOff;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: CreamCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: NightPalette.serif(size: 28)),
                  const SizedBox(height: 8),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: 15,
                      weight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (useHandOff)
                    HandOffBar(
                      key: const Key('handoff-bar'),
                      label: action,
                      onTap: onTap,
                    )
                  else
                    GoldPill(label: action, selected: true, onTap: onTap),
                  if (extra != null) ...[const SizedBox(height: 10), extra!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameOver extends StatelessWidget {
  const _GameOver({required this.session, required this.match});

  final TableSession session;
  final FarkleMatch match;

  @override
  Widget build(BuildContext context) {
    final winners = [
      for (final id
          in (match.winnerIds.isEmpty ? [match.winnerId] : match.winnerIds))
        if (id != null)
          for (final p in match.players)
            if (p.id == id) p,
    ];
    final winner = winners.isNotEmpty
        ? winners.first
        : match.players.firstWhere((p) => p.id == match.winnerId);
    final headline = winners.length > 1
        ? '${winners.map(session.labelFor).join(' and ')} share the pad'
        : '${session.labelFor(winner)}  ·  ${ScoreCopy.comma(winner.score)}';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: CreamCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'The pad is closed',
                    style: NightPalette.serif(size: 26),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: 20,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (session.nightNote != null) ...[
                    Text(
                      session.nightNote!,
                      key: const Key('night-talk-note'),
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(
                        size: 15,
                        weight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    'Saved on YOU — DEAL AGAIN keeps the chairs.',
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: 13,
                      style: FontStyle.italic,
                      weight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final p in match.players)
                    Text(
                      '${session.labelFor(p)}  ·  ${ScoreCopy.comma(p.score)}',
                      style: NightPalette.serif(
                        size: 14,
                        weight: FontWeight.w400,
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      WalnutToken(
                        label: 'CLEAR\nTABLE',
                        onTap: session.clearTable,
                        size: 84,
                      ),
                      const SizedBox(width: 16),
                      WalnutToken(
                        label: 'DEAL\nAGAIN',
                        onTap: session.dealMeIn,
                        size: 84,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BankSlide extends StatelessWidget {
  const _BankSlide({required this.banked, required this.child});

  final bool banked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context) || TableMotion.reduce;
    if (still) return child;
    return AnimatedSlide(
      offset: banked ? const Offset(0, 0.18) : Offset.zero,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeInOut,
      child: child,
    );
  }
}
