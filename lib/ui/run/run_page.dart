import 'package:flutter/material.dart';

import '../../engine/run_card.dart';
import '../../engine/run_match.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../coach/sit_down_coach.dart';
import '../help/help_sheet.dart';
import '../widgets/plaques.dart';
import '../settings/table_settings.dart';
import '../widgets/table_stage.dart';
import 'run_felt.dart';

/// Thin Official Run table. Chrome stays on the walnut rail, not the felt.
class RunPage extends StatefulWidget {
  const RunPage({super.key, required this.session});

  final TableSession session;

  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> {
  RunCard? _held;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final match = session.run;
    if (match == null) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final landscape = size.width > size.height;
    final phone = !landscape && size.shortestSide < 600;
    final acting =
        match.phase == RunPhase.play &&
        !match.isOver &&
        !match.actor.isAi &&
        !session.aiBusy;
    final legal = (!acting || _held == null)
        ? const <BoardCoord>{}
        : match.legalMoves(_held!).toSet();

    final table = TableStage(
      key: const Key('run-board'),
      round: !landscape,
      topHeavy: !landscape,
      compact: phone,
      crownLeft: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WayfindPlaque(
            key: const Key('leave-table'),
            label: 'LEAVE',
            mark: RailMark.leave,
            compact: true,
            showMark: false,
            onTap: session.goBack,
          ),
          WayfindPlaque(
            key: const Key('new-game'),
            label: 'NEW',
            mark: RailMark.back,
            compact: true,
            showMark: false,
            onTap: session.askNewGame,
          ),
        ],
      ),
      crownRight: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 6),
              TableChrome(session: session),
              const SizedBox(width: 6),
              WayfindPlaque(
                key: const Key('help-plaque'),
                label: 'HELP',
                mark: RailMark.help,
                compact: true,
                showMark: false,
                onTap: session.openHelp,
              ),
              const SizedBox(width: 4),
              WayfindPlaque(
                key: const Key('run-house'),
                label: 'HOUSE',
                mark: RailMark.score,
                compact: true,
                showMark: false,
                onTap: session.openRules,
              ),
            ],
          ),
        ),
      ),
      foot: _HandRail(
        match: match,
        held: _held,
        acting: acting,
        onHold: (card) {
          if (!acting) return;
          setState(() => _held = _held == card ? null : card);
        },
        onExchange: () async {
          final card = _held;
          if (card == null) return;
          await session.exchangeRunDead(card);
          if (mounted) setState(() => _held = null);
        },
      ),
      child: Column(
        children: [
          FeltSlip(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              _statusLine(session, match),
              key: const Key('run-status'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: NightPalette.ivoryOnWalnut(size: 12, letterSpacing: 0.3),
            ),
          ),
          if (match.players.length >= 4) ...[
            const SizedBox(height: 4),
            _RunStands(match: match),
          ],
          if (landscape) ...[
            const SizedBox(height: 2),
            Text(
              'Pinch the board to read the stamps',
              key: const Key('run-pinch-hint'),
              textAlign: TextAlign.center,
              style: NightPalette.ivoryOnWalnut(size: 11, letterSpacing: 0.25),
            ),
          ],
          const SizedBox(height: 4),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.92, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) {
                return Transform.scale(scale: scale, child: child);
              },
              child: InteractiveViewer(
                key: const Key('run-board-zoom'),
                minScale: 1,
                maxScale: landscape ? 3.2 : 2.6,
                boundaryMargin: const EdgeInsets.all(8),
                clipBehavior: Clip.hardEdge,
                child: RunBoardCanvas(
                  match: match,
                  legal: legal,
                  onSquare: (at) => _playOn(at),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return RoomAtmosphere(
      landscape: landscape,
      dim: session.lampDim,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  landscape ? 16 : 8,
                  phone ? 4 : 8,
                  landscape ? 16 : 8,
                  (pad.bottom < 12 ? 12.0 : pad.bottom) + 8,
                ),
                child: table,
              ),
            ),
            if (match.phase == RunPhase.handingOff && !match.isOver)
              Positioned.fill(
                child: _RunHandoff(
                  name: session.runHandoffName,
                  onTap: session.acknowledgeHandoff,
                  stands: match.players.length >= 5
                      ? _RunStands(match: match)
                      : null,
                ),
              ),
            if (match.isOver)
              Positioned.fill(
                child: _RunOver(session: session, match: match),
              ),
            if (session.coachVisible)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0x44120A06),
                  child: SafeArea(
                    child: Align(
                      alignment: const Alignment(0, -0.78),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          phone ? 16 : 24,
                          phone ? 8 : 12,
                          phone ? 16 : 24,
                          8,
                        ),
                        child: SitDownCoach(session: session),
                      ),
                    ),
                  ),
                ),
              ),
            if (session.leavingConfirm)
              Positioned.fill(
                child: LeaveTableConfirm(
                  onStay: session.cancelLeave,
                  onPark: session.putTheTrayDown,
                  onLeave: session.confirmLeave,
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
          ],
        ),
      ),
    );
  }

  Future<void> _playOn(BoardCoord at) async {
    final card = _held;
    final match = widget.session.run;
    if (card == null || match == null || !match.phase.playable) return;
    await widget.session.playRunCard(card, at);
    if (mounted) setState(() => _held = null);
  }

  String _statusLine(TableSession session, RunMatch match) {
    if (match.isOver) {
      final names = [
        for (final p in match.players)
          if (p.teamId == match.winnerTeam) p.name,
      ];
      return '${names.join(' & ')} — ${match.rules.runsToWin} run${match.rules.runsToWin == 1 ? '' : 's'}.';
    }
    if (match.actor.isAi || session.aiBusy) {
      return 'Lamp · ${match.rules.nightLine}';
    }
    final name = session.runHandoffName;
    final dead = match.hasDeadInHand ? ' Dead card waiting.' : '';
    return '$name · ${match.rules.nightLine}$dead';
  }
}

