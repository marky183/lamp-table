import 'package:flutter/material.dart';

import '../../audio/table_audio.dart';
import '../../session/table_session.dart';
import '../help/help_sheet.dart';
import 'shelf_art.dart';
import 'shelf_model.dart';
import 'shelf_pins_sheet.dart';
import '../settings/table_settings.dart';
import 'shelf_setup_sheet.dart';

/// Phone-first scaled shelf. Home for the title and the room.
class ScaledShelfPage extends StatefulWidget {
  const ScaledShelfPage({super.key, required this.session, this.clock});

  final TableSession session;
  final DateTime Function()? clock;

  @override
  State<ScaledShelfPage> createState() => _ScaledShelfPageState();
}

class _ScaledShelfPageState extends State<ScaledShelfPage> {
  ShelfFilter _filter = ShelfFilter.all;
  bool _comingOpen = false;

  DateTime get _now => widget.clock?.call() ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final size = MediaQuery.sizeOf(context);
        final wide = size.width >= 900;
        final scroll = SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: _scroll(context, wide),
            ),
          ),
        );
        return Material(
          color: ShelfColors.feltDeep,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ShelfColors.feltTop,
                  ShelfColors.feltMid,
                  ShelfColors.feltDeep,
                ],
                stops: [0, 0.45, 1],
              ),
            ),
            child: Stack(
              children: [
                wide
                    ? Row(
                        children: [
                          _ShelfRail(session: widget.session),
                          Expanded(child: scroll),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(child: scroll),
                          _TabBar(session: widget.session),
                        ],
                      ),
                if (widget.session.helpOpen) HelpSheet(session: widget.session),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _scroll(BuildContext context, bool wide) {
    final session = widget.session;
    final pins = session.shelfPins;
    final resume = shelfResumeOf(session);
    final grid = shelfGrid(_filter, pins);
    final pinned = [
      for (final id in pins)
        if (shelfById(id) case final entry?)
          if (entry.pinnable) entry,
    ];
    final coming = shelfComingFor(_filter);
    final felt = [
      for (final entry in pinned)
        if (!entry.utility) entry,
    ];
    final pads = [
      for (final entry in pinned)
        if (entry.utility) entry,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      children: [
        _Header(session: session),
        const SizedBox(height: 2),
        _Greeting(now: _now, name: session.profile.name),
        const SizedBox(height: 8),
        _Chips(
          selected: _filter,
          onSelect: (next) => setState(() => _filter = next),
        ),
        if (resume != null && _filter == ShelfFilter.all) ...[
          const SizedBox(height: 8),
          _ContinueBanner(
            resume: resume,
            onResume: () => session.resumeGame(resume.gameId),
          ),
        ],
        if (_filter == ShelfFilter.all && wide)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _YourTable(
                    entries: felt,
                    onPlay: (entry) => _open(context, entry),
                    onEditPins: () => showShelfPins(context, session),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in pads) ...[
                        _ScorecardCard(onOpen: () => _open(context, entry)),
                        const SizedBox(height: 12),
                      ],
                      _More(
                        filter: _filter,
                        grid: grid,
                        pins: pins,
                        coming: coming,
                        wide: true,
                        comingOpen: _comingOpen,
                        onToggleComing: () =>
                            setState(() => _comingOpen = !_comingOpen),
                        onOpen: (entry) => _open(context, entry),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else ...[
          if (_filter == ShelfFilter.all)
            _YourTable(
              entries: pinned,
              onPlay: (entry) => _open(context, entry),
              onEditPins: () => showShelfPins(context, session),
            ),
          _More(
            filter: _filter,
            grid: grid,
            pins: pins,
            coming: coming,
            wide: wide,
            comingOpen: _comingOpen,
            onToggleComing: () => setState(() => _comingOpen = !_comingOpen),
            onOpen: (entry) => _open(context, entry),
          ),
        ],
      ],
    );
  }

  void _open(BuildContext context, ShelfEntry entry) {
    final session = widget.session;
    if (entry.utility || entry.id == 'scorecard') {
      if (!session.profile.isComplete) {
        session.sitDown(scorecardPad: true);
      } else {
        session.openScorecardSetup();
      }
      return;
    }
    if (!entry.live || entry.sample) return;
    showShelfSetup(context, session, entry);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final initial = session.profile.isComplete
        ? session.profile.name.substring(0, 1).toUpperCase()
        : '';
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          const LampMark(size: 26),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Lamp Table',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Playfair',
                fontSize: 27,
                fontWeight: FontWeight.w600,
                color: Color(0xFFF6E9CC),
                letterSpacing: 0.2,
                shadows: [
                  Shadow(color: Color(0x66000000), offset: Offset(0, 1)),
                ],
              ),
            ),
          ),
          _RoundButton(
            key: const Key('sound-toggle'),
            label: session.soundOn ? 'Sound on' : 'Sound off',
            onTap: session.toggleSpeaker,
            child: SoundMark(on: session.soundOn),
          ),
          const SizedBox(width: 8),
          _RoundButton(
            key: const Key('shelf-settings'),
            label: 'Settings',
            onTap: () => showTableSettings(context, session),
            child: const Icon(
              Icons.settings_outlined,
              color: Color(0xFFF3E7CF),
              size: 22,
            ),
          ),
          const SizedBox(width: 8),
          _RoundButton(
            key: const Key('shelf-avatar'),
            label: 'Profile',
            filled: true,
            onTap: session.openProfile,
            child: Text(
              initial.isEmpty ? '·' : initial,
              style: const TextStyle(
                fontFamily: 'Playfair',
                fontWeight: FontWeight.w700,
                fontSize: 19,
                color: ShelfColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: filled ? null : const Color(0x14F3E7CF),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Ink(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: filled
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [ShelfColors.brassLite, Color(0xFFA97C34)],
                    )
                  : null,
              border: filled
                  ? null
                  : Border.all(color: const Color(0x24F3E7CF)),
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.now, required this.name});

  final DateTime now;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: shelfGreeting(now, name),
        style: const TextStyle(
          fontFamily: 'Playfair',
          fontStyle: FontStyle.italic,
          fontSize: 17,
          color: ShelfColors.greet,
        ),
        children: const [
          TextSpan(text: ' '),
          TextSpan(
            text: 'Pull up a chair.',
            style: TextStyle(color: ShelfColors.greetDim),
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.selected, required this.onSelect});

  final ShelfFilter selected;
  final ValueChanged<ShelfFilter> onSelect;

  static const _labels = {
    ShelfFilter.all: 'All',
    ShelfFilter.dice: 'Dice',
    ShelfFilter.cards: 'Cards',
    ShelfFilter.board: 'Board',
    ShelfFilter.kids: 'Kids',
  };

  List<ShelfFilter> get filters => [
    for (final filter in ShelfFilter.values)
      if (shelfFilterVisible(filter)) filter,
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Stack(
        children: [
          ListView.separated(
            key: const Key('shelf-chips'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 36),
            itemCount: filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final filter = filters[index];
              final on = filter == selected;
              return Semantics(
                button: true,
                selected: on,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: Key('shelf-chip-${filter.name}'),
                    onTap: () => onSelect(filter),
                    borderRadius: BorderRadius.circular(22),
                    child: Ink(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: on
                              ? const [ShelfColors.brassLite, ShelfColors.brass]
                              : const [Color(0xD96B4226), Color(0xD94A2C18)],
                        ),
                        border: Border.all(
                          color: on
                              ? ShelfColors.brassDeep
                              : const Color(0x80C9A25A),
                        ),
                        boxShadow: [
                          if (on)
                            const BoxShadow(
                              color: ShelfColors.brassDeep,
                              offset: Offset(0, 2),
                            ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _labels[filter]!,
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: on
                                ? ShelfColors.ink
                                : const Color(0xFFF3E7CF),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const Positioned(
            key: Key('shelf-chip-fade'),
            right: 0,
            top: 0,
            bottom: 0,
            width: 36,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0x0022402F), Color(0xFF1C382A)],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueBanner extends StatelessWidget {
  const _ContinueBanner({required this.resume, required this.onResume});

  final ShelfResume resume;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('shelf-continue'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF6EAD0), Color(0xFFE6D3AD)],
        ),
        border: Border.all(color: ShelfColors.brass),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: const SizedBox(
              width: 64,
              height: 64,
              child: FarkleArt(compact: true),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: ShelfColors.liveDot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        resume.kicker,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ShelfColors.kicker,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  resume.title,
                  style: const TextStyle(
                    fontFamily: 'Playfair',
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                    color: ShelfColors.ink,
                    height: 1.15,
                  ),
                ),
                Text(
                  resume.score,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 13.5,
                    color: Color(0xFF4A3626),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('shelf-resume'),
              onTap: onResume,
              borderRadius: BorderRadius.circular(16),
              child: Ink(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [ShelfColors.brassLite, ShelfColors.brass],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: ShelfColors.brassDeep,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_arrow, color: ShelfColors.ink, size: 22),
                    Text(
                      'Resume',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: ShelfColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _YourTable extends StatelessWidget {
  const _YourTable({
    required this.entries,
    required this.onPlay,
    required this.onEditPins,
  });

  final List<ShelfEntry> entries;
  final ValueChanged<ShelfEntry> onPlay;
  final VoidCallback onEditPins;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionRow(
          title: 'Your table',
          trailing: TextButton(
            key: const Key('shelf-edit-pins'),
            onPressed: onEditPins,
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            child: const Text(
              'Edit pins',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ShelfColors.link,
              ),
            ),
          ),
        ),
        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Pin a game to keep it on the table.',
              style: TextStyle(
                fontFamily: 'Playfair',
                fontStyle: FontStyle.italic,
                color: ShelfColors.greetDim,
                fontSize: 14,
              ),
            ),
          ),
        for (final entry in entries) ...[
          if (entry.utility)
            _ScorecardCard(onOpen: () => onPlay(entry))
          else
            _FeltCard(entry: entry, onPlay: () => onPlay(entry)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.title, this.trailing, this.note});

  final String title;
  final Widget? trailing;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'Outfit',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
              color: ShelfColors.section,
            ),
          ),
          const Spacer(),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                note!,
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 12.5,
                  color: ShelfColors.greetDim,
                ),
              ),
            ),
          ?trailing,
        ],
      ),
    );
  }
}

