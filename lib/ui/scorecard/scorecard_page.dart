import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/score_copy.dart';
import '../../engine/scorecard.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../help/help_sheet.dart';
import '../widgets/plaques.dart';
import '../settings/table_settings.dart';
import '../widgets/table_stage.dart';

/// Warm pad for a physical Farkle table. Chips fill a turn; POST writes it.
class ScorecardPage extends StatefulWidget {
  const ScorecardPage({super.key, required this.session});

  final TableSession session;

  @override
  State<ScorecardPage> createState() => _ScorecardPageState();
}

enum _ArmedFarkle { plain, sixDie }

class _ScorecardPageState extends State<ScorecardPage> {
  final _amount = TextEditingController();
  _ArmedFarkle? _armed;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int get _typed {
    final n = int.tryParse(_amount.text.replaceAll(',', ''));
    return n == null || n <= 0 ? 0 : n;
  }

  void _addChip(int n) {
    _armed = null;
    final next = _typed + n;
    _amount.text = '$next';
    _amount.selection = TextSelection.collapsed(offset: _amount.text.length);
    setState(() {});
  }

  void _clearPending() {
    _armed = null;
    _amount.clear();
    setState(() {});
  }

  void _armFarkle(_ArmedFarkle kind) {
    _armed = kind;
    _amount.clear();
    setState(() {});
  }

  Future<void> _post() async {
    final armed = _armed;
    if (armed != null) {
      await widget.session.skipScorecardSeat(
        sixDie: armed == _ArmedFarkle.sixDie,
      );
      _armed = null;
      _amount.clear();
      if (mounted) setState(() {});
      return;
    }
    final n = _typed;
    if (n <= 0) return;
    await widget.session.postScorecard(n);
    _amount.clear();
    if (mounted) setState(() {});
  }

