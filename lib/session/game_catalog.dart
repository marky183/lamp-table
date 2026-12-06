import '../games/farkle/farkle_module.dart';
import '../games/run/run_module.dart';
import '../engine/game_module.dart';

/// Games the shell knows. Add the next table game here — not in main.dart.
final GameCatalog lampGames = GameCatalog(const [FarkleModule(), RunModule()]);