class _FeltCard extends StatelessWidget {
  const _FeltCard({required this.entry, required this.onPlay});

  final ShelfEntry entry;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('shelf-your-${entry.id}'),
      height: 204,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9A6A3F), Color(0xFF5A3520), Color(0xFF3E2414)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(5),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.6, -0.1),
              radius: 1.1,
              colors: entry.id == 'run'
                  ? const [
                      Color(0xFF3A6A50),
                      Color(0xFF22432F),
                      Color(0xFF183224),
                    ]
                  : const [
                      ShelfColors.feltLite,
                      ShelfColors.feltCard,
                      Color(0xFF173025),
                    ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: entry.id == 'run' ? -8 : 0,
                top: 8,
                bottom: 8,
                child: shelfArtFor(entry, compact: false),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: const TextStyle(
                        fontFamily: 'Playfair',
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        color: ShelfColors.ivory,
                        height: 1,
                        shadows: [
                          Shadow(
                            color: Color(0x73000000),
                            offset: Offset(0, 2),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.detail ?? entry.meta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 14,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFECD39A),
                      ),
                    ),
                    if (entry.blurb != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        entry.blurb!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 14,
                          height: 1.15,
                          color: Color(0xFFE6DAC0),
                        ),
                      ),
                    ],
                    const Spacer(),
                    _BrassPill(
                      key: Key('shelf-play-${entry.id}'),
                      label: 'Play',
                      onTap: () {
                        TableAudio.instance.cue(TableSfx.shelfTap);
                        onPlay();
                      },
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
}

