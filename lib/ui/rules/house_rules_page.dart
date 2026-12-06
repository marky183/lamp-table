import 'package:flutter/material.dart';

import '../../engine/house_rules.dart';
import '../../engine/run_board.dart';
import '../../engine/run_rules.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

class HouseRulesPage extends StatelessWidget {
  const HouseRulesPage({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final locked = session.rulesAreLocked && !session.tuningNextGame;
    final rules = session.draft;
    final preset = session.preset;

    return FeltBackdrop(
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(
              left: 10,
              top: 6,
              child: WayfindPlaque(
                key: const Key('back-table'),
                label: 'BACK',
                mark: RailMark.back,
                onTap: session.goBack,
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 48, 18, 12),
                  child: CreamCard(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                    child: Column(
                      children: [
                        Text(
                          'HOUSE RULES',
                          style: NightPalette.serif(
                            size: 26,
                            letterSpacing: 3.4,
                          ),
                        ),
                        if (rules.runTable)
                          Expanded(child: _RunRulesStub(session: session))
                        else ...[
                          Text(
                            '◆',
                            style: TextStyle(
                              color: NightPalette.brass.withValues(alpha: 0.85),
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            session.onlineAsync
                                ? 'Shared table ${session.friendTable!.code}. Two chairs, same pad.'
                                : locked
                                ? 'The first die already hit. These lines stay.'
                                : 'Host sets this. Locks when the first die hits.',
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 13,
                              style: FontStyle.italic,
                              weight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              GoldPill(
                                label: 'Official',
                                selected: preset == RulesPreset.official,
                                onTap: locked
                                    ? null
                                    : () => session.applyPreset(
                                        RulesPreset.official,
                                      ),
                              ),
                              GoldPill(
                                label: 'Our house',
                                selected:
                                    preset == RulesPreset.ourHouse ||
                                    preset == RulesPreset.custom,
                                onTap: locked
                                    ? null
                                    : () => session.applyPreset(
                                        RulesPreset.ourHouse,
                                      ),
                              ),
                              GoldPill(
                                label: 'Kids',
                                selected: preset == RulesPreset.kids,
                                onTap: locked
                                    ? null
                                    : () =>
                                          session.applyPreset(RulesPreset.kids),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Count and names live on the tray first. Opening is the first-bank line. Official 500 · Our house and Kids already on (0). Knob: 0 / 350 / 500 / 1,000. Players: You + Lamp, then 2–8, then Friend. Tap chairs to seat Lamp, or fill the rest. Lamp mood: Cozy / Steady / Sharp. Last round after first to the line is Official.',
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 12,
                              style: FontStyle.italic,
                              weight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                children: [
                                  _RuleRow(
                                    mark: '⚑',
                                    label: 'Play to',
                                    value: _k(rules.playTo),
                                    locked: locked,
                                    onTap: () => _cycle(
                                      session,
                                      HouseRules.playToOptions,
                                      HouseRules.playToOptions.indexOf(
                                        rules.playTo,
                                      ),
                                      (v) => rules.copyWith(playTo: v),
                                    ),
                                  ),
                                  _RuleRow(
                                    key: const Key('rule-opening'),
                                    mark: '▦',
                                    label: 'Opening',
                                    value: HouseRules.openingKnobLabel(
                                      rules.onTheBoard,
                                    ),
                                    locked: locked,
                                    onTap: () => _cycle(
                                      session,
                                      HouseRules.onTheBoardOptions,
                                      HouseRules.onTheBoardOptions.indexOf(
                                        rules.onTheBoard,
                                      ),
                                      (v) => rules.copyWith(onTheBoard: v),
                                    ),
                                  ),
                                  _RuleRow(
                                    mark: '1',
                                    label: 'Three 1s',
                                    value: _k(rules.threeOnes),
                                    locked: locked,
                                    onTap: () => session.editDraft(
                                      rules.copyWith(
                                        threeOnes: rules.threeOnes == 1000
                                            ? 300
                                            : 1000,
                                      ),
                                    ),
                                  ),
                                  _RuleRow(
                                    mark: '—',
                                    label: 'Straight 1–6',
                                    value: rules.straightEnabled
                                        ? 'On · 1,500'
                                        : 'Off',
                                    locked: locked,
                                    onTap: () => session.editDraft(
                                      rules.copyWith(
                                        straightEnabled: !rules.straightEnabled,
                                      ),
                                    ),
                                  ),
                                  _RuleRow(
                                    mark: '∷',
                                    label: 'Three pairs',
                                    value: rules.threePairsEnabled
                                        ? 'On · 1,500'
                                        : 'Off',
                                    locked: locked,
                                    onTap: () => session.editDraft(
                                      rules.copyWith(
                                        threePairsEnabled:
                                            !rules.threePairsEnabled,
                                      ),
                                    ),
                                  ),
                                  _RuleRow(
                                    mark: '⚄',
                                    label: 'Hot dice',
                                    value: rules.hotDiceEnabled ? 'On' : 'Off',
                                    locked: locked,
                                    onTap: () => session.editDraft(
                                      rules.copyWith(
                                        hotDiceEnabled: !rules.hotDiceEnabled,
                                      ),
                                    ),
                                  ),
                                  _RuleRow(
                                    key: const Key('rule-last-round'),
                                    mark: '↻',
                                    label: 'Last round after first to goal',
                                    value: rules.lastRoundAfterGoal
                                        ? 'On · Official'
                                        : 'Off',
                                    locked: locked,
                                    onTap: () => session.editDraft(
                                      rules.copyWith(
                                        lastRoundAfterGoal:
                                            !rules.lastRoundAfterGoal,
                                      ),
                                    ),
                                  ),
                                  _RuleRow(
                                    mark: '×',
                                    label: 'Farkle penalty',
                                    value: switch (rules.farklePenalty) {
                                      FarklePenalty.loseTurn => 'Lose the turn',
                                      FarklePenalty.minus500 => '−500',
                                      FarklePenalty.thirdMinus1000 =>
                                        '3rd −1,000',
                                    },
                                    locked: locked,
                                    onTap: () {
                                      final next =
                                          FarklePenalty.values[(rules
                                                      .farklePenalty
                                                      .index +
                                                  1) %
                                              FarklePenalty.values.length];
                                      session.editDraft(
                                        rules.copyWith(farklePenalty: next),
                                      );
                                    },
                                  ),
                                  _RuleRow(
                                    key: const Key('rule-players'),
                                    mark: '◎',
                                    label: 'Players · 2–8',
                                    value: session.onlineAsync
                                        ? 'Two · shared'
                                        : rules.playersKnobLabel,
                                    locked: locked || session.onlineAsync,
                                    onTap: () {
                                      if (rules.mode == PlayMode.soloVsAi) {
                                        session.editDraft(
                                          rules.copyWith(
                                            mode: PlayMode.passAndPlay,
                                            humanCount: HouseRules.minPassSeats,
                                            aiSeats: const [],
                                          ),
                                        );
                                      } else if (rules.mode ==
                                              PlayMode.passAndPlay &&
                                          rules.seatCount <
                                              HouseRules.maxPassSeats) {
                                        session.editDraft(
                                          rules.withSeatTotal(
                                            rules.seatCount + 1,
                                          ),
                                        );
                                      } else if (rules.mode ==
                                          PlayMode.passAndPlay) {
                                        session.editDraft(
                                          rules.copyWith(
                                            mode: PlayMode.friendAsync,
                                            humanCount: 2,
                                            aiSeats: const [],
                                          ),
                                        );
                                      } else {
                                        session.editDraft(
                                          rules.copyWith(
                                            mode: PlayMode.soloVsAi,
                                            humanCount: 1,
                                            aiSeats: const [],
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  if (!session.onlineAsync &&
                                      rules.mode != PlayMode.friendAsync)
                                    _ChairMix(
                                      rules: rules,
                                      locked: locked,
                                      onAllHuman: () => session.editDraft(
                                        rules.withAllHuman(),
                                      ),
                                      onFillLamp: () => session.editDraft(
                                        rules.withFillRestLamp(),
                                      ),
                                      onToggle: (i) => session.editDraft(
                                        rules.toggleChairAi(i),
                                      ),
                                    ),
                                  if (rules.hasLamp)
                                    _LampRow(
                                      temper: rules.aiTemper,
                                      locked: locked,
                                      onPick: (t) => session.editDraft(
                                        rules.copyWith(aiTemper: t),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              WalnutToken(
                                label: 'PUT TRAY\nDOWN',
                                onTap: session.putTheTrayDown,
                                size: 104,
                              ),
                              const SizedBox(width: 18),
                              WalnutToken(
                                key: const Key('deal-me-in'),
                                label: locked
                                    ? 'BACK TO\nTHE TURN'
                                    : 'DEAL\nME IN',
                                onTap: locked
                                    ? session.resumeMatch
                                    : session.dealMeIn,
                                size: 104,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _cycle(
    TableSession session,
    List<int> options,
    int index,
    HouseRules Function(int) make,
  ) {
    if (session.rulesAreLocked) return;
    final next = options[(index + 1) % options.length];
    session.editDraft(make(next));
  }

  static String _k(int n) {
    if (n >= 1000 && n % 1000 == 0) return '${n ~/ 1000},000';
    final s = n.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }
}

class _ChairMix extends StatelessWidget {
  const _ChairMix({
    required this.rules,
    required this.locked,
    required this.onAllHuman,
    required this.onFillLamp,
    required this.onToggle,
  });

  final HouseRules rules;
  final bool locked;
  final VoidCallback onAllHuman;
  final VoidCallback onFillLamp;
  final void Function(int) onToggle;

  @override
  Widget build(BuildContext context) {
    final names = rules.playerNames;
    return Container(
      key: const Key('rule-chair-mix'),
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0x66C9A24A), width: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Chairs',
            style: NightPalette.serif(size: 15, weight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          Text(
            'You stay human. Tap a chair to seat Lamp, or fill the rest.',
            style: NightPalette.serif(
              size: 12,
              style: FontStyle.italic,
              weight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GoldPill(
                key: const Key('rule-all-human'),
                label: 'All human',
                selected: rules.lampCount == 0,
                onTap: locked ? null : onAllHuman,
              ),
              GoldPill(
                key: const Key('rule-fill-lamp'),
                label: 'Fill rest with Lamp',
                selected: rules.isFillRestLamp,
                onTap: locked ? null : onFillLamp,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < rules.seatCount; i++)
                _ChairChip(
                  key: Key('rule-chair-p$i'),
                  name: names[i],
                  lamp: rules.seatIsAi(i),
                  locked: locked || i == 0,
                  onTap: () => onToggle(i),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChairChip extends StatelessWidget {
  const _ChairChip({
    super.key,
    required this.name,
    required this.lamp,
    required this.locked,
    required this.onTap,
  });

  final String name;
  final bool lamp;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: locked ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: lamp ? NightPalette.walnut : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: lamp ? NightPalette.walnut : const Color(0xFF6A4A20),
            width: 1.15,
          ),
        ),
        child: Text(
          name,
          style: NightPalette.serif(
            size: 13,
            weight: FontWeight.w700,
            color: lamp ? NightPalette.ivory : NightPalette.ink,
          ),
        ),
      ),
    );
  }
}

class _LampRow extends StatelessWidget {
  const _LampRow({
    required this.temper,
    required this.locked,
    required this.onPick,
  });

  final AiTemper temper;
  final bool locked;
  final void Function(AiTemper) onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('rule-ai-temper'),
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0x66C9A24A), width: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 22,
                child: Text(
                  '✦',
                  textAlign: TextAlign.center,
                  style: NightPalette.serif(
                    size: 14,
                    color: NightPalette.brass,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lamp mood',
                  style: NightPalette.serif(size: 15, weight: FontWeight.w500),
                ),
              ),
              Text(
                temper.padLabel,
                style: NightPalette.serif(size: 15, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in AiTemper.values)
                GoldPill(
                  key: Key('rule-ai-${t.name}'),
                  label: t.padLabel,
                  selected: temper == t,
                  onTap: locked ? null : () => onPick(t),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            temper.padHint,
            style: NightPalette.serif(
              size: 12,
              style: FontStyle.italic,
              weight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    super.key,
    required this.mark,
    required this.label,
    required this.value,
    required this.locked,
    required this.onTap,
  });

  final String mark;
  final String label;
  final String value;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: locked ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0x66C9A24A), width: 0.7),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: Text(
                mark,
                textAlign: TextAlign.center,
                style: NightPalette.serif(size: 14, color: NightPalette.brass),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: NightPalette.serif(size: 15, weight: FontWeight.w500),
              ),
            ),
            Text(
              value,
              style: NightPalette.serif(size: 15, weight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            CustomPaint(
              size: const Size(12, 8),
              painter: _ChevronPainter(
                color: locked
                    ? NightPalette.brass.withValues(alpha: 0.28)
                    : NightPalette.brass,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Run house pad. Seating locks on deal; the picture locks on first action.
class _RunRulesStub extends StatelessWidget {
  const _RunRulesStub({required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final locked = session.rulesAreLocked && !session.tuningNextGame;
    final pictureLocked = session.runLayoutLocked && !session.tuningNextGame;
    final n = session.draft.seatCount.clamp(2, 8);
    final official = session.draftRunRules;
    final preset = session.runPreset;
    final layout = session.draftRunLayout;
    return Column(
      children: [
        Text(
          '◆',
          style: TextStyle(
            color: NightPalette.brass.withValues(alpha: 0.85),
            fontSize: 12,
          ),
        ),
        Text(
          pictureLocked
              ? 'The first chip already sat. This picture stays.'
              : locked
              ? 'Board is dealt. Change the picture until someone plays.'
              : 'Pick a picture before the first chip. Five in a row is a run. Free corners count for every color.',
          key: const Key('run-rules-blurb'),
          textAlign: TextAlign.center,
          style: NightPalette.serif(
            size: 13,
            style: FontStyle.italic,
            weight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            GoldPill(
              key: const Key('run-rules-preset-official'),
              label: 'Official',
              selected: preset == RulesPreset.official,
              onTap: pictureLocked
                  ? null
                  : () => session.applyRunNight(RulesPreset.official),
            ),
            GoldPill(
              key: const Key('run-rules-preset-ourHouse'),
              label: 'Our house',
              selected: preset == RulesPreset.ourHouse,
              onTap: pictureLocked
                  ? null
                  : () => session.applyRunNight(RulesPreset.ourHouse),
            ),
            GoldPill(
              key: const Key('run-rules-preset-kids'),
              label: 'Kids',
              selected: preset == RulesPreset.kids,
              onTap: pictureLocked
                  ? null
                  : () => session.applyRunNight(RulesPreset.kids),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                Text(
                  'Picture',
                  style: NightPalette.serif(size: 14, letterSpacing: 1.1),
                ),
                const SizedBox(height: 8),
                Wrap(
                  key: const Key('run-rules-layout'),
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final option in const [
                      RunLayout.official,
                      RunLayout.shuffle,
                      RunLayout.mirror,
                      RunLayout.rotate,
                      RunLayout.lantern,
                    ])
                      GoldPill(
                        key: Key('run-rules-layout-${option.name}'),
                        label: option.padLabel,
                        selected: layout == option,
                        onTap: pictureLocked
                            ? null
                            : () => session.setRunLayout(option),
                      ),
                    if (session.hasSavedRunPicture)
                      GoldPill(
                        key: const Key('run-rules-layout-custom'),
                        label: RunLayout.custom.padLabel,
                        selected: layout == RunLayout.custom,
                        onTap: pictureLocked
                            ? null
                            : () => session.setRunLayout(RunLayout.custom),
                      ),
                    if (session.run != null)
                      GoldPill(
                        key: const Key('run-rules-keep-picture'),
                        label: 'Keep this picture',
                        selected: layout == RunLayout.custom,
                        onTap: session.keepRunPicture,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  layout.padHint,
                  key: const Key('run-rules-layout-hint'),
                  textAlign: TextAlign.center,
                  style: NightPalette.serif(
                    size: 12,
                    style: FontStyle.italic,
                    weight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 12),
                if (!session.onlineAsync)
                  _LampRow(
                    temper: session.draft.aiTemper,
                    locked: locked,
                    onPick: (t) =>
                        session.editDraft(session.draft.copyWith(aiTemper: t)),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final seats in const [2, 3, 4, 5, 6, 7, 8])
                      GoldPill(
                        key: Key('run-rules-seats-$seats'),
                        label: '$seats',
                        selected: n == seats,
                        onTap: locked
                            ? null
                            : () => session.setSetupCount(seats),
                      ),
                    for (final shape in RunRules.shapesFor(n))
                      GoldPill(
                        key: Key('run-rules-shape-${shape.name}'),
                        label: shape.padLabel(n),
                        selected: official.shape == shape,
                        onTap: locked ? null : () => session.setRunShape(shape),
                      ),
                    GoldPill(
                      key: const Key('run-rules-chairs'),
                      label: 'Count the chairs',
                      selected: false,
                      onTap: session.backToSetupFromRules,
                    ),
                  ],
                ),
                if (!session.onlineAsync) ...[
                  _ChairMix(
                    rules: session.draft,
                    locked: locked,
                    onAllHuman: () =>
                        session.editDraft(session.draft.withAllHuman()),
                    onFillLamp: () =>
                        session.editDraft(session.draft.withFillRestLamp()),
                    onToggle: (i) =>
                        session.editDraft(session.draft.toggleChairAi(i)),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  '${official.nightLine}\n\n'
                  'Play one card, place a chip on a matching open square, then draw. '
                  'A two-eyed jack sits any open square. A one-eyed jack lifts one unlocked opponent chip. '
                  'A dead card — both pictures already covered — may be exchanged once before you play. '
                  'A finished run locks. Official: one chip may serve two runs, and they share at most that chip. '
                  'Lamp plays her own chair. Cozy completes first; Sharp blocks harder.',
                  textAlign: TextAlign.center,
                  style: NightPalette.serif(
                    size: 13,
                    weight: FontWeight.w400,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            WalnutToken(
              label: 'PUT TRAY\nDOWN',
              onTap: session.putTheTrayDown,
              size: 104,
            ),
            const SizedBox(width: 18),
            WalnutToken(
              key: const Key('deal-me-in'),
              label: locked ? 'BACK TO\nTHE BOARD' : 'DEAL\nTHE BOARD',
              onTap: locked ? session.resumeMatch : session.dealMeIn,
              size: 104,
            ),
          ],
        ),
      ],
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 1)
      ..lineTo(size.width / 2, size.height - 1)
      ..lineTo(size.width, 1);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ChevronPainter oldDelegate) =>
      oldDelegate.color != color;
}
