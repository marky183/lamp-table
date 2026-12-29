import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Shake-to-roll on phones. Web and desktops keep the Roll button.
class ShakeListener extends StatefulWidget {
  const ShakeListener({
    super.key,
    required this.enabled,
    required this.onShake,
    required this.child,
  });

  final bool enabled;
  final VoidCallback onShake;
  final Widget child;

  @override
  State<ShakeListener> createState() => _ShakeListenerState();
}

class _ShakeListenerState extends State<ShakeListener> {
  StreamSubscription<AccelerometerEvent>? _sub;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  double _lastMag = 0;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _listen() async {
    if (kIsWeb) return;
    try {
      _sub = accelerometerEventStream().listen(
        (event) {
          if (!widget.enabled) return;
          final mag = math.sqrt(
            event.x * event.x + event.y * event.y + event.z * event.z,
          );
          final delta = (mag - _lastMag).abs();
          _lastMag = mag;
          if (delta < 11) return;
          final now = DateTime.now();
          if (now.difference(_last) < const Duration(milliseconds: 900)) {
            return;
          }
          _last = now;
          widget.onShake();
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {
      // Sensors are optional. Roll still works.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
