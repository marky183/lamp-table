import '../engine/errors.dart';

/// Short beats on a friends table. Not a DM thread — last few lines on the felt.
enum TableTalkKind { reaction, note, chair }

class TableTalkBeat {
  const TableTalkBeat({
    required this.id,
    required this.fromSeatId,
    required this.text,
    required this.kind,
    required this.at,
    this.forSeatId,
  });

  final String id;
  final String fromSeatId;
  final String text;
  final TableTalkKind kind;
  final DateTime at;

  /// Empty-chair note: shown when that seat sits down.
  final String? forSeatId;

  Map<String, Object?> toJson() => {
    'id': id,
    'fromSeatId': fromSeatId,
    'text': text,
    'kind': kind.name,
    'at': at.toUtc().toIso8601String(),
    'forSeatId': forSeatId,
  };

  factory TableTalkBeat.fromJson(Map<String, dynamic> json) {
    return TableTalkBeat(
      id: json['id'] as String? ?? '',
      fromSeatId: json['fromSeatId'] as String? ?? '',
      text: json['text'] as String? ?? '',
      kind: TableTalkKind.values.byName(
        json['kind'] as String? ?? TableTalkKind.note.name,
      ),
      at:
          DateTime.tryParse(json['at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      forSeatId: json['forSeatId'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TableTalkBeat &&
        other.id == id &&
        other.fromSeatId == fromSeatId &&
        other.text == text &&
        other.kind == kind &&
        other.at == at &&
        other.forSeatId == forSeatId;
  }

  @override
  int get hashCode => Object.hash(id, fromSeatId, text, kind, at, forSeatId);
}

class TableTalk {
  const TableTalk([this.beats = const []]);

  static const empty = TableTalk();
  static const maxBeats = 8;
  static const maxNoteChars = 72;

  static const canned = [
    'Nice bank.',
    'Oof.',
    'Hot dice.',
    'Your toss.',
    "I'll wait.",
    'Come sit.',
    'Well played.',
    'Pass the tray.',
  ];

  final List<TableTalkBeat> beats;

  bool get isEmpty => beats.isEmpty;

  static String sanitize(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.length <= maxNoteChars) return trimmed;
    return trimmed.substring(0, maxNoteChars).trim();
  }

  TableTalk plus(TableTalkBeat beat) {
    final text = sanitize(beat.text);
    if (text.isEmpty) throw const IllegalCommand('nothing to put on the felt');
    if (beat.fromSeatId.isEmpty) {
      throw const IllegalCommand('talk needs a chair');
    }
    if (beat.kind == TableTalkKind.chair &&
        (beat.forSeatId == null || beat.forSeatId!.isEmpty)) {
      throw const IllegalCommand('chair notes need an empty seat');
    }
    final cleaned = TableTalkBeat(
      id: beat.id.isEmpty ? _freshId() : beat.id,
      fromSeatId: beat.fromSeatId,
      text: text,
      kind: beat.kind,
      at: beat.at,
      forSeatId: beat.kind == TableTalkKind.chair ? beat.forSeatId : null,
    );
    var next = <TableTalkBeat>[
      for (final b in beats)
        if (!(cleaned.kind == TableTalkKind.chair &&
            b.kind == TableTalkKind.chair &&
            b.forSeatId == cleaned.forSeatId))
          b,
      cleaned,
    ];
    if (next.length > maxBeats) {
      next = next.sublist(next.length - maxBeats);
    }
    return TableTalk(List<TableTalkBeat>.unmodifiable(next));
  }

  TableTalkBeat? chairNoteFor(String seatId) {
    for (final beat in beats.reversed) {
      if (beat.kind == TableTalkKind.chair && beat.forSeatId == seatId) {
        return beat;
      }
    }
    return null;
  }

  /// Latest line the [viewerSeatId] should see on the felt. Chair notes for
  /// someone else stay in their chair, not in a thread.
  String? feltLine(String viewerSeatId, String Function(String seatId) nameOf) {
    for (final beat in beats.reversed) {
      if (beat.kind == TableTalkKind.chair) {
        if (beat.forSeatId == viewerSeatId) {
          return '${nameOf(beat.fromSeatId)} left this in your chair · ${beat.text}';
        }
        continue;
      }
      return '${nameOf(beat.fromSeatId)} · ${beat.text}';
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'beats': [for (final b in beats) b.toJson()],
  };

  factory TableTalk.fromJson(Object? raw) {
    if (raw is List) {
      return TableTalk([
        for (final item in raw)
          if (item is Map)
            TableTalkBeat.fromJson(Map<String, dynamic>.from(item)),
      ]);
    }
    if (raw is Map) {
      final beats = raw['beats'];
      if (beats is List) {
        return TableTalk.fromJson(beats);
      }
    }
    return const TableTalk();
  }

  static String _freshId() {
    final n = DateTime.now().toUtc().microsecondsSinceEpoch;
    return 't-$n';
  }

  @override
  bool operator ==(Object other) {
    if (other is! TableTalk || other.beats.length != beats.length) return false;
    for (var i = 0; i < beats.length; i++) {
      if (other.beats[i] != beats[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(beats);
}
