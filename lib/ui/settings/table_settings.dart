import 'package:flutter/material.dart';

import '../../session/table_session.dart';
import '../../theme/looks.dart';

/// Gear plus speaker. No [Icon] widgets — the play table tests forbid them.
class TableChrome extends StatelessWidget {
  const TableChrome({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MarkButton(
          key: const Key('sound-toggle'),
          label: session.soundOn ? 'Sound on' : 'Sound off',
          onTap: session.toggleSpeaker,
          child: CustomPaint(
            size: const Size(22, 22),
            painter: _SpeakerPainter(on: session.soundOn),
          ),
        ),
        const SizedBox(width: 6),
        _MarkButton(
          key: const Key('table-settings'),
          label: 'Settings',
          onTap: () => showTableSettings(context, session),
          child: CustomPaint(size: const Size(22, 22), painter: _GearPainter()),
        ),
      ],
    );
  }
}

Future<void> showTableSettings(BuildContext context, TableSession session) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => TableSettingsSheet(session: session),
  );
}

class TableSettingsSheet extends StatelessWidget {
  const TableSettingsSheet({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: const Color(0xFFF8EEDB),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              top: false,
              child: Padding(
                key: const Key('table-settings-sheet'),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Settings',
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(size: 26),
                    ),
                    const SizedBox(height: 12),
                    _Toggle(
                      key: const Key('settings-sfx'),
                      label: 'Sound effects',
                      on: session.sfxOn,
                      onTap: () => session.setSfx(!session.sfxOn),
                    ),
                    _Toggle(
                      key: const Key('settings-music'),
                      label: 'Music',
                      on: session.musicOn,
                      onTap: () => session.setMusic(!session.musicOn),
                    ),
                    _Toggle(
                      key: const Key('settings-voice'),
                      label: 'Voice',
                      on: session.voiceOn,
                      onTap: () => session.setVoice(!session.voiceOn),
                    ),
                    _Toggle(
                      key: const Key('settings-reduce-motion'),
                      label: 'Reduce motion',
                      on: session.reduceMotion,
                      onTap: () =>
                          session.setReduceMotion(!session.reduceMotion),
                    ),
                    const SizedBox(height: 8),
                    Text('Volume', style: NightPalette.inkOnCream(size: 14)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final pair in const [
                          (50, 'Soft'),
                          (80, 'Room'),
                          (100, 'Full'),
                        ])
                          _Choice(
                            key: Key('settings-volume-${pair.$1}'),
                            label: pair.$2,
                            selected: session.volumePercent == pair.$1,
                            onTap: () => session.setVolumePercent(pair.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Animation speed',
                      style: NightPalette.inkOnCream(size: 14),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final pair in const [
                          (80, 'Slow'),
                          (100, 'Normal'),
                          (125, 'Fast'),
                        ])
                          _Choice(
                            key: Key('settings-speed-${pair.$1}'),
                            label: pair.$2,
                            selected: session.animPercent == pair.$1,
                            onTap: () => session.setAnimPercent(pair.$1),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: on ? const Color(0xFF1B4332) : const Color(0xFFFFF6E4),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.centerLeft,
            child: Text(
              '$label · ${on ? 'On' : 'Off'}',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: on ? const Color(0xFFF6EAD0) : const Color(0xFF2A1A10),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF1B4332) : const Color(0xFFFFF6E4),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontWeight: FontWeight.w700,
              color: selected
                  ? const Color(0xFFF6EAD0)
                  : const Color(0xFF2A1A10),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xCC2A160C),
            border: Border.all(color: const Color(0xFFC9A25A)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GearPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFF3E7CF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, size.width * 0.22, p);
    for (var i = 0; i < 6; i++) {
      final a = i * 1.047;
      final o = Offset(
        c.dx + size.width * 0.34 * _c(a),
        c.dy + size.width * 0.34 * _s(a),
      );
      canvas.drawCircle(o, 1.7, Paint()..color = const Color(0xFFF3E7CF));
    }
  }

  double _c(double a) => a == 0 ? 1 : _cos(a);
  double _s(double a) => _sin(a);
  double _cos(double a) {
    var x = 1.0, t = 1.0;
    for (var n = 1; n <= 6; n++) {
      t *= -a * a / ((2 * n - 1) * (2 * n));
      x += t;
    }
    return x;
  }

  double _sin(double a) {
    var x = a, t = a;
    for (var n = 1; n <= 6; n++) {
      t *= -a * a / ((2 * n) * (2 * n + 1));
      x += t;
    }
    return x;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SoundMark extends StatelessWidget {
  const SoundMark({super.key, required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(22, 22),
      painter: _SpeakerPainter(on: on),
    );
  }
}

class _SpeakerPainter extends CustomPainter {
  _SpeakerPainter({required this.on});

  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFF3E7CF);
    final body = Path()
      ..moveTo(size.width * 0.18, size.height * 0.38)
      ..lineTo(size.width * 0.38, size.height * 0.38)
      ..lineTo(size.width * 0.58, size.height * 0.18)
      ..lineTo(size.width * 0.58, size.height * 0.82)
      ..lineTo(size.width * 0.38, size.height * 0.62)
      ..lineTo(size.width * 0.18, size.height * 0.62)
      ..close();
    canvas.drawPath(body, paint);
    final wave = Paint()
      ..color = const Color(0xFFF3E7CF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    if (on) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(size.width * 0.58, size.height * 0.5),
          radius: size.width * 0.18,
        ),
        -0.8,
        1.6,
        false,
        wave,
      );
    } else {
      canvas.drawLine(
        Offset(size.width * 0.68, size.height * 0.32),
        Offset(size.width * 0.9, size.height * 0.68),
        wave,
      );
      canvas.drawLine(
        Offset(size.width * 0.9, size.height * 0.32),
        Offset(size.width * 0.68, size.height * 0.68),
        wave,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpeakerPainter oldDelegate) =>
      oldDelegate.on != on;
}
