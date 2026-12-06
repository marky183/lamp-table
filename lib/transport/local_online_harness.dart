import 'dart:async';

import '../engine/errors.dart';
import '../engine/game_module.dart';
import 'game_transport.dart';
import 'match_envelope.dart';
import 'network_status.dart';
import 'offline_transport.dart';
import 'table_talk.dart';

/// In-memory two-seat stand-in for Firestore. Same envelope, same authorship.
///
/// Two [TableSession]s in one isolate (tests, or a debug second seat) share
/// a [LocalOnlineBus]. Flip to [FirebaseTransport] by constructing it
/// instead — the session talks only to [OnlineAsyncTransport].
class LocalOnlineBus {
  LocalOnlineBus();

  /// Process-wide bus for a same-phone harness. Tests should construct
  /// their own so they do not leak state.
  static final shared = LocalOnlineBus();

  final Map<String, MatchEnvelope> matches = {};
  final Map<String, String> inviteIndex = {};
  final _watchers = <String, StreamController<MatchEnvelope>>{};

  Stream<MatchEnvelope> watch(String matchId) {
    return _watchers
        .putIfAbsent(matchId, () => StreamController<MatchEnvelope>.broadcast())
        .stream;
  }

  MatchEnvelope put(MatchEnvelope envelope) {
    matches[envelope.matchId] = envelope;
    final code = envelope.inviteCode;
    if (code != null && code.isNotEmpty) {
      inviteIndex[code.toUpperCase()] = envelope.matchId;
    }
    _watchers[envelope.matchId]?.add(envelope);
    return envelope;
  }

  MatchEnvelope? get(String matchId) => matches[matchId];

  MatchEnvelope? byInvite(String code) {
    final id = inviteIndex[code.toUpperCase()];
    if (id == null) return null;
    return matches[id];
  }

  void remove(String matchId) {
    final env = matches.remove(matchId);
    if (env?.inviteCode != null) {
      inviteIndex.remove(env!.inviteCode!.toUpperCase());
    }
  }

  void reset() {
    matches.clear();
    inviteIndex.clear();
  }
}

class LocalOnlineTransport extends OnlineAsyncTransport {
  LocalOnlineTransport({required this.bus, required this.network});

  final LocalOnlineBus bus;
  final NetworkStatus network;

  void _requireOnline() {
    if (!network.isOnline) {
      throw const TransportOffline(
        'Airplane mode — friend async is paused. You vs Lamp and pass-and-play still work.',
      );
    }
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
    _requireOnline();
    final env = MatchEnvelope(
      matchId: matchId,
      gameId: module.id,
      revision: 0,
      seatOwners: Map<String, String>.from(seatOwners),
      hostDeviceId: hostDeviceId,
      state: MatchEnvelope.jsonMap(module.encode(match)),
      kind: TransportKind.onlineAsync,
      updatedAt: DateTime.now().toUtc(),
      inviteCode: inviteCode ?? shortInviteCode(matchId),
    );
    return bus.put(env);
  }

  @override
  Future<MatchEnvelope> join({
    required String matchId,
    required String deviceId,
    required String seatId,
    String? displayName,
    required GameModule module,
  }) async {
    _requireOnline();
    final existing = bus.get(matchId) ?? bus.byInvite(matchId);
    if (existing == null) {
      throw IllegalCommand('no open table $matchId');
    }
    final owner = existing.ownerOf(seatId) ?? '';
    if (owner.isNotEmpty && owner != deviceId) {
      throw NotYourSeat(seatId: seatId, deviceId: deviceId);
    }
    final match = module.decode(existing.state);
    final seats = Map<String, String>.from(existing.seatOwners);
    seats[seatId] = deviceId;
    if (displayName != null && displayName.trim().length >= 2) {
      module.apply(
        match: match,
        command: {
          'action': 'renameSeat',
          'seatId': seatId,
          'name': displayName.trim(),
        },
        authorSeatId: seatId,
      );
    }
    final next = existing.copyWith(
      revision: existing.revision + 1,
      seatOwners: seats,
      state: MatchEnvelope.jsonMap(module.encode(match)),
      updatedAt: DateTime.now().toUtc(),
    );
    return bus.put(next);
  }

  @override
  Future<MatchEnvelope?> load(String matchId) async {
    return bus.get(matchId) ?? bus.byInvite(matchId);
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
    _requireOnline();
    final env = bus.get(matchId);
    if (env == null) throw IllegalCommand('no open table $matchId');
    final match = module.decode(env.state);
    assertMaySubmit(
      envelope: env,
      authorSeatId: authorSeatId,
      authorDeviceId: authorDeviceId,
      module: module,
      match: match,
      expectedRevision: expectedRevision,
    );
    module.apply(match: match, command: command, authorSeatId: authorSeatId);
    final next = env.copyWith(
      revision: env.revision + 1,
      lastAuthorSeatId: authorSeatId,
      state: MatchEnvelope.jsonMap(module.encode(match)),
      updatedAt: DateTime.now().toUtc(),
    );
    return bus.put(next);
  }

  @override
  Future<MatchEnvelope> patchTalk({
    required String matchId,
    required String authorSeatId,
    required String authorDeviceId,
    required TableTalkBeat beat,
  }) async {
    _requireOnline();
    final env = bus.get(matchId);
    if (env == null) throw IllegalCommand('no open table $matchId');
    assertMayTalk(
      envelope: env,
      authorSeatId: authorSeatId,
      authorDeviceId: authorDeviceId,
    );
    if (beat.fromSeatId != authorSeatId) {
      throw const IllegalCommand('talk must be from your chair');
    }
    final next = env.copyWith(
      talk: env.talk.plus(beat),
      updatedAt: DateTime.now().toUtc(),
    );
    return bus.put(next);
  }

  @override
  Stream<MatchEnvelope> watch(String matchId) => bus.watch(matchId);

  @override
  Future<void> abandon(String matchId) async {
    bus.remove(matchId);
  }
}
