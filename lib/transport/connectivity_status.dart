import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import 'network_status.dart';

/// Phone reachability via connectivity_plus. Airplane → [isOnline] false.
class ConnectivityNetworkStatus implements NetworkStatus {
  ConnectivityNetworkStatus({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _online = true;
  bool _lineUp = true;
  bool _started = false;

  @override
  bool get isOnline => _lineUp && _online;

  /// Friends pad airplane pill. Does not brick You vs Lamp or pass-and-play.
  void setLineUp(bool up) {
    if (_lineUp == up) return;
    _lineUp = up;
    if (!_controller.isClosed) _controller.add(isOnline);
  }

  @override
  Stream<bool> get changes => _controller.stream;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final now = await _connectivity.checkConnectivity();
      _set(_hasLink(now));
      _sub = _connectivity.onConnectivityChanged.listen((results) {
        _set(_hasLink(results));
      });
    } catch (_) {
      // Plugin missing or web stub — stay optimistic. Offline modes work.
      _set(true);
    }
  }

  void _set(bool value) {
    if (_online == value) return;
    _online = value;
    if (!_controller.isClosed) _controller.add(value);
  }

  static bool _hasLink(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _controller.close();
  }
}
