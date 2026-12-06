import 'package:flutter/material.dart';

import '../../engine/house_rules.dart';
import '../../engine/run_board.dart';
import '../../engine/run_rules.dart';
import '../../persist/roster.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

/// Count the chairs, then name them. House rules stay one tap behind.
class SetupTablePage extends StatelessWidget {
  const SetupTablePage({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = size.shortestSide < 600;
    return FeltBackdrop(
      child: Material(
        type: MaterialType.transparency,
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
                    padding: EdgeInsets.fromLTRB(16, phone ? 44 : 48, 16, 12),
                    child: CreamCard(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                      child: session.setupStep == SetupStep.count
                          ? _CountStep(session: session, phone: phone)
                          : _NamesStep(session: session, phone: phone),
                    ),
                  ),
                ),
              ),
              if (session.stubSheet == 'friends-coming')
                _FriendsComing(onClose: session.hideStub),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountStep extends StatelessWidget {
  const _CountStep({required this.session, required this.phone});

  final TableSession session;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final n = session.draft.seatCount.clamp(2, 8);
    return Column(
      children: [
        Text(
          'HOW MANY CHAIRS',
          key: const Key('setup-count-title'),
          style: NightPalette.serif(size: 24, letterSpacing: 2.6),
        ),
        Text(
          '◆',
          style: TextStyle(
            color: NightPalette.brass.withValues(alpha: 0.85),
            fontSize: 12,
          ),
        ),
        Text(
          'Count first. Names next. Then we deal.',
          textAlign: TextAlign.center,
          style: NightPalette.serif(
            size: 13,
            style: FontStyle.italic,
            weight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 2; i <= 8; i++)
                      GoldPill(
                        key: Key('setup-count-$i'),
                        label: '$i',
                        selected: n == i,
                        onTap: () => session.setSetupCount(i),
                      ),
                  ],
                ),
                if (session.draft.runTable) ...[
                  const SizedBox(height: 14),
                  Text(
                    'How they sit',
                    style: NightPalette.serif(size: 14, letterSpacing: 1.1),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final shape in RunRules.shapesFor(n))
                        GoldPill(
                          key: Key('setup-run-shape-${shape.name}'),
                          label: shape.padLabel(n),
                          selected: session.draftRunRules.shape == shape,
                          onTap: () => session.setRunShape(shape),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const SizedBox(height: 14),
                  Text(
                    'How the board looks',
                    style: NightPalette.serif(size: 14, letterSpacing: 1.1),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final layout in const [
                        RunLayout.official,
                        RunLayout.shuffle,
                        RunLayout.mirror,
                        RunLayout.rotate,
                        RunLayout.lantern,
                      ])
                        GoldPill(
                          key: Key('setup-run-layout-${layout.name}'),
                          label: layout.padLabel,
                          selected: session.draftRunLayout == layout,
                          onTap: () => session.setRunLayout(layout),
                        ),
                      if (session.hasSavedRunPicture)
                        GoldPill(
                          key: const Key('setup-run-layout-custom'),
                          label: RunLayout.custom.padLabel,
                          selected: session.draftRunLayout == RunLayout.custom,
                          onTap: () => session.setRunLayout(RunLayout.custom),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    session.draftRunRules.nightLine,
                    key: const Key('setup-run-line'),
                    textAlign: TextAlign.center,
                    style: NightPalette.serif(
                      size: 12,
                      style: FontStyle.italic,
                      weight: FontWeight.w400,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'What kind of table',
                  style: NightPalette.serif(size: 14, letterSpacing: 1.1),
                ),
                const SizedBox(height: 8),
                GoldPill(
                  key: const Key('setup-kind-dice'),
                  label: 'Dice on this phone',
                  selected:
                      !session.draft.scorecardOnly && !session.draft.runTable,
                  onTap: () => session.setScorecardOnly(false),
                ),
                const SizedBox(height: 8),
                GoldPill(
                  key: const Key('setup-kind-scorecard'),
                  label: 'Scorecard · physical dice',
                  selected: session.draft.scorecardOnly,
                  onTap: () => session.setScorecardOnly(true),
                ),
                const SizedBox(height: 8),
                GoldPill(
                  key: const Key('setup-kind-run'),
                  label: 'Run · chips on the board',
                  selected: session.draft.runTable,
                  onTap: () => session.setRunTable(true),
                ),
                const SizedBox(height: 8),
                GoldPill(
                  key: const Key('setup-kind-friends'),
                  label: 'Friends · invite',
                  selected: false,
                  onTap: session.showFriendsComing,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        WalnutToken(
          key: const Key('setup-next'),
          label: 'NAME\nTHE CHAIRS',
          onTap: session.continueToNames,
          size: phone ? 108 : 112,
        ),
      ],
    );
  }
}

class _NamesStep extends StatelessWidget {
  const _NamesStep({required this.session, required this.phone});

  final TableSession session;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final rules = session.draft;
    final names = rules.playerNames;
    return Column(
      children: [
        Text(
          'WHO IS SITTING',
          key: const Key('setup-names-title'),
          style: NightPalette.serif(size: 24, letterSpacing: 2.6),
        ),
        Text(
          '◆',
          style: TextStyle(
            color: NightPalette.brass.withValues(alpha: 0.85),
            fontSize: 12,
          ),
        ),
        Text(
          rules.runTable
              ? (session.draftRunRules.partners
                    ? 'Name the humans. Partners share a color — opposite seats. Tap Lamp to seat her. Typing Lamp does not make a human Hand-to.'
                    : 'Name the humans. Tap Lamp to seat her. Typing Lamp does not make a human Hand-to.')
              : rules.scorecardOnly
              ? 'Name every chair around the physical table.'
              : 'Name the humans. Tap Lamp to seat her. Typing Lamp does not make a human Hand-to.',
          textAlign: TextAlign.center,
          style: NightPalette.serif(
            size: 13,
            style: FontStyle.italic,
            weight: FontWeight.w400,
          ),
        ),
        if (session.roster.recent.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Who’s been here — tap to sit them.',
            textAlign: TextAlign.center,
            style: NightPalette.serif(
              size: 12,
              letterSpacing: 0.4,
              weight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final p in session.roster.recent.take(12))
                if (p.id != ChairId.lamp)
                  GoldPill(
                    key: Key('setup-roster-${p.id}'),
                    label: p.name,
                    selected: rules.playerNames
                        .map((n) => n.toLowerCase())
                        .contains(p.name.toLowerCase()),
                    onTap: () => session.fillNextSeatFromRoster(p.name),
                  ),
            ],
          ),
        ],
        if (!rules.scorecardOnly) ...[
          const SizedBox(height: 10),
          Text(
            'LAMP MOOD — Cozy / Steady / Sharp',
            key: const Key('setup-lamp-mood-label'),
            textAlign: TextAlign.center,
            style: NightPalette.serif(
              size: 13,
              letterSpacing: 0.6,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            key: const Key('setup-lamp-mood'),
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final t in AiTemper.values)
                GoldPill(
                  key: Key('setup-ai-${t.name}'),
                  label: t.padLabel,
                  selected: rules.aiTemper == t,
                  onTap: () => session.editDraft(rules.copyWith(aiTemper: t)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: ListView(
            children: [
              for (var i = 0; i < rules.seatCount; i++)
                _SeatRow(
                  index: i,
                  name: names[i],
                  lamp: rules.seatIsAi(i),
                  teamHint: rules.runTable
                      ? session.draftRunRules.teamLabel(
                          session.draftRunRules.teamForSeat(i),
                        )
                      : null,
                  canLamp: !rules.scorecardOnly && i > 0,
                  youHint: i == 0 && session.profile.isComplete
                      ? session.profile.name
                      : null,
                  onName: (v) => session.setSeatName(i, v),
                  onLamp: () => session.toggleSetupLamp(i),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        GoldPill(
          key: const Key('setup-house-rules'),
          label: 'House rules',
          selected: false,
          onTap: session.openHouseFromSetup,
        ),
        const SizedBox(height: 10),
        WalnutToken(
          key: const Key('setup-deal'),
          label: rules.scorecardOnly
              ? 'OPEN\nTHE PAD'
              : rules.runTable
              ? 'DEAL\nTHE BOARD'
              : 'DEAL\nME IN',
          onTap: session.dealMeIn,
          size: phone ? 108 : 112,
        ),
      ],
    );
  }
}

class _SeatRow extends StatefulWidget {
  const _SeatRow({
    required this.index,
    required this.name,
    required this.lamp,
    required this.canLamp,
    required this.onName,
    required this.onLamp,
    this.youHint,
    this.teamHint,
  });

  final int index;
  final String name;
  final bool lamp;
  final bool canLamp;
  final String? youHint;
  final String? teamHint;
  final ValueChanged<String> onName;
  final VoidCallback onLamp;

  @override
  State<_SeatRow> createState() => _SeatRowState();
}

class _SeatRowState extends State<_SeatRow> {
  late final TextEditingController _ctrl;
  final _focus = FocusNode();
  var _touched = false;

  bool get _genericName {
    final n = widget.name.trim().toLowerCase();
    return n.isEmpty || n == 'you';
  }

  @override
  void initState() {
    super.initState();
    final hint = widget.youHint;
    final seed = hint != null && hint.isNotEmpty && _genericName
        ? hint
        : widget.name;
    _ctrl = TextEditingController(text: seed);
    if (hint != null && hint.isNotEmpty && _genericName) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _touched) return;
        widget.onName(hint);
      });
    }
  }

  @override
  void didUpdateWidget(covariant _SeatRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lamp != oldWidget.lamp && widget.lamp) {
      _touched = false;
      _ctrl.text = widget.name;
      return;
    }
    if (widget.name == _ctrl.text) return;
    if (_focus.hasFocus && _touched) {
      // A roster chip landed on this chair while a name was being typed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_touched) return;
        if (widget.name != _ctrl.text) widget.onName(_ctrl.text);
      });
      return;
    }
    _ctrl.text = widget.name;
  }

  @override
  void dispose() {
    _focus.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: widget.teamHint == null ? 28 : 78,
            child: Text(
              widget.teamHint == null
                  ? '${widget.index + 1}'
                  : '${widget.index + 1} ${widget.teamHint}',
              style: NightPalette.serif(size: 13, color: NightPalette.brass),
            ),
          ),
          Expanded(
            child: TextField(
              key: Key('setup-name-p${widget.index}'),
              controller: _ctrl,
              focusNode: _focus,
              enabled: !widget.lamp,
              onChanged: (v) {
                _touched = true;
                widget.onName(v);
              },
              style: NightPalette.serif(size: 16, weight: FontWeight.w600),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Name',
                hintStyle: NightPalette.serif(
                  size: 15,
                  weight: FontWeight.w400,
                  color: NightPalette.ink.withValues(alpha: 0.4),
                ),
                border: const UnderlineInputBorder(),
              ),
            ),
          ),
          if (widget.canLamp) ...[
            const SizedBox(width: 8),
            GoldPill(
              key: Key('setup-lamp-p${widget.index}'),
              label: widget.lamp ? 'Lamp' : 'Human',
              selected: widget.lamp,
              onTap: widget.onLamp,
            ),
          ],
        ],
      ),
    );
  }
}

class _FriendsComing extends StatelessWidget {
  const _FriendsComing({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClose,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: CreamCard(
                key: const Key('friends-coming'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Friends coming', style: NightPalette.serif(size: 26)),
                    const SizedBox(height: 8),
                    Text(
                      'Invite codes for a chair in another room sit here later. Tonight, deal pass-and-play or a scorecard on this phone.',
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(
                        size: 15,
                        weight: FontWeight.w400,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GoldPill(
                      label: 'Back to the chairs',
                      selected: true,
                      onTap: onClose,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
