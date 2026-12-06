import 'package:flutter/material.dart';

import '../../games/farkle/farkle_module.dart';
import '../../games/run/run_module.dart';
import '../../session/game_catalog.dart';
import '../../session/table_session.dart';
import '../farkle/farkle_page.dart';
import '../fish/fish_page.dart';
import '../run/run_page.dart';
import '../scorecard/scorecard_page.dart';

/// Game-agnostic play slot. Each module registers in [lampGames]
/// and adds a case here — not a new shell.
class PlaySurface extends StatelessWidget {
  const PlaySurface({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    switch (session.foreground) {
      case 'go-fish':
        if (session.fish != null) return FishPage(session: session);
      case 'run':
        if (session.run != null) return RunPage(session: session);
      case 'scorecard':
        if (session.scorecard != null) return ScorecardPage(session: session);
      case 'farkle':
        if (session.match != null) return FarklePage(session: session);
    }
    if (session.fish != null) {
      return FishPage(session: session);
    }
    if (session.run != null) {
      return RunPage(session: session);
    }
    if (session.scorecard != null) {
      return ScorecardPage(session: session);
    }
    final id = session.gameId;
    lampGames.must(id);
    if (id == FarkleModule.gameId) {
      return FarklePage(session: session);
    }
    if (id == RunModule.gameId) {
      return RunPage(session: session);
    }
    return const SizedBox.shrink();
  }
}
