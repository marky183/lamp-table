import 'dart:async';
import 'dart:math';

import '../engine/errors.dart';
import '../engine/game_module.dart';
import 'game_transport.dart';
import 'match_envelope.dart';
import 'table_talk.dart';

/// JS bitwise ops are 32-bit. `1 << 32` is 0 on Flutter web, and
/// `Random.nextInt(0)` throws at hydrate (`RangeError: max must be in range`).
const int idSaltMax = 0x7fffffff;

String _hexSalt() =>
    Random().nextInt(idSaltMax).toRadixString(16).padLeft(8, '0');

String newMatchId() {
  final n = DateTime.now().toUtc().microsecondsSinceEpoch;
  return 'm-$n-${_hexSalt()}';
}

String newDeviceId() {
  final n = DateTime.now().toUtc().microsecondsSinceEpoch;
  return 'd-$n-${_hexSalt()}';
}

String shortInviteCode(String matchId) {
  final tail = matchId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
  if (tail.length <= 6) return tail.toUpperCase();
  return tail.substring(tail.length - 6).toUpperCase();
}

/// This phone is the table. Solo AI and pass-and-play live here.
///
/// Always available, including airplane mode. The host device owns every seat.
class OfflineTransport extends AuthorizingTransport {
  OfflineTransport();

  MatchEnvelope? _current;
  Object? _live;
  final _watchers = <String, StreamController<MatchEnvelope>>{};

  Object? get liveMatch => _live;

  MatchEnvelope? get current => _current;

  @override
  TransportKind get kind => TransportKind.offline;

  @override
  bool get requiresNetwork => false;

  @override
  bool get hostOwnsEverySeat => true;

  /// Bind a live match (tests assign `session.match` directly).
  MatchEnvelope attach({
    required Object match,
    required GameModule module,
    required String deviceId,
    String? matchId,
    TableTalk? talk,
  }) {
    final seats = module.seatIds(match);
    _live = match;
    _current = MatchEnvelope(
      matchId:
          matchId ?? _current?.matchId ?? 'local-${identityHashCode(match)}',
      gameId: module.id,
      revision: _current?.revision ?? 0,
      seatOwners: {for (final id in seats) id: deviceId},
      hostDeviceId: deviceId,
      state: MatchEnvelope.jsonMap(module.encode(match)),
      kind: TransportKind.offline,
      updatedAt: DateTime.now().toUtc(),
      talk: talk ?? _current?.talk ?? const TableTalk(),
    );
    return _current!;
  }

  /// After the local AI mutates [match] without a submit.
  MatchEnvelope commitLive(Object match, GameModule module) {
    _live = match;
    final now = _current;
    if (now == null) {
      throw StateError('commitLive before attach/host');
    }
    _current = now.copyWith(
      revision: now.revision + 1,
      lastAuthorSeatId: module.actorSeatId(match),
      state: MatchEnvelope.jsonMap(module.encode(match)),
      updatedAt: DateTime.now().toUtc(),
    );
    _emit(_current!);
    return _current!;
  }

  @override
  Future<MatchEnvelope> host({
    required String matchId,
    required GameModule module,
    required Object match,
    required String hostDeviceId,
    required Map<String, String> seatOwners,
    String? inviteCode,
  }) async {
    _live = match;
    _current = MatchEnvelope(
      matchId: matchId,
      gameId: module.id,
      revision: 0,
      seatOwners: Map<String, String>.from(seatOwners),
      hostDeviceId: hostDeviceId,
      state: MatchEnvelope.jsonMap(module.encode(match)),
      kind: TransportKind.offline,
      updatedAt: DateTime.now().toUtc(),
      inviteCode: inviteCode,
    );
    _emit(_current!);
    return _current!;
  }

  @override
  Future<MatchEnvelope?> load(String matchId) async {
    if (_current?.matchId == matchId) return _current;
    return null;
  }

  void restore(MatchEnvelope envelope, Object match) {
    _current = envelope;
    _live = match;
  }

  @override
  Future<MatchEnvelope> submit({
    required String matchId,
    required String authorSeatId,
    required String authorDeviceId,
    required Map<String, Object?> command,
    required GameModule module,
    int? expectedRevision,
  }) async {
    final env = _current;
    if (env == null || env.matchId != matchId) {
      throw StateError('offline table is not holding $matchId');
    }
    final match = _live ?? module.decode(env.state);
    _live = match;
    assertMaySubmit(
      envelope: env,
      authorSeatId: authorSeatId,
      authorDeviceId: authorDeviceId,
      module: module,
      match: match,
      expectedRevision: expectedRevision,
    );
    module.apply(match: match, command: command, authorSeatId: authorSeatId);
    _current = env.copyWith(
      revision: env.revision + 1,
      lastAuthorSeatId: authorSeatId,
      state: MatchEnvelope.jsonMap(module.encode(match)),
      updatedAt: DateTime.now().toUtc(),
    );
    _emit(_current!);
    return _current!;
  }

  @override
  Future<MatchEnvelope> patchTalk({
    required String matchId,
    required String authorSeatId,
    required String authorDeviceId,
    required TableTalkBeat beat,
  }) async {
    final env = _current;
    if (env == null || env.matchId != matchId) {
      throw StateError('offline table is not holding $matchId');
    }
    assertMayTalk(
      envelope: env,
      authorSeatId: authorSeatId,
      authorDeviceId: authorDeviceId,
    );
    if (beat.fromSeatId != authorSeatId) {
      throw const IllegalCommand('talk must be from your chair');
    }
    _current = env.copyWith(
      talk: env.talk.plus(beat),
      updatedAt: DateTime.now().toUtc(),
    );
    _emit(_current!);
    return _current!;
  }

  @override
  Stream<MatchEnvelope> watch(String matchId) {
    final existing = _watchers[matchId];
    if (existing != null) return existing.stream;
    final controller = StreamController<MatchEnvelope>.broadcast();
    _watchers[matchId] = controller;
    final env = _current;
    if (env != null && env.matchId == matchId) {
      scheduleMicrotask(() {
        if (!controller.isClosed) controller.add(env);
      });
    }
    return controller.stream;
  }

  @override
  Future<void> abandon(String matchId) async {
    if (_current?.matchId == matchId) {
      _current = null;
      _live = null;
    }
    final watcher = _watchers.remove(matchId);
    await watcher?.close();
  }

  void _emit(MatchEnvelope env) {
    _watchers[env.matchId]?.add(env);
  }
}
