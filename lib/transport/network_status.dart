import 'dart:async';

/// Reachability the transports consult. Offline modes ignore this.
abstract class NetworkStatus {
  bool get isOnline;

  Stream<bool> get changes;
}

/// Tests and phones with no connectivity plugin.
class ManualNetworkStatus implements NetworkStatus {
  ManualNetworkStatus({bool online = true}) {
    _online = online;
  }

  bool _online = true;
  final _controller = StreamController<bool>.broadcast();

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> get changes => _controller.stream;

  void setOnline(bool value) {
    if (_online == value) return;
    _online = value;
    _controller.add(value);
  }

  Future<void> dispose() => _controller.close();
}

/// Optimistic default: assume a link until something proves otherwise.
///
/// Wired to [connectivity_plus] from `main.dart` when that plugin is present.
/// Airplane mode is [ManualNetworkStatus.setOnline] in tests and the
/// connectivity listener in production.
class AlwaysOnline implements NetworkStatus {
  const AlwaysOnline();

  @override
  bool get isOnline => true;

  @override
  Stream<bool> get changes => const Stream.empty();
}
