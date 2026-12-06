import 'package:flutter/foundation.dart';

import '../../engine/house_rules.dart';
import '../../engine/match.dart';
import '../../engine/run_match.dart';
import '../../engine/score_copy.dart';
import '../../engine/scorecard.dart';
import '../../engine/go_fish.dart';
import '../../games/catalog.dart';
import '../../session/table_session.dart';

/// Dev-only hatched placeholders. Default off. Never on in release.
class ShelfFlags {
  const ShelfFlags._();

  static const samplesRequested = bool.fromEnvironment('LAMP_SHELF_SAMPLES');

  static bool get showSamples => !kReleaseMode && samplesRequested;
}

enum ShelfFilter { all, dice, cards, board, kids }

enum ShelfFamily { dice, cards, board }

class ShelfEntry {
  const ShelfEntry({
    required this.id,
    required this.name,
    required this.meta,
    required this.family,
    this.kids = false,
    this.live = false,
    this.sample = false,
    this.utility = false,
    this.blurb,
    this.detail,
    this.minSeats = 2,
    this.maxSeats = 8,
  });

  final String id;
  final String name;
  final String meta;
  final ShelfFamily family;
  final bool kids;
  final bool live;
  final bool sample;
  final bool utility;
  final String? blurb;
  final String? detail;
  final int minSeats;
  final int maxSeats;

  bool get pinnable => live || utility;
}

const farkleEntry = ShelfEntry(
  id: 'farkle',
  name: 'Farkle',
  meta: '2–8 players',
  detail: '2–8 players · 15–30 min',
  blurb: 'Bank it or push it.',
  family: ShelfFamily.dice,
  live: true,
);

const runEntry = ShelfEntry(
  id: 'run',
  name: 'Run',
  meta: '2–8 players · teams',
  detail: '2–8 players · teams · 30 min',
  blurb: 'Five chips in a row.',
  family: ShelfFamily.cards,
  live: true,
);

const goFishEntry = ShelfEntry(
  id: 'go-fish',
  name: 'Go Fish',
  meta: '2–6 players · ages 4+',
  blurb: 'Ask for a rank you hold.',
  family: ShelfFamily.cards,
  kids: true,
  live: true,
  minSeats: 2,
  maxSeats: 6,
);

const scorecardEntry = ShelfEntry(
  id: 'scorecard',
  name: 'Scorecard pad',
  meta: 'Score a real table',
  blurb: 'Real dice, our math.',
  family: ShelfFamily.dice,
  utility: true,
  detail: 'Score a real table',
);

const _sampleFive = ShelfEntry(
  id: 'five-dice',
  name: 'Five Dice',
  meta: '1–6 players',
  family: ShelfFamily.dice,
  sample: true,
);

const _sampleTricks = ShelfEntry(
  id: 'tricks',
  name: 'Tricks',
  meta: '4 players',
  family: ShelfFamily.cards,
  sample: true,
);

const _sampleCross = ShelfEntry(
  id: 'crossroads',
  name: 'Crossroads',
  meta: '2–4 players',
  family: ShelfFamily.board,
  sample: true,
);

const _comingMeta = <String, String>{
  'old-maid': '3–6 players',
  'memory': '1–4 players',
  'crazy-eights': '2–5 players',
  'war': '2 players',
  'thirty-one': '2–8 players',
  'gin': '2 players',
  'cribbage': '2–4 players',
  'solitaire': '1 player',
};

const _comingKids = {'old-maid', 'memory', 'crazy-eights', 'war'};

List<ShelfEntry> comingEntries() {
  return [
    for (final game in GameCatalog.comingSoon)
      ShelfEntry(
        id: game.id,
        name: game.displayName,
        meta: _comingMeta[game.id] ?? '',
        family: ShelfFamily.cards,
        kids: _comingKids.contains(game.id),
      ),
  ];
}

List<ShelfEntry> shelfRoster({bool? samples}) {
  final show = samples ?? ShelfFlags.showSamples;
  return [
    farkleEntry,
    runEntry,
    goFishEntry,
    scorecardEntry,
    if (show) ...const [_sampleFive, _sampleTricks, _sampleCross],
    ...comingEntries(),
  ];
}

