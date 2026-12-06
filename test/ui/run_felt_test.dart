import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/engine/run_rules.dart';
import 'package:lamp_table/ui/run/run_felt.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Official board paints card-stock, corners, and chips', (
    tester,
  ) async {
    final match = RunMatch.newGame(RunRules.official2);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 320,
            child: RunBoardCanvas(
              match: match,
              legal: {const BoardCoord(1, 1)},
              onSquare: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('run-square-0-0')), findsOneWidget);
    expect(find.byKey(const Key('run-square-5-5')), findsOneWidget);

    final card = match.actor.hand.firstWhere(
      (c) => match.legalPlaces(c).isNotEmpty,
    );
    match.playCard(card, match.legalPlaces(card).first);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('hand cards and caddy paint; jacks show one eye or two', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              CustomPaint(
                size: const Size(46, 62),
                painter: RunCardPainter(
                  card: const RunCard(RunSuit.spades, RunRank.jack),
                ),
              ),
              CustomPaint(
                size: const Size(46, 62),
                painter: RunCardPainter(
                  card: const RunCard(RunSuit.clubs, RunRank.jack),
                  selected: true,
                ),
              ),
              CustomPaint(
                size: const Size(46, 62),
                painter: RunCardPainter(
                  card: const RunCard(RunSuit.hearts, RunRank.ace),
                ),
              ),
              const RunCaddy(discard: []),
              const RunCaddy(
                discard: [RunCard(RunSuit.diamonds, RunRank.five)],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('run-caddy')), findsWidgets);
    expect(find.textContaining('Sequence'), findsNothing);
  });
}
