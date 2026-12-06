import 'package:flutter/material.dart';

import '../../engine/match.dart';
import '../../engine/score_copy.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';

/// Linen cheat + this-toss advice. Same sheet language as house rules.
class ScorePadSheet extends StatelessWidget {
  const ScorePadSheet({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final match = session.match;
    if (match == null) return const SizedBox.shrink();
    final cheat = ScoreCopy.cheatRows(match.rules);
    final live = ScoreCopy.liveFaces(match);
    final scoring = ScoreCopy.scoringFaces(match);
    final suggestions = ScoreCopy.suggestedHolds(match);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: session.hideScorePad,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: SafeArea(
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.88,
                    child: CreamCard(
                      key: const Key('score-pad'),
                      padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                      child: Column(
                        children: [
                          Text(
                            'SCORE CARD',
                            style: NightPalette.serif(
                              size: 26,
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
                            ScoreCopy.playToLine(match),
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 13,
                              style: FontStyle.italic,
                              weight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            session.standingsLine,
                            key: const Key('score-pad-race'),
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 16,
                              weight: FontWeight.w700,
                            ),
                          ),
                          if (session.raceLine.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              session.raceLine,
                              textAlign: TextAlign.center,
                              style: NightPalette.serif(
                                size: 13,
                                style: FontStyle.italic,
                                weight: FontWeight.w400,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _SectionTitle('The race'),
                                  Text(
                                    session.standingsLine,
                                    style: NightPalette.serif(
                                      size: 16,
                                      weight: FontWeight.w600,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _SectionTitle('Official lines'),
                                  for (final row in cheat)
                                    _PadRow(label: row.$1, value: row.$2),
                                  const SizedBox(height: 14),
                                  _SectionTitle('This toss'),
                                  Text(
                                    _tossBody(
                                      match,
                                      live,
                                      scoring,
                                      suggestions,
                                    ),
                                    style: NightPalette.serif(
                                      size: 15,
                                      weight: FontWeight.w400,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _SectionTitle('Held right now'),
                                  Text(
                                    ScoreCopy.heldNowLine(match),
                                    style: NightPalette.serif(
                                      size: 16,
                                      weight: FontWeight.w600,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    ScoreCopy.bankNowLine(match),
                                    style: NightPalette.serif(
                                      size: 14,
                                      weight: FontWeight.w400,
                                      color: const Color(0xFF6A4A20),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          WalnutToken(
                            key: const Key('close-score-pad'),
                            label: 'PUT THE\nPAD DOWN',
                            onTap: session.hideScorePad,
                            size: 96,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _tossBody(
    FarkleMatch match,
    List<int> live,
    List<int> scoring,
    List<String> suggestions,
  ) {
    if (match.phase == TurnPhase.farkled) {
      return match.farkleNote ?? 'Farkle · this toss scores nothing.';
    }
    if (match.phase == TurnPhase.awaitingRoll || live.isEmpty) {
      return 'No live toss. Shake or ROLL, then the pad will name the scoring dice.';
    }
    final buf = StringBuffer();
    buf.writeln('Live: ${live.join(', ')}');
    if (scoring.isEmpty) {
      buf.writeln('Nothing on this toss scores.');
    } else {
      buf.writeln('These can score: ${scoring.join(', ')}');
    }
    if (suggestions.isNotEmpty) {
      buf.writeln('Suggested holds:');
      for (final line in suggestions) {
        buf.writeln('· $line');
      }
    }
    buf.write(ScoreCopy.bankNowLine(match));
    return buf.toString().trim();
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label.toUpperCase(),
        style: NightPalette.serif(size: 12, letterSpacing: 2.2),
      ),
    );
  }
}

class _PadRow extends StatelessWidget {
  const _PadRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: NightPalette.serif(size: 15, weight: FontWeight.w400),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: NightPalette.serif(size: 15, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
