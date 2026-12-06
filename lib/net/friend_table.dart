import 'dart:math';

import '../persist/seat_profile.dart';

/// Four-character invite, same alphabet the Friends pad prints.
class InviteCode {
  InviteCode._();

  static const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String mint([Random? rng]) {
    final r = rng ?? Random();
    final buf = StringBuffer();
    for (var i = 0; i < 4; i++) {
      buf.write(alphabet[r.nextInt(alphabet.length)]);
    }
    return buf.toString();
  }
}

/// One shared Farkle table keyed by an invite code. Seats are claims, not
/// engine players — the match JSON is a blob the transport never scores.
class FriendTable {
  FriendTable({
    required this.code,
    required this.gameId,
    required this.host,
    this.guest,
    this.matchJson,
    this.revision = 0,
  });

  final String code;
  final String gameId;
  TableClaim host;
  TableClaim? guest;
  Map<String, dynamic>? matchJson;
  int revision;

  bool get guestEmpty => guest == null;

  TableClaim? claimForPlayer(String playerId) {
    if (playerId == 'p0') return host;
    if (playerId == 'p1') return guest;
    return null;
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'gameId': gameId,
    'host': host.toJson(),
    'guest': guest?.toJson(),
    'match': matchJson,
    'revision': revision,
  };

  factory FriendTable.fromJson(Map<String, dynamic> json) {
    return FriendTable(
      code: json['code'] as String,
      gameId: json['gameId'] as String? ?? 'farkle',
      host: TableClaim.fromJson(Map<String, dynamic>.from(json['host'] as Map)),
      guest: json['guest'] == null
          ? null
          : TableClaim.fromJson(
              Map<String, dynamic>.from(json['guest'] as Map),
            ),
      matchJson: json['match'] == null
          ? null
          : Map<String, dynamic>.from(json['match'] as Map),
      revision: json['revision'] as int? ?? 0,
    );
  }
}

class TableClaim {
  const TableClaim({
    required this.seatId,
    required this.displayName,
    required this.chipIndex,
  });

  final String seatId;
  final String displayName;
  final int chipIndex;

  factory TableClaim.fromProfile(SeatProfile profile) {
    return TableClaim(
      seatId: profile.ensureId().seatId,
      displayName: profile.name,
      chipIndex: profile.chipIndex,
    );
  }

  Map<String, Object?> toJson() => {
    'seatId': seatId,
    'displayName': displayName,
    'chipIndex': chipIndex,
  };

  factory TableClaim.fromJson(Map<String, dynamic> json) {
    return TableClaim(
      seatId: json['seatId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Friend',
      chipIndex: json['chipIndex'] as int? ?? 2,
    );
  }
}

enum LocalChair { host, guest }
