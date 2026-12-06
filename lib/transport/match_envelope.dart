import 'dart:convert';

import 'table_talk.dart';

/// How a match travels. Offline never needs a network.
enum TransportKind { offline, onlineAsync }

/// Serialized match + authorship. `state` is whatever the GameModule encodes.
///
/// Firestore document shape is this map. The local harness uses the same JSON.
class MatchEnvelope {
  MatchEnvelope({
    required this.matchId,
    required this.gameId,
    required this.revision,
    required this.seatOwners,
    required this.hostDeviceId,
    required this.state,
    required this.kind,
    required this.updatedAt,
    this.lastAuthorSeatId,
    this.inviteCode,
    this.talk = const TableTalk(),
  });

  final String matchId;
  final String gameId;
  final int revision;

  /// seatId → deviceId. Empty string means the chair is waiting for a join.
  final Map<String, String> seatOwners;
  final String hostDeviceId;
  final String? lastAuthorSeatId;

  /// GameModule.encode output.
  final Map<String, dynamic> state;
  final TransportKind kind;
  final DateTime updatedAt;

  /// Short code a friend types. Same as [matchId] for the local harness.
  final String? inviteCode;

  /// Friends-only felt talk. Travels with the envelope, not the Farkle engine.
  final TableTalk talk;

  String? ownerOf(String seatId) => seatOwners[seatId];

  bool get isOnline => kind == TransportKind.onlineAsync;

  MatchEnvelope copyWith({
    int? revision,
    Map<String, String>? seatOwners,
    String? lastAuthorSeatId,
    Map<String, dynamic>? state,
    DateTime? updatedAt,
    String? inviteCode,
    TransportKind? kind,
    TableTalk? talk,
  }) {
    return MatchEnvelope(
      matchId: matchId,
      gameId: gameId,
      revision: revision ?? this.revision,
      seatOwners: seatOwners ?? Map<String, String>.from(this.seatOwners),
      hostDeviceId: hostDeviceId,
      lastAuthorSeatId: lastAuthorSeatId ?? this.lastAuthorSeatId,
      state: state ?? Map<String, dynamic>.from(this.state),
      kind: kind ?? this.kind,
      updatedAt: updatedAt ?? this.updatedAt,
      inviteCode: inviteCode ?? this.inviteCode,
      talk: talk ?? this.talk,
    );
  }

  Map<String, Object?> toJson() => {
    'matchId': matchId,
    'gameId': gameId,
    'revision': revision,
    'seatOwners': seatOwners,
    'hostDeviceId': hostDeviceId,
    'lastAuthorSeatId': lastAuthorSeatId,
    'state': state,
    'kind': kind.name,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'inviteCode': inviteCode,
    'talk': talk.toJson(),
  };

  factory MatchEnvelope.fromJson(Map<String, dynamic> json) {
    final ownersRaw = json['seatOwners'] as Map? ?? const {};
    return MatchEnvelope(
      matchId: json['matchId'] as String,
      gameId: json['gameId'] as String,
      revision: json['revision'] as int? ?? 0,
      seatOwners: {
        for (final e in ownersRaw.entries) e.key.toString(): e.value.toString(),
      },
      hostDeviceId: json['hostDeviceId'] as String? ?? '',
      lastAuthorSeatId: json['lastAuthorSeatId'] as String?,
      state: Map<String, dynamic>.from(json['state'] as Map),
      kind: TransportKind.values.byName(
        json['kind'] as String? ?? TransportKind.offline.name,
      ),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      inviteCode: json['inviteCode'] as String?,
      talk: TableTalk.fromJson(json['talk']),
    );
  }

  /// Bare FarkleMatch JSON from builds that predate envelopes.
  factory MatchEnvelope.wrapLegacy({
    required Map<String, dynamic> state,
    required String deviceId,
    String gameId = 'farkle',
  }) {
    final players = state['players'] as List? ?? const [];
    final owners = <String, String>{};
    for (final raw in players) {
      if (raw is Map && raw['id'] != null) {
        owners[raw['id'].toString()] = deviceId;
      }
    }
    if (owners.isEmpty) {
      owners['p0'] = deviceId;
    }
    return MatchEnvelope(
      matchId: 'legacy-local',
      gameId: gameId,
      revision: 0,
      seatOwners: owners,
      hostDeviceId: deviceId,
      state: state,
      kind: TransportKind.offline,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  static Map<String, dynamic> jsonMap(Map<String, Object?> raw) {
    return jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
  }
}