  Future<void> _rename(int index) async {
    final card = widget.session.scorecard;
    if (card == null || index < 0 || index >= card.players.length) return;
    final current = widget.session.labelFor(card.players[index]);
    final next = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(
        title: 'Rename this chair',
        initial: current,
        fieldKey: const Key('scorecard-rename-field'),
        saveKey: const Key('scorecard-rename-save'),
      ),
    );
    if (next == null) return;
    await widget.session.renameScorecardSeat(index, next);
  }

  Future<void> _editTurn(int index) async {
    final card = widget.session.scorecard;
    if (card == null || index < 0 || index >= card.log.length) return;
    final turn = card.log[index];
    if (turn.mark == ScorecardMark.farkle) {
      final drop = await showDialog<bool>(
        context: context,
        builder: (context) => _ConfirmDialog(
          title: 'Drop this Farkle?',
          body: '${turn.name} · Farkle comes off the pad.',
          confirm: 'Delete',
          confirmKey: const Key('scorecard-edit-delete'),
        ),
      );
      if (drop == true) await widget.session.deleteScorecardTurn(index);
      return;
    }
    final edited = await showDialog<_TurnEdit>(
      context: context,
      builder: (context) => _EditScoreDialog(points: turn.points),
    );
    if (edited == null) return;
    if (edited.delete) {
      await widget.session.deleteScorecardTurn(index);
    } else if (edited.points != null) {
      await widget.session.editScorecardTurn(index, edited.points!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final card = session.scorecard;
    if (card == null) return const SizedBox.shrink();
    final pad = MediaQuery.paddingOf(context);
    final phone = MediaQuery.sizeOf(context).shortestSide < 600;
    final actor = card.actor;
    final typed = _typed;
    final next = card.previewTotal(typed);

    return RoomAtmosphere(
      landscape:
          MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height,
      dim: session.lampDim,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 8, 12, pad.bottom + 8),
                child: Column(
                  children: [
                    const SizedBox(height: 44),
                    CreamSlip(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                      child: Column(
                        children: [
                          Text(
                            'SCORECARD  ·  FIRST TO ${ScoreCopy.comma(card.rules.playTo)}',
                            key: const Key('scorecard-title'),
                            textAlign: TextAlign.center,
                            style: NightPalette.inkOnCream(
                              size: 11,
                              letterSpacing: 1.3,
                            ),
                          ),
                          Text(
                            card.isOver
                                ? (card.isTie
                                      ? 'They share the pad'
                                      : '${_label(session, card.winnerId)} takes the pad')
                                : card.inFinalRound
                                ? 'Last round · ${_label(session, actor.id)}'
                                : _label(session, actor.id),
                            textAlign: TextAlign.center,
                            style: NightPalette.inkOnCream(
                              size: phone ? 22 : 20,
                              weight: FontWeight.w700,
                            ),
                          ),
                          if (!card.isOver) ...[
                            Text(
                              key: const Key('scorecard-total'),
                              ScoreCopy.comma(actor.score),
                              style: NightPalette.inkOnCream(
                                size: phone ? 40 : 36,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: phone ? 52 : 52,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (var i = 0; i < card.players.length; i++)
                            _SeatChip(
                              key: Key('scorecard-row-${card.players[i].id}'),
                              name: session.labelFor(card.players[i]),
                              score: card.players[i].score,
                              active:
                                  card.players[i].id == actor.id &&
                                  !card.isOver,
                              onTap: () => _rename(i),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: card.log.isEmpty
                          ? Center(
                              child: Text(
                                'The turn log is empty. First chair posts.',
                                textAlign: TextAlign.center,
                                style: NightPalette.ivoryOnWalnut(
                                  size: 14,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            )
                          : ListView.builder(
                              key: const Key('scorecard-log'),
                              itemCount: card.log.length,
                              itemBuilder: (context, i) {
                                final index = card.log.length - 1 - i;
                                final t = card.log[index];
                                return _LogSlip(
                                  key: Key('scorecard-log-$index'),
                                  turn: t,
                                  onTap: () => _editTurn(index),
                                );
                              },
                            ),
                    ),
                    if (!card.isOver) ...[
                      Text(
                        'Enter this turn',
                        style: NightPalette.ivoryOnWalnut(
                          size: 14,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('scorecard-amount'),
                        controller: _amount,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        textAlign: TextAlign.center,
                        style: NightPalette.inkOnCream(
                          size: phone ? 32 : 30,
                          weight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Your score',
                          hintStyle: NightPalette.inkOnCream(
                            size: 20,
                            weight: FontWeight.w400,
                          ).copyWith(color: const Color(0xFF4A3A28)),
                          filled: true,
                          fillColor: NightPalette.paper,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: NightPalette.brass,
                              width: 1.4,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: NightPalette.brass,
                              width: 1.4,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFFE8D5A3),
                              width: 2,
                            ),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _post(),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        typed > 0
                            ? '${_label(session, actor.id)}  '
                                  '${ScoreCopy.comma(actor.score)} + '
                                  '${ScoreCopy.comma(typed)}  →  '
                                  '${ScoreCopy.comma(next)}'
                            : _armed == null
                            ? 'Chips fill this turn. Nothing posts until POST.'
                            : _armed == _ArmedFarkle.sixDie
                            ? 'Six-die Farkle · tap POST to confirm'
                            : 'Farkle · tap POST to confirm',
                        key: typed > 0 ? const Key('scorecard-preview') : null,
                        textAlign: TextAlign.center,
                        style: NightPalette.ivoryOnWalnut(
                          size: 13,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const Key('scorecard-clear'),
                          onPressed: _clearPending,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            foregroundColor: NightPalette.ivory,
                          ),
                          child: Text(
                            'Clear',
                            style: NightPalette.ivoryOnWalnut(
                              size: 16,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        key: const Key('scorecard-chips'),
                        children: [
                          for (final n in const [50, 100, 300, 500, 1000, 1500])
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: n == 1500 ? 0 : 4,
                                ),
                                child: _ScoreChip(
                                  key: Key('scorecard-tap-$n'),
                                  label: ScoreCopy.comma(n),
                                  onTap: () => _addChip(n),
                                  wide: true,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: BankPlaque(
                              key: const Key('scorecard-post'),
                              label: 'POST',
                              amount: typed > 0 ? ScoreCopy.comma(next) : null,
                              enabled: typed > 0 || _armed != null,
                              height: 72,
                              onTap: _post,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _UndoButton(
                            enabled: card.canUndo,
                            onTap: session.undoScorecard,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              children: [
                                _ScoreChip(
                                  key: const Key('scorecard-zero'),
                                  label: 'Farkle · 0',
                                  onTap: () => _armFarkle(_ArmedFarkle.plain),
                                  wide: true,
                                  selected: _armed == _ArmedFarkle.plain,
                                ),
                                const SizedBox(height: 8),
                                _ScoreChip(
                                  key: const Key('scorecard-six-die'),
                                  label: 'Six-die Farkle',
                                  onTap: () => _armFarkle(_ArmedFarkle.sixDie),
                                  wide: true,
                                  selected: _armed == _ArmedFarkle.sixDie,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      if (card.canUndo)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _UndoButton(
                            enabled: true,
                            onTap: session.undoScorecard,
                          ),
                        ),
                      Text(
                        'Saved on this phone. Deal again from the tray.',
                        textAlign: TextAlign.center,
                        style: NightPalette.ivoryOnWalnut(size: 13),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          WalnutToken(
                            label: 'CLEAR\nTABLE',
                            onTap: session.clearTable,
                            size: 88,
                          ),
                          const SizedBox(width: 16),
                          WalnutToken(
                            key: const Key('scorecard-again'),
                            label: 'DEAL\nAGAIN',
                            onTap: session.dealMeIn,
                            size: 88,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              top: pad.top + 6,
              child: Row(
                key: const Key('scorecard-rail'),
                children: [
                  WayfindPlaque(
                    key: const Key('leave-table'),
                    label: 'LEAVE',
                    mark: RailMark.leave,
                    compact: true,
                    showMark: false,
                    onTap: session.goBack,
                  ),
                  const SizedBox(width: 8),
                  TableChrome(session: session),
                  const Spacer(),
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
                    key: const Key('hall-play'),
                    label: 'HALL',
                    mark: RailMark.hall,
                    compact: true,
                    showMark: false,
                    onTap: session.openHall,
                  ),
                  const SizedBox(width: 4),
                  WayfindPlaque(
                    key: const Key('needle-plaque'),
                    label: 'NEEDLE',
                    mark: RailMark.score,
                    compact: true,
                    showMark: false,
                    onTap: session.toggleNeedle,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 8,
              top: pad.top + 58,
              child: WayfindPlaque(
                key: const Key('new-game'),
                label: 'NEW',
                mark: RailMark.back,
                compact: true,
                onTap: session.askNewGame,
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

  String _label(TableSession session, String? id) {
    final card = session.scorecard;
    if (card == null || id == null) return 'Someone';
    for (final p in card.players) {
      if (p.id == id) return session.labelFor(p);
    }
    return id;
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({
    super.key,
    required this.label,
    required this.onTap,
    this.wide = false,
    this.selected = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool wide;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFE8D5A3) : NightPalette.paper,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
          child: Container(
            width: wide ? double.infinity : null,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 2 : 14,
              vertical: wide ? 10 : 12,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? const Color(0xFF8F6A2C) : NightPalette.brass,
                width: selected ? 2 : 1.3,
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: NightPalette.inkOnCream(
                size: wide ? 13 : 16,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: const Color(0xFF4A2C18),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('scorecard-undo'),
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 72, minHeight: 48),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: NightPalette.brass, width: 1.4),
              ),
              child: Text(
                'UNDO',
                style: NightPalette.ivoryOnWalnut(
                  size: 16,
                  weight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeatChip extends StatelessWidget {
  const _SeatChip({
    super.key,
    required this.name,
    required this.score,
    required this.active,
    required this.onTap,
  });

  final String name;
  final int score;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: active ? const Color(0xE8E8D5A3) : const Color(0xCC2A1A10),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: active ? NightPalette.brass : const Color(0x66C9A24A),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    style: NightPalette.serif(
                      size: 15,
                      weight: FontWeight.w700,
                      color: active ? NightPalette.ink : NightPalette.ivory,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    ScoreCopy.comma(score),
                    style: NightPalette.serif(
                      size: 22,
                      weight: FontWeight.w700,
                      color: active ? NightPalette.ink : NightPalette.ivory,
                    ),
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

class _LogSlip extends StatelessWidget {
  const _LogSlip({super.key, required this.turn, required this.onTap});

  final ScorecardTurn turn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final farkle = turn.mark == ScorecardMark.farkle;
    final line = farkle
        ? (turn.sixDie
              ? '${turn.name}  ·  a six-die Farkle'
              : '${turn.name}  ·  Farkle')
        : '${turn.name}  +${ScoreCopy.comma(turn.points)}  →  '
              '${ScoreCopy.comma(turn.runningTotal)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: FeltSlip(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Text(
                line,
                style: NightPalette.ivoryOnWalnut(size: 15, letterSpacing: 0.2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TurnEdit {
  const _TurnEdit.points(this.points) : delete = false;
  const _TurnEdit.delete() : delete = true, points = null;

  final bool delete;
  final int? points;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.initial,
    required this.fieldKey,
    required this.saveKey,
  });

  final String title;
  final String initial;
  final Key fieldKey;
  final Key saveKey;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: NightPalette.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: NightPalette.brass, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: NightPalette.inkOnCream(size: 20)),
            const SizedBox(height: 12),
            TextField(
              key: widget.fieldKey,
              controller: _ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: NightPalette.inkOnCream(size: 20, weight: FontWeight.w700),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Name',
              ),
              onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: TextButton(
                key: widget.saveKey,
                onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
                child: Text(
                  'Save name',
                  style: NightPalette.inkOnCream(
                    size: 16,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.title,
    required this.body,
    required this.confirm,
    required this.confirmKey,
  });

  final String title;
  final String body;
  final String confirm;
  final Key confirmKey;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: NightPalette.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: NightPalette.brass, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: NightPalette.inkOnCream(size: 20)),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: NightPalette.inkOnCream(size: 15),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              width: double.infinity,
              child: TextButton(
                key: confirmKey,
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  confirm,
                  style: NightPalette.inkOnCream(
                    size: 16,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditScoreDialog extends StatefulWidget {
  const _EditScoreDialog({required this.points});

  final int points;

  @override
  State<_EditScoreDialog> createState() => _EditScoreDialogState();
}

class _EditScoreDialogState extends State<_EditScoreDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: '${widget.points}',
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: NightPalette.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: NightPalette.brass, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Edit this score', style: NightPalette.inkOnCream(size: 20)),
            const SizedBox(height: 12),
            TextField(
              key: const Key('scorecard-edit-field'),
              controller: _ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: NightPalette.inkOnCream(size: 28, weight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              width: double.infinity,
              child: TextButton(
                key: const Key('scorecard-edit-save'),
                onPressed: () {
                  final n = int.tryParse(_ctrl.text) ?? 0;
                  if (n <= 0) return;
                  Navigator.of(context).pop(_TurnEdit.points(n));
                },
                child: Text(
                  'Save score',
                  style: NightPalette.inkOnCream(
                    size: 16,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            TextButton(
              key: const Key('scorecard-edit-delete'),
              onPressed: () =>
                  Navigator.of(context).pop(const _TurnEdit.delete()),
              child: Text('Delete', style: NightPalette.inkOnCream(size: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