extension on RunPhase {
  bool get playable => this == RunPhase.play;
}

class _HandRail extends StatelessWidget {
  const _HandRail({
    required this.match,
    required this.held,
    required this.acting,
    required this.onHold,
    required this.onExchange,
  });

  final RunMatch match;
  final RunCard? held;
  final bool acting;
  final ValueChanged<RunCard> onHold;
  final VoidCallback onExchange;

  @override
  Widget build(BuildContext context) {
    final canExchange = held != null && match.canExchange(held!);
    final tight = match.actor.hand.length >= 6;
    return SizedBox(
      height: 98,
      child: Column(
        children: [
          SizedBox(
            height: 64,
            child: Row(
              children: [
                Expanded(
                  child: ListView(
                    key: const Key('run-hand'),
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (var i = 0; i < match.actor.hand.length; i++)
                        RunPlayingCard(
                          key: Key('run-card-${match.actor.hand[i].code}-$i'),
                          card: match.actor.hand[i],
                          selected: held == match.actor.hand[i],
                          acting: acting,
                          width: tight ? 40 : 44,
                          height: 58,
                          onHold: onHold,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                RunCaddy(discard: match.discard),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  acting
                      ? (held == null
                            ? 'Tap a card, then a square.'
                            : (held!.isOneEyed
                                  ? 'One eye — tap a lit opponent chip.'
                                  : held!.isTwoEyed
                                  ? 'Two eyes — tap a lit open square.'
                                  : 'Tap a lit matching square.'))
                      : (match.actor.isAi
                            ? 'Lamp is playing.'
                            : 'Wait for the next chair.'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NightPalette.ivoryOnWalnut(
                    size: 11,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (canExchange)
                GestureDetector(
                  key: const Key('run-exchange'),
                  onTap: onExchange,
                  child: FeltSlip(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      'Dead card',
                      style: NightPalette.ivoryOnWalnut(
                        size: 11,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RunStands extends StatelessWidget {
  const _RunStands({required this.match});

  final RunMatch match;

  @override
  Widget build(BuildContext context) {
    final teams = {for (final p in match.players) p.teamId}.toList()..sort();
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        key: const Key('run-stands'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final team in teams)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    runChipAssets[team.clamp(0, runChipAssets.length - 1)],
                    width: 16,
                    height: 16,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${match.rules.teamLabel(team)} ${match.runsForTeam(team)}/${match.rules.runsToWin}',
                    style: NightPalette.ivoryOnWalnut(size: 11),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RunHandoff extends StatelessWidget {
  const _RunHandoff({required this.name, required this.onTap, this.stands});

  final String name;
  final VoidCallback onTap;
  final Widget? stands;

  @override
  Widget build(BuildContext context) {
    final compact = stands != null;
    return ColoredBox(
      key: const Key('run-handoff'),
      color: const Color(0xE6120A06),
      child: FeltBackdrop(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 12 : 24,
              compact ? 8 : 24,
              compact ? 12 : 24,
              20,
            ),
            child: Column(
              children: [
                if (stands != null) ...[stands!, const SizedBox(height: 12)],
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
                  name,
                  textAlign: TextAlign.center,
                  style: NightPalette.serif(
                    size: compact ? 40 : 52,
                    weight: FontWeight.w700,
                    color: NightPalette.ivory,
                  ),
                ),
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
    );
  }
}

class _RunOver extends StatelessWidget {
  const _RunOver({required this.session, required this.match});

  final TableSession session;
  final RunMatch match;

  @override
  Widget build(BuildContext context) {
    final names = [
      for (final p in match.players)
        if (p.teamId == match.winnerTeam) p.name,
    ];
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.45),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: CreamCard(
            key: const Key('run-over'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'The board is closed',
                  style: NightPalette.serif(size: 24),
                ),
                const SizedBox(height: 8),
                Text(
                  '${names.join(' & ')} finished the run.',
                  textAlign: TextAlign.center,
                  style: NightPalette.serif(size: 16, weight: FontWeight.w400),
                ),
                const SizedBox(height: 16),
                GoldPill(
                  key: const Key('run-deal'),
                  label: 'Deal again',
                  selected: true,
                  onTap: session.dealMeIn,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
