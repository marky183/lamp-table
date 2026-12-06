import '../engine/errors.dart';
import '../engine/game_module.dart';
import 'game_transport.dart';
import 'match_envelope.dart';
import 'network_status.dart';
import 'table_talk.dart';

/// Firestore-backed friend async. Ready to flip on once a project exists.
///
/// This environment has no Firebase credentials, so every network method
/// throws [FirebaseNotConfigured]. The method signatures, document shape,
/// and authorship checks match [LocalOnlineTransport].
///
/// Flip on:
/// 1. Follow `firebase/README.md` (Auth anonymous / email-link, Firestore).
/// 2. Add `firebase_core`, `firebase_auth`, `cloud_firestore` to pubspec.
/// 3. Replace the method bodies here with the snippets in that README.
/// 4. Construct [FirebaseTransport] from `main.dart` when
///    [FirebaseTransport.isConfigured] is true.
///
/// Never put API keys or `google-services.json` in git. Use `--dart-define`
/// or the native Firebase config files, which stay out of the repo.
class FirebaseTransport extends OnlineAsyncTransport {
  FirebaseTransport({required this.network});

  final NetworkStatus network;

  /// True when a Firebase project was injected at build time.
  ///
  /// `flutter run --dart-define=LAMP_FIREBASE=true` plus the native
  /// config files. There is no project in this environment.
  static bool get isConfigured =>
      const bool.fromEnvironment('LAMP_FIREBASE', defaultValue: false);

  void _requireOnline() {
    if (!network.isOnline) {
      throw const TransportOffline(
        'Airplane mode — friend async is paused. You vs Lamp and pass-and-play still work.',
      );
    }
  }

  Never _notConfigured() {
    throw const FirebaseNotConfigured();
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
    _notConfigured();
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
    _notConfigured();
  }

  @override
  Future<MatchEnvelope?> load(String matchId) async {
    _requireOnline();
    _notConfigured();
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
    _notConfigured();
  }

  @override
  Future<MatchEnvelope> patchTalk({
    required String matchId,
    required String authorSeatId,
    required String authorDeviceId,
    required TableTalkBeat beat,
  }) async {
    _requireOnline();
    _notConfigured();
  }

  @override
  Stream<MatchEnvelope> watch(String matchId) {
    return Stream.error(const FirebaseNotConfigured());
  }

  @override
  Future<void> abandon(String matchId) async {
    _requireOnline();
    _notConfigured();
  }
}
