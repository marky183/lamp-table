import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../audio/table_audio.dart';

import '../../engine/go_fish.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../coach/sit_down_coach.dart';
import '../help/help_sheet.dart';
import '../widgets/plaques.dart';
import '../settings/table_settings.dart';
import '../widgets/table_stage.dart';
import 'animal_card.dart';
import 'fish_voice.dart';

/// Kids Go Fish. Animal cards, every chair visible, Lamp's turn in beats.
class FishPage extends StatefulWidget {
  const FishPage({super.key, required this.session});

  final TableSession session;

  @override
  State<FishPage> createState() => _FishPageState();
}

class _FishPageState extends State<FishPage> {
  int? _heldRank;
  int? _target;
  int _beat = -1;
  int _seenAsks = -1;
  var _quick = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _arm(widget.session.fish);
  }

  @override
  void didUpdateWidget(covariant FishPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _arm(widget.session.fish);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.session.closeFishBeats();
    super.dispose();
  }

  int? _youIndex(FishMatch match) {
    final i = match.seats.indexWhere((s) => s.isHuman);
    return i < 0 ? 0 : i;
  }

  bool _handoffIsHuman(FishMatch match) {
    final i = match.pendingHandTo ?? match.actor;
    if (i < 0 || i >= match.seats.length) return true;
    return match.seats[i].isHuman;
  }

  int _beatMs() {
    final base = _quick ? 450 : 1300;
    final speed = TableMotion.speed.clamp(0.7, 1.4);
    return (base / speed).round().clamp(320, 2200);
  }

  void _arm(FishMatch? match) {
    if (match == null || match.lastAsk == null) return;
    if (match.asks == _seenAsks) return;
    final ask = match.lastAsk!;
    if (ask.from < 0 || ask.from >= match.seats.length) return;
    if (match.seats[ask.from].isHuman) return;
    if (widget.session.thinkPause == Duration.zero) return;
    _seenAsks = match.asks;
    _beat = 0;
    widget.session.openFishBeats();
    _speak(match, 0);
    _schedule(match);
  }

  /// True only when this ask actually laid a book. A leftover "book" in an
  /// earlier note, or a seat named with that word, does not count.
  bool _laidBook(FishMatch match) {
    final ask = match.lastAsk;
    if (ask == null) return false;
    if (match.lastNote.toLowerCase().contains('laid a book')) return true;
    if (ask.from < 0 || ask.from >= match.seats.length) return false;
    return match.seats[ask.from].books.contains(ask.rank);
  }

  int _beatCount(FishMatch match) => _laidBook(match) ? 3 : 2;

  void _endBeats() {
    _timer?.cancel();
    widget.session.closeFishBeats();
    if (_beat < 0) return;
    setState(() => _beat = -1);
  }

  void _schedule(FishMatch match) {
    _timer?.cancel();
    if (_beat < 0) return;
    final last = _beatCount(match) - 1;
    if (_beat > last) {
      _endBeats();
      return;
    }
    final ms = _beatMs();
    _timer = Timer(Duration(milliseconds: ms), () {
      if (!mounted) return;
      final live = widget.session.fish;
      if (live == null) return;
      final next = _beat + 1;
      if (next >= _beatCount(live)) {
        widget.session.closeFishBeats();
        setState(() => _beat = -1);
        return;
      }
      setState(() => _beat = next);
      _speak(live, _beat);
      final ask = live.lastAsk;
      final drew = ask?.drawn != null && ask!.drawn!.rank != ask.rank;
      TableAudio.instance.cue(
        _beat == 1
            ? (drew ? TableSfx.pondDraw : TableSfx.cardFlip)
            : (_laidBook(live) ? TableSfx.book : TableSfx.cardFlip),
      );
      _schedule(live);
    });
  }

  void _skip() {
    _timer?.cancel();
    widget.session.closeFishBeats();
    setState(() => _beat = -1);
  }

  void _speak(FishMatch match, int beat) {
    final ask = match.lastAsk;
    if (ask == null) return;
    final from = match.seats[ask.from].name;
    final to = match.seats[ask.to].name;
    final animal = fishAnimal(ask.rank);
    final line = switch (beat) {
      0 => '$from asks $to: Do you have any ${animal.many}?',
      1 => ask.hit ? '$to gives ${rankWord(ask.rank, 2)}.' : 'Go fish!',
      _ => _laidBook(match) ? 'A book of ${_bookMany(match)}!' : '',
    };
    if (line.isEmpty) return;
    FishVoice.say(line);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final match = session.fish;
    if (match == null) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final landscape = size.width > size.height;
    final phone = !landscape && size.shortestSide < 600;
    final you = _youIndex(match)!;
    final acting =
        match.phase == FishPhase.asking &&
        !match.over &&
        match.seats[you].isHuman &&
        match.actor == you &&
        !session.aiBusy;
    if (acting &&
        match.seatCount == 2 &&
        _heldRank != null &&
        _target == null) {
      _target = you == 0 ? 1 : 0;
    }

    final table = TableStage(
      key: const Key('fish-table'),
      round: !landscape,
      topHeavy: !landscape,
      compact: phone,
      bottomInset: phone ? 52 : 46,
      crownLeft: WayfindPlaque(
        key: const Key('leave-table'),
        label: 'LEAVE',
        mark: RailMark.leave,
        compact: true,
        showMark: false,
        onTap: session.goBack,
      ),
      crownRight: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TableChrome(session: session),
          WayfindPlaque(
            key: const Key('help-plaque'),
            label: 'HELP',
            mark: RailMark.help,
            compact: true,
            showMark: false,
            onTap: session.openHelp,
          ),
        ],
      ),
      child: Column(
        children: [
          FeltSlip(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              match.lastNote.isEmpty
                  ? 'Ask for an animal you hold.'
                  : match.lastNote,
              key: const Key('fish-status'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: NightPalette.ivoryOnWalnut(size: 14, letterSpacing: 0.2),
            ),
          ),
          if (!match.unlocked && !match.over) ...[
            const SizedBox(height: 6),
            _SeatSetup(session: session, match: match),
          ],
          const SizedBox(height: 6),
          _ChairRow(
            match: match,
            you: you,
            actor: match.actor,
            asked: match.lastAsk?.to,
            heldRank: _heldRank,
            acting: acting,
            onAsk: (seat) async {
              final rank = _heldRank;
              if (rank == null) return;
              setState(() => _target = seat);
              await session.askFish(seat, rank);
              if (mounted) {
                setState(() {
                  _heldRank = null;
                  _target = null;
                });
              }
            },
          ),
          const SizedBox(height: 6),
          _Pond(count: match.pondCount),
          if (match.seats[you].books.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                key: const Key('fish-books'),
                height: 78,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final rank in match.seats[you].books)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: AnimalCard(rank: rank, width: 56, height: 74),
                      ),
                  ],
                ),
              ),
            ),
          if (_beat >= 0 && match.lastAsk != null && _beat < _beatCount(match))
            _BeatCard(
              match: match,
              beat: _beat,
              laidBook: _laidBook(match),
              onSkip: _skip,
              quick: _quick,
              onPace: () => setState(() => _quick = !_quick),
            ),
          const Spacer(),
          if (acting && _heldRank != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: TextButton(
                  key: const Key('fish-ask-go'),
                  onPressed: _target == null
                      ? null
                      : () async {
                          final rank = _heldRank;
                          final seat = _target;
                          if (rank == null || seat == null) return;
                          await session.askFish(seat, rank);
                          if (mounted) {
                            setState(() {
                              _heldRank = null;
                              _target = null;
                            });
                          }
                        },
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFF1B4332),
                    foregroundColor: NightPalette.ivory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(
                        color: NightPalette.brass,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    _target == null
                        ? 'Tap who you ask'
                        : 'Ask ${match.seats[_target!].name} for ${fishAnimal(_heldRank!).many}',
                    style: const TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          _DealArc(
            child: _HandRack(
              cards: match.seats[you].hand,
              heldRank: _heldRank,
              acting: acting,
              onHold: (rank) {
                if (!acting) return;
                setState(() {
                  _heldRank = _heldRank == rank ? null : rank;
                  if (match.seatCount == 2) {
                    _target = you == 0 ? 1 : 0;
                  }
                });
              },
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
            if (match.handingOff &&
                !match.over &&
                _beat < 0 &&
                _handoffIsHuman(match))
              Positioned.fill(
                child: _FishHandoff(
                  name: session.fishHandoffName,
                  onTap: session.acknowledgeHandoff,
                ),
              ),
            if (match.over)
              Positioned.fill(
                child: _FishOver(session: session, match: match),
              ),
            if (session.coachVisible)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0x44120A06),
                  child: SafeArea(
                    child: Align(
                      alignment: const Alignment(0, -0.78),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: SitDownCoach(session: session),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: landscape ? 16 : 8,
              top: pad.top + (phone ? 68 : 62),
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
}

class _ChairRow extends StatelessWidget {
  const _ChairRow({
    required this.match,
    required this.you,
    required this.actor,
    required this.asked,
    required this.heldRank,
    required this.acting,
    required this.onAsk,
  });

  final FishMatch match;
  final int you;
  final int actor;
  final int? asked;
  final int? heldRank;
  final bool acting;
  final ValueChanged<int> onAsk;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 128,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < match.seats.length; i++)
            if (i != you)
              _ChairChip(
                index: i,
                seat: match.seats[i],
                asking: i == actor,
                asked: i == asked,
                canAsk:
                    acting && heldRank != null && match.canAsk(i, heldRank!),
                onTap: () => onAsk(i),
              ),
        ],
      ),
    );
  }
}