ShelfEntry? shelfById(String id, {bool? samples}) {
  for (final entry in shelfRoster(samples: samples)) {
    if (entry.id == id) return entry;
  }
  return null;
}

bool shelfMatches(ShelfEntry entry, ShelfFilter filter) {
  if (entry.utility) return false;
  return switch (filter) {
    ShelfFilter.all => true,
    ShelfFilter.dice => entry.family == ShelfFamily.dice,
    ShelfFilter.cards => entry.family == ShelfFamily.cards,
    ShelfFilter.board => entry.family == ShelfFamily.board,
    ShelfFilter.kids => entry.kids,
  };
}

/// Ready tiles. Coming-soon games stay in the collapsed row, not the grid.
List<ShelfEntry> shelfGrid(
  ShelfFilter filter,
  List<String> pins, {
  bool? samples,
}) {
  final ready = shelfRoster(samples: samples)
      .where((e) => shelfMatches(e, filter) && (e.live || e.sample));
  if (filter == ShelfFilter.all) {
    return [
      for (final entry in ready)
        if (!pins.contains(entry.id)) entry,
    ];
  }
  final pinned = <ShelfEntry>[];
  final sampleTiles = <ShelfEntry>[];
  final live = <ShelfEntry>[];
  for (final entry in ready) {
    if (entry.sample) {
      sampleTiles.add(entry);
    } else if (pins.contains(entry.id)) {
      pinned.add(entry);
    } else {
      live.add(entry);
    }
  }
  final pinOrder = [
    for (final id in pins)
      for (final entry in pinned)
        if (entry.id == id) entry,
  ];
  return [...pinOrder, ...sampleTiles, ...live];
}

/// Unreleased games for this filter, in registry order.
List<ShelfEntry> shelfComingFor(ShelfFilter filter) {
  return [
    for (final entry in comingEntries())
      if (shelfMatches(entry, filter)) entry,
  ];
}

/// Empty filters stay off the chip row. Board is empty until a board game ships.
bool shelfFilterVisible(ShelfFilter filter, {bool? samples}) {
  if (filter == ShelfFilter.all) return true;
  final ready = shelfRoster(samples: samples)
      .any((e) => shelfMatches(e, filter) && (e.live || e.sample));
  return ready || shelfComingFor(filter).isNotEmpty;
}

String shelfFilterTitle(ShelfFilter filter) {
  return switch (filter) {
    ShelfFilter.all => 'More games',
    ShelfFilter.dice => 'Dice games',
    ShelfFilter.cards => 'Card games',
    ShelfFilter.board => 'Board games',
    ShelfFilter.kids => 'Kids games',
  };
}

String shelfFilterNote(int ready, int coming) {
  if (coming == 0) return '$ready ready';
  return '$ready ready · $coming coming';
}

String shelfMoreNote(int count) {
  if (count == 1) return '1 game';
  return '$count games';
}

String shelfDaypart(DateTime now) {
  final hour = now.hour;
  if (hour >= 5 && hour < 12) return 'morning';
  if (hour >= 12 && hour < 17) return 'afternoon';
  return 'evening';
}

String shelfGreeting(DateTime now, String name) {
  final part = shelfDaypart(now);
  final who = name.trim();
  if (who.isEmpty) return 'Good $part.';
  return 'Good $part, $who.';
}

class ShelfResume {
  const ShelfResume({
    required this.gameId,
    required this.title,
    required this.kicker,
    required this.score,
  });

  final String gameId;
  final String title;
  final String kicker;
  final String score;
}

ShelfResume? shelfResumeOf(TableSession session) {
  final match = session.match;
  if (match != null && !match.isOver) return _farkleResume(match);
  final board = session.run;
  if (board != null && !board.isOver) return _runResume(board);
  final pond = session.fish;
  if (pond != null && !pond.over) return _fishResume(pond);
  final card = session.scorecard;
  if (card != null && !card.isOver) return _cardResume(card);
  return null;
}

String _you(String name, int index, bool ai) {
  if (index == 0 && !ai) return 'You';
  return name;
}

