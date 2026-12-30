import 'package:flutter/material.dart';

import '../../engine/house_rules.dart';
import '../../session/table_session.dart';
import '../settings/table_settings.dart';
import 'shelf_art.dart';
import 'shelf_model.dart';

Future<void> showShelfSetup(
  BuildContext context,
  TableSession session,
  ShelfEntry game,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return ShelfSetupSheet(session: session, game: game);
    },
  );
}

class ShelfSetupSheet extends StatefulWidget {
  const ShelfSetupSheet({super.key, required this.session, required this.game});

  final TableSession session;
  final ShelfEntry game;

  @override
  State<ShelfSetupSheet> createState() => _ShelfSetupSheetState();
}

class _ShelfSetupSheetState extends State<ShelfSetupSheet> {
  late int _seats;
  late Set<int> _lamps;
  late List<TextEditingController> _names;

  @override
  void initState() {
    super.initState();
    final game = widget.game;
    final saved = widget.session.rulesForShelf(game.id);
    _seats = saved.seatCount.clamp(game.minSeats, game.maxSeats);
    final remembered = widget.session.gameRules[game.id];
    _lamps = remembered == null
        ? {for (var i = 1; i < _seats; i++) i}
        : {
            for (final seat in remembered.resolvedAiSeats)
              if (seat > 0 && seat < _seats) seat,
          };
    final you = widget.session.profile.isComplete
        ? widget.session.profile.name
        : 'You';
    _names = [
      for (var i = 0; i < 8; i++)
        TextEditingController(
          text: remembered != null && i < remembered.seatNames.length
              ? remembered.seatNames[i]
              : (i == 0 ? you : ''),
        ),
    ];
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  void _setSeats(int n) {
    setState(() {
      _seats = n;
      _lamps = {for (var i = 1; i < n; i++) i};
    });
  }

  void _toggleSeat(int index) {
    if (index <= 0 || index >= _seats) return;
    setState(() {
      if (_lamps.contains(index)) {
        _lamps.remove(index);
      } else {
        _lamps.add(index);
      }
    });
  }

  Future<void> _start() async {
    final session = widget.session;
    await session.startShelfTable(
      gameId: widget.game.id,
      seats: _seats,
      mood: session.draft.aiTemper,
      lampSeats: _lamps,
      seatNames: [for (var i = 0; i < _seats; i++) _names[i].text],
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _sameAgain() async {
    final session = widget.session;
    final saved = session.gameRules[widget.game.id];
    if (saved == null) {
      await _start();
      return;
    }
    final seats = saved.seatCount.clamp(
      widget.game.minSeats,
      widget.game.maxSeats,
    );
    await session.startShelfTable(
      gameId: widget.game.id,
      seats: seats,
      mood: saved.aiTemper,
      lampSeats: {
        for (final seat in saved.resolvedAiSeats)
          if (seat > 0 && seat < seats) seat,
      },
      seatNames: [
        for (var i = 0; i < seats; i++)
          i < saved.seatNames.length ? saved.seatNames[i] : '',
      ],
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final game = widget.game;
    final height = MediaQuery.sizeOf(context).height;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final rules = session.draft;
        final you = session.profile.isComplete ? session.profile.name : 'You';
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.94),
            child: Material(
              color: const Color(0xFFF8EEDB),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: SizedBox(
                key: const Key('shelf-setup-sheet'),
                height: height * 0.92,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                        children: [
                          Center(
                            child: Container(
                              width: 44,
                              height: 5,
                              decoration: BoxDecoration(
                                color: const Color(0xFFC4AD86),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _HeadArt(id: game.id),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      game.name,
                                      style: const TextStyle(
                                        fontFamily: 'Playfair',
                                        fontSize: 28,
                                        fontWeight: FontWeight.w600,
                                        color: ShelfColors.ink,
                                        height: 1.05,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _blurb(game, rules),
                                      style: const TextStyle(
                                        fontFamily: 'Outfit',
                                        fontSize: 14,
                                        color: ShelfColors.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                key: const Key('table-settings'),
                                onPressed: () =>
                                    showTableSettings(context, session),
                                child: const Text('Settings'),
                              ),
                              IconButton(
                                key: const Key('shelf-setup-close'),
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.close,
                                  color: ShelfColors.ink,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0x145A4532),
                                  minimumSize: const Size(44, 44),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const _Label('Players'),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (
                                var n = game.minSeats;
                                n <= game.maxSeats;
                                n++
                              ) ...[
                                if (n != game.minSeats)
                                  const SizedBox(width: 6),
                                Expanded(
                                  child: _CountChip(
                                    n: n,
                                    selected: _seats == n,
                                    onTap: () => _setSeats(n),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              const _Label('Seats'),
                              const Spacer(),
                              Flexible(
                                child: Text(
                                  shelfSeatSummary(_seats, _lamps),
                                  textAlign: TextAlign.right,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Outfit',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ShelfColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < _seats; i++)
                                _SeatChip(
                                  index: i,
                                  you: you,
                                  lamp: i > 0 && _lamps.contains(i),
                                  onTap: () => _toggleSeat(i),
                                ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.only(top: 7),
                            child: Text(
                              'Tap a seat to hand it to someone at the table.',
                              style: TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 13,
                                color: Color(0xFF6A5440),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const _Label('Names'),
                          const SizedBox(height: 8),
                          for (var i = 0; i < _seats; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: TextField(
                                key: Key('shelf-name-$i'),
                                controller: _names[i],
                                readOnly: i > 0 && _lamps.contains(i),
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF3D2A1C),
                                ),
                                decoration: InputDecoration(
                                  labelText: i == 0
                                      ? 'Your name'
                                      : (_lamps.contains(i)
                                            ? 'Lamp'
                                            : 'Seat ${i + 1}'),
                                  filled: true,
                                  fillColor: ShelfColors.paper,
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: ShelfColors.brass,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFD9C49C),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: ShelfColors.brass,
                                      width: 1.6,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          const _Label('AI mood'),
                          const SizedBox(height: 8),
                          Container(
                            key: const Key('shelf-mood-bar'),
                            height: 52,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4A2E18),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: ShelfColors.brass),
                            ),
                            child: Row(
                              children: [
                                for (final temper in AiTemper.values)
                                  Expanded(
                                    child: _MoodChip(
                                      temper: temper,
                                      selected: rules.aiTemper == temper,
                                      onTap: () => session.tuneShelf(
                                        game.id,
                                        rules.copyWith(aiTemper: temper),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            shelfMoodLine(rules.aiTemper),
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 13,
                              color: Color(0xFF6A5440),
                            ),
                          ),
                          if (game.id == 'farkle') ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final n in const [5000, 10000, 20000])
                                  _TinyChoice(
                                    key: Key('shelf-playto-$n'),
                                    label: n == 5000
                                        ? '5,000'
                                        : n == 10000
                                        ? '10,000'
                                        : '20,000',
                                    selected: rules.playTo == n,
                                    onTap: () => widget.session.tuneShelf(
                                      'farkle',
                                      rules.copyWith(playTo: n),
                                    ),
                                  ),
                                _TinyChoice(
                                  key: const Key('shelf-rules-official'),
                                  label: 'Official',
                                  selected:
                                      rules.playTo == 10000 &&
                                      rules.onTheBoard == 500,
                                  onTap: () => widget.session.tuneShelf(
                                    'farkle',
                                    HouseRules.official.copyWith(
                                      mode: PlayMode.passAndPlay,
                                      humanCount: _seats,
                                      aiSeats: const [],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (game.id == 'run') ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final picture in const [
                                  'official',
                                  'shuffle',
                                  'lantern',
                                ])
                                  _TinyChoice(
                                    key: Key('shelf-layout-$picture'),
                                    label: picture,
                                    selected:
                                        (rules.runLayout.isEmpty
                                            ? 'official'
                                            : rules.runLayout) ==
                                        picture,
                                    onTap: () => widget.session.tuneShelf(
                                      'run',
                                      rules.copyWith(
                                        runLayout: picture,
                                        runTable: true,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          _RulesBlock(
                            preset: shelfPresetLabel(session.preset),
                            line: game.id == 'go-fish'
                                ? 'Books of four · draw if your hand is empty'
                                : game.id == 'run'
                                ? shelfRunRulesLine(_seats, rules.runLayout)
                                : shelfRulesLine(rules),
                            onEdit: () {
                              if (game.id == 'run') {
                                session.setRunTable(true);
                              } else if (game.id == 'farkle') {
                                session.setRunTable(false);
                                session.setScorecardOnly(false);
                              }
                              Navigator.of(context).pop();
                              session.openHouseFromShelf();
                            },
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                      child: Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: OutlinedButton(
                              key: const Key('shelf-same-again'),
                              onPressed: _sameAgain,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1B4332),
                                side: const BorderSide(
                                  color: Color(0xFF1B4332),
                                  width: 1.4,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Same players again',
                                style: TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFF2F5A3F),
                                    Color(0xFF1D3A28),
                                  ],
                                ),
                                border: Border.all(color: ShelfColors.brass),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0xFF10231A),
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: TextButton(
                                key: const Key('shelf-start'),
                                onPressed: _start,
                                style: TextButton.styleFrom(
                                  foregroundColor: ShelfColors.ivory,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  'Start ${game.name}',
                                  style: const TextStyle(
                                    fontFamily: 'Playfair',
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _blurb(ShelfEntry game, HouseRules rules) {
    return switch (game.id) {
      'farkle' => 'Six dice. First to ${_comma(rules.playTo)} wins.',
      'run' => 'Five chips in a row.',
      'go-fish' => 'Ask for a rank you hold. Four make a book.',
      _ => game.blurb ?? game.meta,
    };
  }

  String _comma(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }
}

class _HeadArt extends StatelessWidget {
  const _HeadArt({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [Color(0xFF8A5A35), Color(0xFF4A2C18)],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: const Color(0xFF1F3D2D),
          child: id == 'go-fish'
              ? const SizedBox(width: 48, height: 48, child: GoFishArt())
              : id == 'run'
              ? const SizedBox(
                  width: 48,
                  height: 48,
                  child: RunArt(compact: true),
                )
              : const SizedBox(
                  width: 48,
                  height: 48,
                  child: FarkleArt(compact: true),
                ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontFamily: 'Outfit',
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.3,
        color: ShelfColors.kicker,
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.n,
    required this.selected,
    required this.onTap,
  });

  final int n;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFF1B4332) : ShelfColors.paper,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('shelf-count-$n'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? ShelfColors.brass : const Color(0xFFD9C49C),
                width: selected ? 2 : 1,
              ),
            ),
            child: Text(
              '$n',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: selected ? ShelfColors.ivory : const Color(0xFF3A2A1C),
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
    required this.index,
    required this.you,
    required this.lamp,
    required this.onTap,
  });

  final int index;
  final String you;
  final bool lamp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = index == 0 ? 'You' : (lamp ? 'Lamp' : _humanName(index));
    final sub = index == 0 ? you : (lamp ? 'AI seat' : 'At the table');
    final initial = index == 0 ? _youInitial(you) : title.substring(0, 1);
    return Material(
      color: ShelfColors.paper,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('shelf-seat-$index'),
        onTap: index == 0 ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 108,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: index == 0 ? ShelfColors.brass : const Color(0xFFD9C49C),
              width: index == 0 ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: lamp ? const Color(0xFF24452F) : null,
                  gradient: lamp
                      ? null
                      : const LinearGradient(
                          colors: [ShelfColors.brassLite, Color(0xFFA97C34)],
                        ),
                ),
                child: lamp
                    ? const LampMark(size: 18)
                    : Text(
                        initial,
                        style: const TextStyle(
                          fontFamily: 'Playfair',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: ShelfColors.ink,
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ShelfColors.ink,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      sub,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 12,
                        color: Color(0xFF6A5440),
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _youInitial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'you') return 'Y';
    return trimmed.substring(0, 1).toUpperCase();
  }

  String _humanName(int index) {
    const names = HouseRules.passSeatNames;
    if (index < names.length) return names[index];
    return 'Chair ${index + 1}';
  }
}

class _TinyChoice extends StatelessWidget {
  const _TinyChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? const Color(0xFF1B4332) : ShelfColors.paper,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? ShelfColors.brass : const Color(0xFFD9C49C),
                width: selected ? 2 : 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? ShelfColors.ivory : ShelfColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.temper,
    required this.selected,
    required this.onTap,
  });

  final AiTemper temper;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? ShelfColors.paper : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('shelf-mood-${temper.name}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            alignment: Alignment.center,
            decoration: selected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ShelfColors.brass),
                  )
                : null,
            child: Text(
              temper.padLabel,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: selected ? ShelfColors.ink : ShelfColors.ivory,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulesBlock extends StatelessWidget {
  const _RulesBlock({
    required this.preset,
    required this.line,
    required this.onEdit,
  });

  final String preset;
  final String line;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 14),
      decoration: BoxDecoration(
        color: ShelfColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD9C49C)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _Label('House rules'),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  preset,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Playfair',
                    fontStyle: FontStyle.italic,
                    fontSize: 15,
                    color: ShelfColors.rule,
                  ),
                ),
              ),
              TextButton(
                key: const Key('shelf-rules-edit'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onEdit,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Edit',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF24452F),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: Color(0xFF24452F),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Text(
            line,
            style: const TextStyle(
              fontFamily: 'Outfit',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF3A2A1C),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
