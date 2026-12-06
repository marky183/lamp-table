import 'dart:math';

import 'package:flutter/material.dart';

/// Local seat at this table. Online later reuses [seatId]. No account required.
class SeatProfile {
  const SeatProfile({
    required this.displayName,
    required this.chipIndex,
    this.seatId = '',
  });

  final String displayName;
  final int chipIndex;
  final String seatId;

  static const empty = SeatProfile(displayName: '', chipIndex: 2);

  bool get isComplete => displayName.trim().length >= 2;

  String get name => displayName.trim();

  Color get chipColor =>
      SeatChip.swatches[chipIndex.clamp(0, SeatChip.swatches.length - 1)].color;

  SeatProfile ensureId([Random? rng]) {
    if (seatId.isNotEmpty) return this;
    return copyWith(seatId: _mintId(rng));
  }

  static String _mintId([Random? rng]) {
    final r = rng ?? Random();
    final buf = StringBuffer('seat_');
    for (var i = 0; i < 10; i++) {
      buf.write(r.nextInt(36).toRadixString(36));
    }
    return buf.toString();
  }

  SeatProfile copyWith({String? displayName, int? chipIndex, String? seatId}) {
    return SeatProfile(
      displayName: displayName ?? this.displayName,
      chipIndex: chipIndex ?? this.chipIndex,
      seatId: seatId ?? this.seatId,
    );
  }

  Map<String, Object?> toJson() => {
    'displayName': displayName,
    'chipIndex': chipIndex,
    'seatId': seatId,
  };

  factory SeatProfile.fromJson(Map<String, dynamic> json) {
    return SeatProfile(
      displayName: json['displayName'] as String? ?? '',
      chipIndex: json['chipIndex'] as int? ?? 2,
      seatId: json['seatId'] as String? ?? '',
    );
  }
}

class SeatChip {
  const SeatChip(this.label, this.color);

  final String label;
  final Color color;

  static const swatches = [
    SeatChip('Ivory', Color(0xFFF3E6D0)),
    SeatChip('Felt', Color(0xFF1A4A3A)),
    SeatChip('Brass', Color(0xFFC9A24A)),
    SeatChip('Wine', Color(0xFF6A2A32)),
    SeatChip('Ink', Color(0xFF1A1208)),
    SeatChip('Lamp', Color(0xFFE8A04A)),
  ];
}
