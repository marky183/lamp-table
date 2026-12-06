/// Named chairs that come back the next night. Local to this phone.
class RosterPlayer {
  RosterPlayer({required this.id, required this.name, this.lastUsedMs = 0});

  final String id;
  String name;
  int lastUsedMs;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'lastUsedMs': lastUsedMs,
  };

  factory RosterPlayer.fromJson(Map<String, dynamic> json) {
    return RosterPlayer(
      id: json['id'] as String? ?? ChairId.you,
      name: json['name'] as String? ?? 'You',
      lastUsedMs: json['lastUsedMs'] as int? ?? 0,
    );
  }
}

/// Stable local ids. "You" and Lamp are reserved; everyone else is a name slug.
class ChairId {
  static const you = 'you';
  static const lamp = 'lamp';

  static String slug(String name) {
    final slim = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slim.isEmpty || slim == 'you') return you;
    if (slim == 'lamp') return lamp;
    return slim;
  }
}

class PlayerRoster {
  PlayerRoster({List<RosterPlayer>? players})
    : players = List.of(players ?? const []);

  final List<RosterPlayer> players;

  static const maxKept = 40;

  List<RosterPlayer> get recent {
    final copy = List<RosterPlayer>.from(players);
    copy.sort((a, b) => b.lastUsedMs.compareTo(a.lastUsedMs));
    return copy;
  }

  RosterPlayer? byId(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Remember a typed name. Same letters reuse the same chair.
  RosterPlayer remember(String name) {
    final trimmed = name.trim();
    final id = ChairId.slug(trimmed);
    final label = switch (id) {
      ChairId.you => trimmed.isEmpty ? 'You' : trimmed,
      ChairId.lamp => 'Lamp',
      _ => trimmed,
    };
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final p in players) {
      if (p.id == id || p.name.toLowerCase() == label.toLowerCase()) {
        if (_titleish(trimmed) &&
            trimmed.toLowerCase() == p.name.toLowerCase()) {
          p.name = trimmed;
        }
        p.lastUsedMs = now;
        return p;
      }
    }
    final added = RosterPlayer(id: id, name: label, lastUsedMs: now);
    players.add(added);
    if (players.length > maxKept) {
      players.sort((a, b) => a.lastUsedMs.compareTo(b.lastUsedMs));
      players.removeRange(0, players.length - maxKept);
    }
    return added;
  }

  static bool _titleish(String name) {
    if (name.isEmpty) return false;
    return name != name.toLowerCase();
  }

  Map<String, Object?> toJson() => {
    'players': [for (final p in players) p.toJson()],
  };

  factory PlayerRoster.fromJson(Map<String, dynamic> json) {
    final raw = json['players'];
    return PlayerRoster(
      players: [
        if (raw is List)
          for (final row in raw)
            if (row is Map)
              RosterPlayer.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }
}