ShelfResume _farkleResume(FarkleMatch match) {
  final actor = match.actor;
  final who = actor.isAi
      ? "Lamp's roll"
      : switch (match.phase) {
          TurnPhase.handingOff => 'hand off',
          TurnPhase.farkled => 'farkled',
          _ => 'your roll',
        };
  final round = match.inFinalRound ? 'Last round' : 'This round';
  return ShelfResume(
    gameId: 'farkle',
    title: 'Continue Farkle',
    kicker: '$round · $who',
    score: _pairScore(match.players),
  );
}

String _pairScore(List<FarklePlayer> players) {
  String label(FarklePlayer player, int index) =>
      _you(player.name, index, player.isAi);
  if (players.length == 2) {
    final a = players[0];
    final b = players[1];
    return '${label(a, 0)} ${ScoreCopy.comma(a.score)} vs ${label(b, 1)} ${ScoreCopy.comma(b.score)}';
  }
  return [
    for (var i = 0; i < players.length; i++)
      '${label(players[i], i)} ${ScoreCopy.comma(players[i].score)}',
  ].join(' · ');
}

ShelfResume _runResume(RunMatch board) {
  final chips = board.occupancy.where((cell) => cell != null).length;
  final who = board.actor.isAi ? "Lamp's chip" : 'your chip';
  return ShelfResume(
    gameId: 'run',
    title: 'Continue Run',
    kicker: 'This round · $who',
    score: '$chips chips on the board',
  );
}

ShelfResume _fishResume(FishMatch pond) {
  final who = pond.actorSeat.isHuman ? 'your ask' : "Lamp's ask";
  final books = [
    for (var i = 0; i < pond.seats.length; i++)
      '${_you(pond.seats[i].name, i, !pond.seats[i].isHuman)} ${pond.seats[i].bookCount}',
  ];
  final score = pond.seats.length == 2
      ? '${books[0]} vs ${books[1]}'
      : books.join(' · ');
  return ShelfResume(
    gameId: 'go-fish',
    title: 'Continue Go Fish',
    kicker: 'This round · $who',
    score: score,
  );
}

ShelfResume _cardResume(ScorecardMatch card) {
  return ShelfResume(
    gameId: 'scorecard',
    title: 'Continue scorecard',
    kicker: card.inFinalRound ? 'Last round · the pad' : 'This round · the pad',
    score: _pairScore(card.players),
  );
}

String shelfPresetLabel(RulesPreset preset) {
  return switch (preset) {
    RulesPreset.official => 'Official',
    RulesPreset.ourHouse => 'Our house',
    RulesPreset.kids => 'Kids',
    RulesPreset.custom => 'Custom',
  };
}

String shelfRunRulesLine(int seats, String layout) {
  final picture = layout.isEmpty ? 'Official' : layout;
  return '$seats chairs · $picture picture · free corners on · jacks in the deck';
}

String shelfRulesLine(HouseRules rules) {
  final win = '${ScoreCopy.comma(rules.playTo)} to win';
  final board = rules.onTheBoard <= 0
      ? 'already on the board'
      : '${ScoreCopy.comma(rules.onTheBoard)} to get on board';
  final hot = rules.hotDiceEnabled ? 'Hot dice on' : 'Hot dice off';
  return '$win · $board · $hot';
}

String shelfMoodLine(AiTemper temper) {
  return switch (temper) {
    AiTemper.cozy => 'Cozy banks early and keeps the night easy.',
    AiTemper.steady => 'Steady plays the odds and banks when it’s sensible.',
    AiTemper.sharp => 'Sharp presses the roll and banks late.',
  };
}

String shelfSeatSummary(int seats, Set<int> lamps) {
  final lampCount = lamps.where((i) => i > 0 && i < seats).length;
  if (lampCount == seats - 1 && lampCount > 0) {
    if (lampCount == 1) return 'You + Lamp';
    return 'You + $lampCount Lamp AI';
  }
  if (lampCount == 0) return '$seats at the table';
  final humans = seats - lampCount - 1;
  if (humans <= 0) return 'You + $lampCount Lamp AI';
  return 'You + $humans more + $lampCount Lamp AI';
}
