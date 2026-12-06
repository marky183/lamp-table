import 'farkle/farkle_module.dart';
import 'run/run_module.dart';

/// Games the table knows about. Only unlocked modules may take the tray.
///
/// Engine apply/encode lives on each [GameModule]. This catalog is the
/// drawer the shell shows — 31 and gin stay locked. Kids boxes live on
/// the lower shelf. Go Fish sits tonight; the other four still tease.
/// Cribbage and Solitaire are locked shelf entries too. Never include poker.
class GameCatalog {
  const GameCatalog();

  static const farkle = _UnlockedFarkle();
  static const run = _UnlockedRun();
  static const goFish = _UnlockedGoFish();

  static const thirtyOne = LockedModule(
    id: 'thirty-one',
    displayName: '31',
    nightLine: 'Knock when the lamp is low.',
  );
  static const gin = LockedModule(
    id: 'gin',
    displayName: 'Gin rummy',
    nightLine: 'A second pad, not tonight.',
  );
  static const oldMaid = LockedModule(
    id: 'old-maid',
    displayName: 'Old Maid',
    nightLine: 'One leftover card. Same walnut table.',
  );
  static const memory = LockedModule(
    id: 'memory',
    displayName: 'Memory',
    nightLine: 'Pairs on the felt. Same lamp, same chairs.',
  );
  static const crazyEights = LockedModule(
    id: 'crazy-eights',
    displayName: 'Crazy Eights',
    nightLine: 'Eights change the suit. Same living room.',
  );
  static const war = LockedModule(
    id: 'war',
    displayName: 'War',
    nightLine: 'Split the deck. A quiet box for a short night.',
  );
  static const cribbage = LockedModule(
    id: 'cribbage',
    displayName: 'Cribbage',
    nightLine: 'Pegs along the board. Same lamp, later.',
  );
  static const solitaire = LockedModule(
    id: 'solitaire',
    displayName: 'Solitaire',
    nightLine: 'One chair and the whole deck.',
  );

  static const drawer = <DrawerGame>[thirtyOne, gin];

  static const kidsShelf = <DrawerGame>[
    goFish,
    oldMaid,
    memory,
    crazyEights,
    war,
  ];

  /// Locked boxes the scaled shelf lists under Coming soon, registry order.
  static const comingSoon = <DrawerGame>[
    oldMaid,
    memory,
    crazyEights,
    war,
    thirtyOne,
    gin,
    cribbage,
    solitaire,
  ];

  static const kidsComingTitle = 'Coming to this shelf';

  static const kidsDrawerLine =
      'Go Fish sits tonight. Old Maid, Memory, Crazy Eights, and War wait in the lower drawer. Boxes on this table, not a cartoon reskin.';

  DrawerGame byId(String id) {
    if (id == farkle.id) return farkle;
    if (id == run.id) return run;
    if (id == goFish.id) return goFish;
    for (final g in drawer) {
      if (g.id == id) return g;
    }
    for (final g in kidsShelf) {
      if (g.id == id) return g;
    }
    for (final g in comingSoon) {
      if (g.id == id) return g;
    }
    return farkle;
  }

  static (String, String) kidsTease(String stubId) {
    if (stubId == 'kids' || stubId.isEmpty) {
      return (kidsComingTitle, kidsDrawerLine);
    }
    final id = stubId.startsWith('kids-') ? stubId.substring(5) : stubId;
    for (final g in kidsShelf) {
      if (g.id == id) {
        if (g.unlocked) {
          return (g.displayName, g.nightLine);
        }
        return (kidsComingTitle, '${g.displayName}. ${g.nightLine}');
      }
    }
    return (kidsComingTitle, kidsDrawerLine);
  }
}

abstract class DrawerGame {
  const DrawerGame();

  String get id;
  String get displayName;
  bool get unlocked;
  String get nightLine => '';
}

class _UnlockedFarkle extends DrawerGame {
  const _UnlockedFarkle();

  @override
  String get id => FarkleModule.gameId;

  @override
  String get displayName => 'Farkle';

  @override
  bool get unlocked => true;
}

class _UnlockedRun extends DrawerGame {
  const _UnlockedRun();

  @override
  String get id => RunModule.gameId;

  @override
  String get displayName => 'Run';

  @override
  bool get unlocked => true;
}

class _UnlockedGoFish extends DrawerGame {
  const _UnlockedGoFish();

  @override
  String get id => 'go-fish';

  @override
  String get displayName => 'Go Fish';

  @override
  bool get unlocked => true;

  @override
  String get nightLine =>
      'Ask for a rank you hold. Four make a book. Same walnut table, not a cartoon.';
}

class LockedModule extends DrawerGame {
  const LockedModule({
    required this.id,
    required this.displayName,
    required this.nightLine,
  });

  @override
  final String id;

  @override
  final String displayName;

  @override
  final String nightLine;

  @override
  bool get unlocked => false;
}