class _ScorecardCard extends StatelessWidget {
  const _ScorecardCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('shelf-your-scorecard'),
      height: 112,
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ShelfColors.cream, ShelfColors.creamDeep],
        ),
        border: Border.all(color: ShelfColors.brass),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const ScorePadArt(),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scorecard pad',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Playfair',
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: ShelfColors.ink,
                    height: 1,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Score a real table',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 14,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: ShelfColors.rule,
                  ),
                ),
                Text(
                  'Real dice, our math.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 14,
                    height: 1.15,
                    color: ShelfColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          _BrassPill(
            key: const Key('shelf-open-scorecard'),
            label: 'Open',
            onTap: () {
              TableAudio.instance.cue(TableSfx.shelfTap);
              onOpen();
            },
          ),
        ],
      ),
    );
  }
}

class _BrassPill extends StatelessWidget {
  const _BrassPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          height: 44,
          padding: const EdgeInsets.only(left: 16, right: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [ShelfColors.brassLite, ShelfColors.brass],
            ),
            boxShadow: const [
              BoxShadow(color: ShelfColors.brassDeep, offset: Offset(0, 3)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ShelfColors.ink,
                ),
              ),
              const Icon(Icons.chevron_right, color: ShelfColors.ink, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More({
    required this.filter,
    required this.grid,
    required this.pins,
    required this.coming,
    required this.wide,
    required this.comingOpen,
    required this.onToggleComing,
    required this.onOpen,
  });

  final ShelfFilter filter;
  final List<ShelfEntry> grid;
  final List<String> pins;
  final List<ShelfEntry> coming;
  final bool wide;
  final bool comingOpen;
  final VoidCallback onToggleComing;
  final ValueChanged<ShelfEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    final showGridHeader = filter != ShelfFilter.all || grid.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showGridHeader)
          _SectionRow(
            title: shelfFilterTitle(filter),
            note: filter == ShelfFilter.all
                ? shelfMoreNote(grid.length)
                : shelfFilterNote(grid.length, coming.length),
          ),
        if (grid.isEmpty && filter != ShelfFilter.all)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'Nothing on this shelf yet.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Playfair',
                fontStyle: FontStyle.italic,
                fontSize: 15,
                color: ShelfColors.greetDim,
              ),
            ),
          )
        else if (grid.isNotEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: grid.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: !wide && grid.length == 1 ? 1 : 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: !wide && grid.length == 1 ? 148 : 168,
            ),
            itemBuilder: (context, index) {
              final entry = grid[index];
              final pinnedHere =
                  filter != ShelfFilter.all && pins.contains(entry.id);
              return _Tile(
                entry: entry,
                showPin: pinnedHere && entry.live,
                onTap: entry.live && !entry.sample
                    ? () {
                        TableAudio.instance.cue(TableSfx.shelfTap);
                        onOpen(entry);
                      }
                    : null,
              );
            },
          ),
        if (coming.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ComingSoon(
            games: coming,
            open: comingOpen,
            onToggle: onToggleComing,
          ),
        ],
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: Text(
            "New games land on the shelf as they're ready.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Playfair',
              fontStyle: FontStyle.italic,
              fontSize: 13,
              color: Color(0xFF9C9A88),
            ),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.entry,
    required this.showPin,
    required this.onTap,
  });

  final ShelfEntry entry;
  final bool showPin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final soon = !entry.live && !entry.sample;
    final badge = _badge();
    final body = Container(
      key: Key('shelf-tile-${entry.id}'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: soon ? Border.all(color: const Color(0x59C8C3AF)) : null,
        boxShadow: soon || entry.sample
            ? null
            : const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 12,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(child: _background(soon)),
            if (entry.sample) const SampleRibbon(),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 22,
                    child: badge == null
                        ? null
                        : Align(alignment: Alignment.centerLeft, child: badge),
                  ),
                  Expanded(
                    child: Center(
                      child: Opacity(
                        opacity: soon ? 0.55 : (entry.sample ? 0.85 : 1),
                        child: shelfArtFor(entry),
                      ),
                    ),
                  ),
                  Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Playfair',
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                      color: entry.sample
                          ? const Color(0xFFE8E0CC)
                          : ShelfColors.ivory,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 13,
                      color: entry.sample
                          ? const Color(0xFFCBC6B2)
                          : const Color(0xFFE2CF9F),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: body,
      ),
    );
  }

  Widget _background(bool soon) {
    if (entry.sample) {
      return const SampleHatch(child: SizedBox.expand());
    }
    final felt = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 1,
          colors: entry.kids
              ? const [Color(0xFF3F7656), Color(0xFF284D37), Color(0xFF1F3D2C)]
              : const [
                  ShelfColors.feltLite,
                  ShelfColors.feltCard,
                  Color(0xFF173025),
                ],
        ),
      ),
    );
    if (!soon) return felt;
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.2),
          radius: 1,
          colors: [Color(0xFF3A3A36), Color(0xFF2A2A28), Color(0xFF1C1C1A)],
        ),
      ),
    );
  }

  Widget? _badge() {
    if (entry.sample) return null;
    if (showPin) {
      return Container(
        key: Key('shelf-pin-badge-${entry.id}'),
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [ShelfColors.brassLite, ShelfColors.brass],
          ),
        ),
        child: const Icon(Icons.push_pin, size: 14, color: ShelfColors.ink),
      );
    }
    if (entry.kids && entry.live) {
      return Container(
        key: const Key('shelf-kids-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: ShelfColors.cream,
          borderRadius: BorderRadius.circular(999),
        ),
        child: const Text(
          'Kids',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF24452F),
          ),
        ),
      );
    }
    if (!entry.live) {
      return Container(
        key: Key('shelf-soon-badge-${entry.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0x80120C08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x73D7D2BE)),
        ),
        child: const Text(
          'Coming soon',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFFE6E2CC),
          ),
        ),
      );
    }
    return null;
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({
    required this.games,
    required this.open,
    required this.onToggle,
  });

  final List<ShelfEntry> games;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final names = games.map((g) => g.name).join(', ');
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('shelf-coming-soon'),
            onTap: onToggle,
            borderRadius: BorderRadius.circular(18),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: const Color(0x38100A05),
                border: Border.all(color: const Color(0x4DC8C3AF)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Coming soon (${games.length})',
                          style: const TextStyle(
                            fontFamily: 'Playfair',
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFD4D1BD),
                          ),
                        ),
                        if (!open) ...[
                          const SizedBox(height: 3),
                          Text(
                            names,
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 13,
                              height: 1.35,
                              color: Color(0xFFB5B2A0),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x66D7D2BE)),
                    ),
                    child: Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      color: const Color(0xFFD4D1BD),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              children: [
                for (final game in games)
                  Container(
                    key: Key('shelf-soon-${game.id}'),
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x33C8C3AF)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            game.name,
                            style: const TextStyle(
                              fontFamily: 'Playfair',
                              fontSize: 17,
                              color: Color(0xFFD4D1BD),
                            ),
                          ),
                        ),
                        Text(
                          game.meta,
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 13,
                            color: Color(0xFFB5B2A0),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0x80D7D2BE)),
                          ),
                          child: const Text(
                            'Coming soon',
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 12,
                              color: Color(0xFFCFCCB8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ShelfRail extends StatelessWidget {
  const _ShelfRail({required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return NavigationRail(
      backgroundColor: ShelfColors.walnut,
      selectedIndex: 0,
      labelType: NavigationRailLabelType.all,
      minWidth: 72,
      indicatorColor: const Color(0x33F0D08C),
      selectedIconTheme: const IconThemeData(color: ShelfColors.railOn),
      unselectedIconTheme: const IconThemeData(color: ShelfColors.railInk),
      selectedLabelTextStyle: const TextStyle(
        fontFamily: 'Outfit',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: ShelfColors.railOn,
      ),
      unselectedLabelTextStyle: const TextStyle(
        fontFamily: 'Outfit',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: ShelfColors.railInk,
      ),
      onDestinationSelected: (index) {
        if (index == 1) session.openFriends();
        if (index == 2) session.openHall();
      },
      destinations: const [
        NavigationRailDestination(
          icon: Icon(Icons.view_agenda_outlined, key: Key('shelf-tab-shelf')),
          label: Text('Shelf'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.people_outline, key: Key('shelf-tab-friends')),
          label: Text('Friends'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.emoji_events_outlined, key: Key('shelf-tab-hall')),
          label: Text('Hall of Fame'),
        ),
      ],
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ShelfColors.walnut, ShelfColors.walnutDeep],
        ),
        border: Border(top: BorderSide(color: Color(0xFF2A180C))),
        boxShadow: [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 18,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(top: 8, bottom: bottom > 0 ? bottom : 10),
        child: Row(
          children: [
            _Tab(
              key: const Key('shelf-tab-shelf'),
              label: 'Shelf',
              icon: Icons.view_agenda_outlined,
              selected: true,
              onTap: () {},
            ),
            _Tab(
              key: const Key('shelf-tab-friends'),
              label: 'Friends',
              icon: Icons.people_outline,
              onTap: session.openFriends,
            ),
            _Tab(
              key: const Key('shelf-tab-hall'),
              label: 'Hall of Fame',
              icon: Icons.emoji_events_outlined,
              onTap: session.openHall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? ShelfColors.railOn : ShelfColors.railInk;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selected ? const Color(0x33F0D08C) : null,
                  borderRadius: BorderRadius.circular(16),
                  border: selected
                      ? Border.all(color: const Color(0x66C9A25A))
                      : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: color, size: 20),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 12,
                        height: 1.05,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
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
