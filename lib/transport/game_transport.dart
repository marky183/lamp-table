import '../engine/errors.dart';
import '../engine/game_module.dart';
import 'match_envelope.dart';
import 'table_talk.dart';

/// How turns leave this phone. Same engine either way.
///
/// - [OfflineTransport] — this device is the table.
/// - [OnlineAsyncTransport] — friend async; Firestore or the local harness.
abstract class GameTransport {
  TransportKind get kind;

  /// Offline play never consults the network. Online async does.
  bool get requiresNetwork;

  Future<MatchEnvelope> host({
    required String matchId,
    required GameModule module,
    required Object match,
    required String hostDeviceId,
    required Map<String, String> seatOwners,
    String? inviteCode,
  });

  Future<MatchEnvelope?> load(String matchId);

  /// Apply [command] from [authorSeatId] owned by [authorDeviceId].
  ///
  /// Throws [NotYourTurn], [NotYourSeat], [IllegalCommand],
  /// [RevisionConflict], or [TransportOffline].
  Future<MatchEnvelope> submit({
    required String matchId,
    required String authorSeatId,
    required String authorDeviceId,
    required Map<String, Object?> command,
    required GameModule module,
    int? expectedRevision,
  });

  Stream<MatchEnvelope> watch(String matchId);

  Future<void> abandon(String matchId);

  /// Put a short beat on the felt. Does **not** bump [MatchEnvelope.revision]
  /// so a waiting chair can leave a note without stealing the turn lock.
  Future<MatchEnvelope> patchTalk({
    required String matchId,
    required String authorSeatId,
    required String authorDeviceId,
    required TableTalkBeat beat,
  });
}

/// Shared authorship + revision checks. Subclasses persist the envelope.
abstract class AuthorizingTransport implements GameTransport {
  /// Offline tables let the host device sit in every human chair.
  bool get hostOwnsEverySeat => false;

  void assertMaySubmit({
    required MatchEnvelope envelope,
    required String authorSeatId,
    required String authorDeviceId,
    required GameModule module,
    required Object match,
    int? expectedRevision,
  }) {
    if (expectedRevision != null && expectedRevision != envelope.revision) {
      throw RevisionConflict(
        expected: expectedRevision,
        actual: envelope.revision,
      );
    }
    final owner = envelope.ownerOf(authorSeatId) ?? '';
    final hostProxy =
        hostOwnsEverySeat && authorDeviceId == envelope.hostDeviceId;
    if (!hostProxy && owner != authorDeviceId) {
      throw NotYourSeat(seatId: authorSeatId, deviceId: authorDeviceId);
    }
    // Rename is metadata; turn commands still check the chair below.
  }

  void assertMayTalk({
    required MatchEnvelope envelope,
    required String authorSeatId,
    required String authorDeviceId,
  }) {
    final owner = envelope.ownerOf(authorSeatId) ?? '';
    final hostProxy =
        hostOwnsEverySeat && authorDeviceId == envelope.hostDeviceId;
    if (!hostProxy && owner != authorDeviceId) {
      throw NotYourSeat(seatId: authorSeatId, deviceId: authorDeviceId);
    }
  }
}

/// Friend-async: two devices, turns travel as envelope revisions.
abstract class OnlineAsyncTransport extends AuthorizingTransport {
  @override
  TransportKind get kind => TransportKind.onlineAsync;

  @override
  bool get requiresNetwork => true;

  @override
  bool get hostOwnsEverySeat => false;

  Future<MatchEnvelope> join({
    required String matchId,
    required String deviceId,
    required String seatId,
    String? displayName,
    required GameModule module,
  });
}
