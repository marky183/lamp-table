import 'package:flutter/material.dart';

import '../../engine/score_copy.dart';
import '../../persist/career.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

/// Warm plaque of living-room records. Not a sports leaderboard.
class HallPage extends StatelessWidget {
  const HallPage({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final book = session.career;
    final phone = MediaQuery.sizeOf(context).shortestSide < 600;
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
                  padding: EdgeInsets.fromLTRB(16, phone ? 48 : 52, 16, 12),
                  child: CreamCard(
                    key: const Key('hall-plaque'),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Column(
                      children: [
                        Text(
                          'HALL OF FAME',
                          style: NightPalette.serif(
                            size: phone ? 24 : 28,
                            letterSpacing: 3.2,
                          ),
                        ),
                        Text(
                          '◆',
                          style: TextStyle(
                            color: NightPalette.brass.withValues(alpha: 0.85),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'Carved on this phone. Nobody else’s.',
                          textAlign: TextAlign.center,
                          style: NightPalette.serif(
                            size: 13,
                            style: FontStyle.italic,
                            weight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: book.everyone.isEmpty
                              ? const _BlankPlaque()
                              : ListView(
                                  children: [
                                    _Honor(
                                      title: 'Most wins',
                                      body: _winsLine(book),
                                    ),
                                    _Honor(
                                      title: 'Most Farkles',
                                      body: _farkleLine(book),
                                    ),
                                    _Honor(
                                      title: 'Highest bank',
                                      body: _bankLine(book),
                                    ),
                                    _Honor(
                                      title: 'Biggest comeback',
                                      body: _comebackLine(book),
                                    ),
                                    _Honor(
                                      title: 'Six-die Farkles',
                                      body: _sixDieLine(book),
                                    ),
                                    _Honor(
                                      title: 'Hot dice',
                                      body: _hotLine(book),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'THE CHAIRS',
                                      style: NightPalette.serif(
                                        size: 12,
                                        letterSpacing: 2.2,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    for (final s in book.everyone)
                                      _ChairCard(stats: s),
                                  ],
                                ),
                        ),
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

  static String _winsLine(CareerBook book) {
    final lead = book.leaderBy((s) => s.wins);
    if (lead == null) return 'No pad has closed yet.';
    return '${lead.name} · ${lead.wins} ${lead.wins == 1 ? 'win' : 'wins'}';
  }

  static String _farkleLine(CareerBook book) {
    final lead = book.leaderBy((s) => s.farkles);
    final avg = book.avgFarklesPerGame;
    final avgBit = book.tableGames == 0
        ? ''
        : ' · ${_oneDec(avg)} a game at this table';
    if (lead == null) return 'Nobody has Farkled yet.$avgBit';
    return '${lead.name} · ${lead.farkles} '
        '(${_oneDec(lead.avgFarkles)} a sitting)$avgBit';
  }

  static String _bankLine(CareerBook book) {
    final lead = book.leaderBy((s) => s.bestBank);
    if (lead == null) return 'The highest bank is still waiting.';
    return '${lead.name} · ${ScoreCopy.comma(lead.bestBank)} in one turn';
  }

  static String _comebackLine(CareerBook book) {
    final lead = book.leaderBy((s) => s.bestComeback);
    if (lead == null) return 'No one has climbed out of a hole yet.';
    return '${lead.name} · came back from '
        '${ScoreCopy.comma(lead.bestComeback)} down';
  }

  static String _sixDieLine(CareerBook book) {
    final lead = book.leaderBy((s) => s.sixDieFarkles);
    if (lead == null) return 'The rarest Farkle has not visited.';
    return '${lead.name} · ${lead.sixDieFarkles} '
        '${lead.sixDieFarkles == 1 ? 'time' : 'times'}';
  }

  static String _hotLine(CareerBook book) {
    final lead = book.leaderBy((s) => s.hotDice);
    if (lead == null) return 'All six have not scored through yet.';
    return '${lead.name} · ${lead.hotDice} hot-dice turns';
  }

  static String _oneDec(double n) {
    if ((n - n.round()).abs() < 0.05) return '${n.round()}';
    return n.toStringAsFixed(1);
  }
}

class _BlankPlaque extends StatelessWidget {
  const _BlankPlaque();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          key: const Key('hall-empty'),
          'The plaque is blank. Deal a pad — dice or scorecard — then come back when someone takes it.',
          textAlign: TextAlign.center,
          style: NightPalette.serif(
            size: 16,
            weight: FontWeight.w400,
            height: 1.45,
            style: FontStyle.italic,
          ),
        ),
      ),
    );
  }
}

class _Honor extends StatelessWidget {
  const _Honor({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: NightPalette.serif(size: 11, letterSpacing: 2.0),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: NightPalette.serif(
              size: 16,
              weight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChairCard extends StatelessWidget {
  const _ChairCard({required this.stats});

  final CareerStats stats;

  @override
  Widget build(BuildContext context) {
    final last = stats.lastMatch;
    return Container(
      key: Key('hall-chair-${stats.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x332C1810),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NightPalette.brass.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stats.name,
            style: NightPalette.serif(size: 18, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '${stats.wins} ${stats.wins == 1 ? 'win' : 'wins'} · '
            '${stats.games} ${stats.games == 1 ? 'pad' : 'pads'} · '
            '${stats.farkles} Farkles',
            style: NightPalette.serif(size: 14, weight: FontWeight.w400),
          ),
          if (stats.bestBank > 0)
            Text(
              'Best bank ${ScoreCopy.comma(stats.bestBank)}'
              '${stats.bestComeback > 0 ? ' · came back from ${ScoreCopy.comma(stats.bestComeback)}' : ''}',
              style: NightPalette.serif(size: 13, weight: FontWeight.w400),
            ),
          if (last != null) ...[
            const SizedBox(height: 4),
            Text(
              'Last · ${last.note}',
              style: NightPalette.serif(
                size: 13,
                style: FontStyle.italic,
                weight: FontWeight.w400,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