class _ChairChip extends StatelessWidget {
  const _ChairChip({
    required this.index,
    required this.seat,
    required this.asking,
    required this.asked,
    required this.canAsk,
    required this.onTap,
  });

  final int index;
  final FishSeat seat;
  final bool asking;
  final bool asked;
  final bool canAsk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: Key('fish-chair-$index'),
      onTap: canAsk ? onTap : null,
      child: Container(
        width: 132,
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        decoration: BoxDecoration(
          color: asking ? const Color(0xFFF6E7C4) : const Color(0xFFF3E6C8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: asking || asked
                ? const Color(0xFF8F6A2C)
                : const Color(0xFFD9C49C),
            width: asking ? 2.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              seat.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NightPalette.serif(size: 14, weight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            FaceDownFan(count: seat.hand.length),
            Text(
              '${seat.hand.length} cards',
              style: NightPalette.inkOnCream(size: 11, weight: FontWeight.w600),
            ),
            if (seat.books.isNotEmpty)
              SizedBox(
                key: Key('fish-books-$index'),
                height: 22,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final rank in seat.books.take(4))
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: AnimalCard(rank: rank, width: 18, height: 22),
                      ),
                  ],
                ),
              ),
            if (canAsk)
              Text(
                'ASK',
                key: Key('fish-ask-$index'),
                style: NightPalette.serif(
                  size: 12,
                  letterSpacing: 1.4,
                  weight: FontWeight.w700,
                  color: const Color(0xFF8F6A2C),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pond extends StatelessWidget {
  const _Pond({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return FeltSlip(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Text(
        count == 0 ? 'The pond is empty' : 'Pond · $count',
        key: const Key('fish-pond'),
        textAlign: TextAlign.center,
        style: NightPalette.ivoryOnWalnut(size: 14, letterSpacing: 0.4),
      ),
    );
  }
}

String _bookMany(FishMatch match) {
  const marker = 'laid a book of ';
  final note = match.lastNote;
  final i = note.toLowerCase().indexOf(marker);
  if (i >= 0) {
    var name = note.substring(i + marker.length).trim();
    if (name.endsWith('.')) name = name.substring(0, name.length - 1);
    if (name.isNotEmpty) return name;
  }
  final ask = match.lastAsk;
  if (ask != null) return fishAnimal(ask.rank).many;
  return 'cards';
}

class _BeatCard extends StatelessWidget {
  const _BeatCard({
    required this.match,
    required this.beat,
    required this.laidBook,
    required this.onSkip,
    required this.quick,
    required this.onPace,
  });

  final FishMatch match;
  final int beat;
  final bool laidBook;
  final VoidCallback onSkip;
  final bool quick;
  final VoidCallback onPace;

  @override
  Widget build(BuildContext context) {
    final ask = match.lastAsk!;
    final from = match.seats[ask.from].name;
    final to = match.seats[ask.to].name;
    final animal = fishAnimal(ask.rank);
    final title = switch (beat) {
      0 => '$from asks $to',
      1 => ask.hit ? '$to gives ${rankWord(ask.rank, 2)}' : 'Go Fish!',
      _ => laidBook ? 'A book of ${_bookMany(match)}!' : 'Go Fish!',
    };
    final line = beat == 0
        ? 'Do you have any ${animal.many}?'
        : beat == 1 && !ask.hit
        ? (ask.drawn != null && ask.drawn!.rank == ask.rank
              ? '$from drew a ${fishAnimal(ask.drawn!.rank).one}!'
              : '$from draws from the pond.')
        : (beat >= 2 && laidBook ? _bookMany(match) : animal.many);
    final showFace =
        beat == 0 ||
        beat >= 2 ||
        ask.hit ||
        (ask.drawn != null && ask.drawn!.rank == ask.rank);
    return Container(
      key: const Key('fish-beat'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC9A25A), width: 2),
      ),
      child: Row(
        children: [
          AnimalCard(
            rank: showFace
                ? (beat == 1 && !ask.hit && ask.drawn != null
                      ? ask.drawn!.rank
                      : ask.rank)
                : ask.rank,
            faceDown:
                beat == 1 &&
                !ask.hit &&
                (ask.drawn == null || ask.drawn!.rank != ask.rank),
            width: 64,
            height: 84,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: const Key('fish-beat-title'),
                  style: NightPalette.inkOnCream(
                    size: 16,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(
                  line,
                  key: const Key('fish-beat-line'),
                  style: NightPalette.inkOnCream(size: 14),
                ),
              ],
            ),
          ),
          Column(
            children: [
              TextButton(
                key: const Key('fish-skip'),
                onPressed: onSkip,
                child: Text('Skip', style: NightPalette.inkOnCream(size: 14)),
              ),
              TextButton(
                key: const Key('fish-pace'),
                onPressed: onPace,
                child: Text(
                  quick ? 'Slow' : 'Quick',
                  style: NightPalette.inkOnCream(size: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SeatSetup extends StatelessWidget {
  const _SeatSetup({required this.session, required this.match});

  final TableSession session;
  final FishMatch match;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      key: const Key('fish-seat-setup'),
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final n in const [2, 3, 4])
          SizedBox(
            height: 44,
            child: GoldPill(
              key: Key('fish-seats-$n'),
              label: '$n',
              selected: match.seatCount == n,
              onTap: () => session.setFishSeats(n),
            ),
          ),
        SizedBox(
          height: 44,
          child: GoldPill(
            key: const Key('fish-lamp'),
            label: match.seats.any((s) => !s.isHuman)
                ? 'Lamp sits'
                : 'Seat Lamp',
            selected: match.seats.any((s) => !s.isHuman),
            onTap: () =>
                session.seatFishLamp(!match.seats.any((s) => !s.isHuman)),
          ),
        ),
      ],
    );
  }
}

class _HandRack extends StatelessWidget {
  const _HandRack({
    required this.cards,
    required this.heldRank,
    required this.acting,
    required this.onHold,
  });

  final List<FishCard> cards;
  final int? heldRank;
  final bool acting;
  final ValueChanged<int> onHold;

  @override
  Widget build(BuildContext context) {
    final sorted = List<FishCard>.of(cards)
      ..sort((a, b) {
        final r = a.rank.compareTo(b.rank);
        return r != 0 ? r : a.suit.compareTo(b.suit);
      });
    if (sorted.isEmpty) {
      return const Center(
        child: Text(
          'No cards in this hand',
          key: Key('fish-hand'),
          style: TextStyle(fontFamily: 'Outfit', color: Color(0xFFF6EAD0)),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final n = sorted.length;
        final maxW = box.maxWidth.isFinite ? box.maxWidth : 360.0;
        var cardW = 68.0;
        var cardH = 92.0;
        const gap = 6.0;
        var step = cardW + gap;
        final needed = n * cardW + (n - 1) * gap;
        if (n >= 7 && needed > maxW) {
          const rowCardW = 52.0;
          const rowCardH = 74.0;
          final top = (n / 2).ceil();
          Widget row(int start, int end) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = start; i < end; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: AnimalCard(
                      key: Key('fish-card-${sorted[i].code}'),
                      rank: sorted[i].rank,
                      width: rowCardW,
                      height: rowCardH,
                      selected: heldRank == sorted[i].rank,
                      onTap: acting ? () => onHold(sorted[i].rank) : null,
                    ),
                  ),
              ],
            );
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              key: const Key('fish-hand'),
              mainAxisSize: MainAxisSize.min,
              children: [row(0, top), row(top, n)],
            ),
          );
        }
        if (n > 1 && needed > maxW) {
          step = (maxW - cardW) / (n - 1);
          if (step < cardW * 0.72) {
            cardW = (step + 14).clamp(40.0, 68.0);
            cardH = cardW * 92 / 68;
            step = n > 1 ? (maxW - cardW) / (n - 1) : 0;
          }
        }
        final width = n == 1 ? cardW : step * (n - 1) + cardW;
        final band = n == 1 ? cardW : math.min(cardW, math.max(18.0, step - 8));
        return Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            key: const Key('fish-hand'),
            width: width.clamp(0, maxW),
            height: cardH + 12,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < n; i++)
                  Positioned(
                    left: i * step,
                    bottom: 0,
                    child: AnimalCard(
                      key: Key('fish-card-${sorted[i].code}'),
                      rank: sorted[i].rank,
                      width: cardW,
                      height: cardH,
                      nameBand: i == n - 1 ? cardW : band,
                      selected: heldRank == sorted[i].rank,
                      onTap: acting ? () => onHold(sorted[i].rank) : null,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FishHandoff extends StatelessWidget {
  const _FishHandoff({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const Key('fish-handoff'),
      color: const Color(0xE6120A06),
      child: FeltBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              children: [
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
                    size: 52,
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

class _FishOver extends StatelessWidget {
  const _FishOver({required this.session, required this.match});

  final TableSession session;
  final FishMatch match;

  @override
  Widget build(BuildContext context) {
    final names = [for (final i in match.winners) match.seats[i].name];
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.45),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: CreamCard(
            key: const Key('fish-over'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('The pond is closed', style: NightPalette.serif(size: 24)),
                const SizedBox(height: 8),
                Text(
                  names.length == 1
                      ? '${names.first} took the pond.'
                      : '${names.join(' & ')} split the pond.',
                  textAlign: TextAlign.center,
                  style: NightPalette.serif(size: 16, weight: FontWeight.w400),
                ),
                const SizedBox(height: 16),
                GoldPill(
                  key: const Key('fish-deal'),
                  label: 'Deal again',
                  selected: true,
                  onTap: session.openGoFish,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DealArc extends StatelessWidget {
  const _DealArc({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context) || TableMotion.reduce;
    if (still) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Transform.translate(
          offset: Offset(0, (1 - t) * 8),
          child: Opacity(opacity: t, child: child),
        );
      },
      child: child,
    );
  }
}
