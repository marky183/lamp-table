import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../audio/table_audio.dart';
import '../../engine/score_copy.dart';
import '../../theme/looks.dart';

/// Engraved rail marks — carved plaque ticks, not Material Symbols.
enum RailMark {
  friends,
  you,
  unlock,
  kids,
  score,
  talk,
  back,
  leave,
  hand,
  help,
  hall,
}

/// Dark walnut inlay in the rail — ivory type, optional engraved mark. Not a FAB.
class RailPlaque extends StatelessWidget {
  const RailPlaque({
    super.key,
    required this.label,
    required this.onTap,
    this.mark,
    @Deprecated('Use mark') this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final RailMark? mark;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        TableAudio.instance.cue(TableSfx.tap);
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: const WalnutRailPainter(),
        child: SizedBox(
          height: 50,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mark != null) ...[
                    CustomPaint(
                      key: ValueKey(mark),
                      size: const Size(13, 13),
                      painter: RailMarkPainter(mark!),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: NightPalette.ivoryOnWalnut(
                        size: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cut a dark well into the rail. Ivory type sits in the hole — never gold-on-tan.
class WalnutRailPainter extends CustomPainter {
  const WalnutRailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 6, size.width - 4, size.height - 12),
      const Radius.circular(7),
    );
    canvas.drawRRect(r.inflate(1.6), Paint()..color = const Color(0xFF0C0604));
    canvas.drawRRect(r, Paint()..color = const Color(0xFF3A2416));
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRect(
      r.outerRect,
      Looks.imageTile(
        Looks.walnut,
        scale: 0.55,
        fallback: const Color(0xFF3A2416),
      ),
    );
    canvas.restore();
    canvas.drawRRect(r, Paint()..color = const Color(0x66120808));
    canvas.drawRRect(
      r,
      Paint()
        ..shader = Looks.linear(
          r.outerRect.topCenter,
          r.outerRect.bottomCenter,
          [
            const Color(0x33E8C989),
            const Color(0x14000000),
            const Color(0x66000000),
          ],
        ),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFF1A1008),
    );
    final brass = Looks.brass;
    canvas.drawRRect(
      r.deflate(1.1),
      brass == null
          ? (Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.8
              ..color = const Color(0x88C4A46A))
          : (Looks.imageTile(brass, scale: 0.35)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RailMarkPainter extends CustomPainter {
  const RailMarkPainter(this.mark);

  final RailMark mark;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = const Color(0xFFF3E6D0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final c = size.center(Offset.zero);
    void rivet(Offset p, [double r = 1.35]) {
      canvas.drawCircle(p, r, ink);
    }

    switch (mark) {
      case RailMark.friends:
        rivet(Offset(c.dx - 2.6, c.dy));
        rivet(Offset(c.dx + 2.6, c.dy));
      case RailMark.you:
        rivet(c, 1.7);
      case RailMark.unlock:
        canvas.drawLine(
          Offset(c.dx - 3.4, c.dy),
          Offset(c.dx + 3.4, c.dy),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx, c.dy - 3.4),
          Offset(c.dx, c.dy + 3.4),
          ink,
        );
      case RailMark.kids:
        canvas.drawLine(
          Offset(c.dx - 3.6, c.dy + 2.2),
          Offset(c.dx - 3.6, c.dy - 2.2),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx, c.dy + 2.2),
          Offset(c.dx, c.dy - 2.2),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx + 3.6, c.dy + 2.2),
          Offset(c.dx + 3.6, c.dy - 2.2),
          ink,
        );
      case RailMark.score:
        canvas.drawLine(
          Offset(2.4, c.dy - 2.4),
          Offset(size.width - 2.4, c.dy - 2.4),
          ink,
        );
        canvas.drawLine(Offset(2.4, c.dy), Offset(size.width - 2.4, c.dy), ink);
        canvas.drawLine(
          Offset(2.4, c.dy + 2.4),
          Offset(size.width - 2.4, c.dy + 2.4),
          ink,
        );
      case RailMark.talk:
        canvas.drawLine(
          Offset(c.dx - 2.4, c.dy - 2.6),
          Offset(c.dx - 2.4, c.dy + 2.6),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx + 2.4, c.dy - 2.6),
          Offset(c.dx + 2.4, c.dy + 2.6),
          ink,
        );
      case RailMark.back:
        canvas.drawLine(
          Offset(c.dx + 3.2, c.dy - 3.4),
          Offset(c.dx - 3.0, c.dy),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx - 3.0, c.dy),
          Offset(c.dx + 3.2, c.dy + 3.4),
          ink,
        );
      case RailMark.leave:
        canvas.drawLine(
          Offset(c.dx - 3.2, c.dy - 3.2),
          Offset(c.dx + 3.2, c.dy + 3.2),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx + 3.2, c.dy - 3.2),
          Offset(c.dx - 3.2, c.dy + 3.2),
          ink,
        );
      case RailMark.hand:
        canvas.drawLine(
          Offset(c.dx - 3.6, c.dy - 2.8),
          Offset(c.dx + 0.4, c.dy),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx + 0.4, c.dy),
          Offset(c.dx - 3.6, c.dy + 2.8),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx + 0.2, c.dy - 2.8),
          Offset(c.dx + 4.2, c.dy),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx + 4.2, c.dy),
          Offset(c.dx + 0.2, c.dy + 2.8),
          ink,
        );
      case RailMark.help:
        canvas.drawArc(
          Rect.fromCircle(center: Offset(c.dx, c.dy - 1.6), radius: 2.35),
          -3.3,
          3.5,
          false,
          ink,
        );
        canvas.drawLine(
          Offset(c.dx, c.dy + 1.15),
          Offset(c.dx, c.dy + 2.15),
          ink,
        );
        canvas.drawCircle(Offset(c.dx, c.dy + 3.85), 0.55, ink);
      case RailMark.hall:
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 7.2, height: 5.6),
          ink,
        );
        canvas.drawLine(
          Offset(c.dx - 2.2, c.dy - 1.1),
          Offset(c.dx + 2.2, c.dy - 1.1),
          ink,
        );
        rivet(Offset(c.dx, c.dy + 1.2), 0.9);
    }
  }

  @override
  bool shouldRepaint(covariant RailMarkPainter oldDelegate) =>
      oldDelegate.mark != mark;
}

/// Dark walnut / felt chip for captions that sat on tan or washed felt.
class FeltSlip extends StatelessWidget {
  const FeltSlip({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const FeltSlipPainter(),
      child: Padding(padding: padding, child: child),
    );
  }
}

class FeltSlipPainter extends CustomPainter {
  const FeltSlipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(
      r,
      Looks.imageTile(Looks.walnut, scale: 0.9, fallback: NightPalette.walnut),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0x66071C16));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0x88C9A24A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cream linen chip — dark ink on paper for race lines and tan strips.
class CreamSlip extends StatelessWidget {
  const CreamSlip({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const CreamSlipPainter(),
      child: Padding(padding: padding, child: child),
    );
  }
}

class CreamSlipPainter extends CustomPainter {
  const CreamSlipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(
      r,
      Looks.imageFill(
        Looks.linen,
        Offset.zero & size,
        fallback: NightPalette.paper,
      ),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xA06A4A20),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Compact walnut control: Back / Leave / Score. Engraved mark + short label.
class WayfindPlaque extends StatelessWidget {
  const WayfindPlaque({
    super.key,
    required this.label,
    required this.mark,
    required this.onTap,
    this.compact = false,
    this.showMark = true,
  });

  final String label;
  final RailMark mark;
  final VoidCallback onTap;
  final bool compact;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        TableAudio.instance.cue(TableSfx.tap);
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: const WalnutRailPainter(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: 48,
            minWidth: compact ? 48 : 64,
          ),
          child: Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(6, 8, 6, 8)
                : const EdgeInsets.fromLTRB(10, 8, 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showMark) ...[
                  CustomPaint(
                    key: ValueKey(mark),
                    size: const Size(12, 12),
                    painter: RailMarkPainter(mark),
                  ),
                  SizedBox(width: compact ? 4 : 6),
                ],
                Text(
                  label,
                  style: NightPalette.ivoryOnWalnut(
                    size: compact ? 11 : 12,
                    letterSpacing: compact ? 0.2 : 0.7,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width next-turn / hand-off plaque. Not a caption.
class HandOffBar extends StatelessWidget {
  const HandOffBar({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = size.shortestSide < 600 && size.width <= size.height;
    return GestureDetector(
      onTap: enabled
          ? () {
              TableAudio.instance.cue(TableSfx.tap);
              onTap();
            }
          : null,
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: RivetedPlaquePainter(kind: PlaqueKind.roll, muted: !enabled),
        child: SizedBox(
          height: phone ? 80 : 68,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CustomPaint(
                  size: const Size(22, 22),
                  painter: const RailMarkPainter(RailMark.hand),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: NightPalette.ivoryOnWalnut(
                      size: phone ? 18 : 20,
                      letterSpacing: 1.2,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cream ivory BANK plaque with brass rivets, as in the turn still.
class BankPlaque extends StatelessWidget {
  const BankPlaque({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.amount,
    this.height = 72,
  });

  final String label;
  final bool enabled;
  final VoidCallback? onTap;
  final String? amount;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ink = enabled ? NightPalette.ink : const Color(0x5C1A1208);
    final tall = height >= 84;
    return GestureDetector(
      onTap: enabled
          ? () {
              TableAudio.instance.cue(TableSfx.tap);
              onTap?.call();
            }
          : null,
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: RivetedPlaquePainter(kind: PlaqueKind.bank, muted: !enabled),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: NightPalette.inkOnCream(
                    size: tall ? 22 : 20,
                    weight: FontWeight.w700,
                    letterSpacing: 3,
                  ).copyWith(color: ink),
                ),
                if (amount != null)
                  Text(
                    amount!,
                    style: NightPalette.inkOnCream(
                      size: tall ? 16 : 14,
                      weight: FontWeight.w600,
                    ).copyWith(color: ink),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Walnut ROLL plaque with a brass frame, rivets, and gold inlay lettering.
class RollPlaque extends StatelessWidget {
  const RollPlaque({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.height = 72,
  });

  final String label;
  final bool enabled;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final parts = label
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final twoLine = parts.length >= 2;
    final ivory = NightPalette.ivory.withValues(alpha: enabled ? 1 : 0.55);
    return GestureDetector(
      onTap: enabled
          ? () {
              TableAudio.instance.cue(TableSfx.tap);
              onTap?.call();
            }
          : null,
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: RivetedPlaquePainter(kind: PlaqueKind.roll, muted: !enabled),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(
            child: twoLine
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        parts.first,
                        textAlign: TextAlign.center,
                        style: NightPalette.ivoryOnWalnut(
                          size: height >= 84 ? 20 : 18,
                          letterSpacing: 2.4,
                          weight: FontWeight.w700,
                        ).copyWith(color: ivory),
                      ),
                      Text(
                        parts.sublist(1).join(' '),
                        textAlign: TextAlign.center,
                        style: NightPalette.ivoryOnWalnut(
                          size: height >= 84 ? 20 : 18,
                          letterSpacing: 3.2,
                          weight: FontWeight.w800,
                        ).copyWith(color: ivory),
                      ),
                    ],
                  )
                : Text(
                    label,
                    textAlign: TextAlign.center,
                    style: NightPalette.ivoryOnWalnut(
                      size: height >= 84 ? 22 : 20,
                      letterSpacing: 3,
                      weight: FontWeight.w700,
                    ).copyWith(color: ivory),
                  ),
          ),
        ),
      ),
    );
  }
}

enum PlaqueKind { bank, roll }

class RivetedPlaquePainter extends CustomPainter {
  const RivetedPlaquePainter({required this.kind, this.muted = false});

  final PlaqueKind kind;
  final bool muted;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas.drawShadow(
      Path()..addRRect(r),
      Colors.black.withValues(alpha: muted ? 0.22 : 0.55),
      muted ? 6 : 12,
      true,
    );

    if (kind == PlaqueKind.roll) {
      canvas.drawRRect(r, Paint()..color = const Color(0xFF2A160C));
      canvas.drawRRect(
        r,
        Looks.imageTile(
          Looks.walnut,
          scale: 0.7,
          fallback: const Color(0xFF2A160C),
        ),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0x66120806));
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = const Color(0xFFC9A24A),
      );
      canvas.drawRRect(
        r.deflate(3.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = const Color(0x66F0D7A0),
      );
    } else {
      canvas.drawRRect(
        r,
        Paint()
          ..color = muted ? const Color(0xFFD8CCB4) : const Color(0xFFF7EFD9),
      );
      canvas.drawRRect(
        r,
        Looks.imageFill(
          Looks.linen,
          Offset.zero & size,
          fallback: const Color(0xFFF7EFD9),
        ),
      );
      canvas.drawRRect(
        r,
        Paint()
          ..color = muted ? const Color(0x88B8A888) : const Color(0x18FFF8F0),
      );
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..color = muted ? const Color(0x668A6A38) : const Color(0xFF8A6A38),
      );
    }

    const rivets = [
      Alignment(-0.90, -0.62),
      Alignment(0.90, -0.62),
      Alignment(-0.90, 0.62),
      Alignment(0.90, 0.62),
    ];
    for (final a in rivets) {
      final c = Offset(size.width * (a.x + 1) / 2, size.height * (a.y + 1) / 2);
      canvas.drawCircle(c, 3.6, Paint()..color = const Color(0xFF8A6A28));
      canvas.drawCircle(
        c,
        3.2,
        Paint()
          ..shader = ui.Gradient.radial(
            c.translate(-0.8, -0.8),
            3.4,
            const [Color(0xFFF0E0B0), Color(0xFFC9A24A), Color(0xFF6A4A18)],
            const [0.0, 0.55, 1.0],
          ),
      );
    }
    if (muted && kind == PlaqueKind.roll) {
      canvas.drawRRect(r, Paint()..color = const Color(0x33000000));
    }
  }

  @override
  bool shouldRepaint(covariant RivetedPlaquePainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.muted != muted;
}

/// Circular walnut token, used on the house-rules pad and handoff beat.
class WalnutToken extends StatelessWidget {
  const WalnutToken({
    super.key,
    required this.label,
    required this.onTap,
    this.size = 96,
  });

  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: const WalnutTokenPainter(),
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: NightPalette.ivoryOnWalnut(
                  size: size > 100 ? 13 : 11,
                  letterSpacing: 1.3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WalnutTokenPainter extends CustomPainter {
  const WalnutTokenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas.drawShadow(
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Colors.black.withValues(alpha: 0.5),
      14,
      true,
    );
    canvas.drawCircle(
      c,
      r,
      Looks.imageTile(Looks.walnut, scale: 0.9, fallback: NightPalette.walnut),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = Looks.radial(c.translate(-r * 0.25, -r * 0.3), r * 1.2, [
          const Color(0x55E8C989),
          const Color(0x00000000),
          const Color(0x66000000),
        ]),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = const Color(0xCCD4B36A),
    );
    canvas.drawCircle(
      c,
      r * 0.84,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x66E8D5A3)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class GoldPill extends StatelessWidget {
  const GoldPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? NightPalette.walnut : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? NightPalette.walnut : const Color(0xFF6A4A20),
            width: 1.15,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: NightPalette.serif(
            size: 15,
            weight: FontWeight.w700,
            color: selected ? NightPalette.ivory : NightPalette.ink,
          ),
        ),
      ),
    );
  }
}

/// Confirm a fresh deal. Same seats, back to setup, or keep the live game.
class NewGameConfirm extends StatelessWidget {
  const NewGameConfirm({
    super.key,
    required this.onRestart,
    required this.onSetup,
    required this.onKeep,
  });

  final VoidCallback onRestart;
  final VoidCallback onSetup;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        key: const Key('new-game-confirm'),
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: CreamCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('New game', style: NightPalette.serif(size: 26)),
                  const SizedBox(height: 8),
                  Text(
                    'This clears the saved game.',
                    textAlign: TextAlign.center,
                    style: NightPalette.inkOnCream(
                      size: 15,
                      weight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _NewGameChoice(
                    key: const Key('restart-same'),
                    label: 'Restart, same players and rules',
                    onTap: onRestart,
                  ),
                  const SizedBox(height: 8),
                  _NewGameChoice(
                    key: const Key('back-to-setup'),
                    label: 'Back to setup',
                    onTap: onSetup,
                  ),
                  const SizedBox(height: 8),
                  _NewGameChoice(
                    key: const Key('keep-playing'),
                    label: 'Keep playing',
                    onTap: onKeep,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewGameChoice extends StatelessWidget {
  const _NewGameChoice({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF2A160C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC9A24A)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: NightPalette.ivoryOnWalnut(size: 14, letterSpacing: 0.2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirm abandoning a live match. Walnut Stay / Leave, not a Material dialog.
class LeaveTableConfirm extends StatelessWidget {
  const LeaveTableConfirm({
    super.key,
    required this.onStay,
    required this.onLeave,
    this.onPark,
    this.note,
  });

  final VoidCallback onStay;
  final VoidCallback onLeave;
  final VoidCallback? onPark;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        key: const Key('leave-confirm'),
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: CreamCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Leave this game?',
                    key: const Key('switch-game'),
                    style: NightPalette.serif(size: 26),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    onPark == null
                        ? 'Leave clears this game.'
                        : 'Tray keeps it. Leave clears it.',
                    textAlign: TextAlign.center,
                    style: NightPalette.inkOnCream(
                      size: 15,
                      weight: FontWeight.w400,
                    ),
                  ),
                  if (note != null && note!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      note!,
                      key: const Key('night-talk-note'),
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(
                        size: 15,
                        weight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      WayfindPlaque(
                        key: const Key('cancel-leave'),
                        label: 'STAY',
                        mark: RailMark.back,
                        onTap: onStay,
                      ),
                      if (onPark case final park?)
                        WayfindPlaque(
                          key: const Key('park-table'),
                          label: 'TRAY',
                          mark: RailMark.back,
                          onTap: park,
                        ),
                      WayfindPlaque(
                        key: const Key('confirm-leave'),
                        label: 'LEAVE',
                        mark: RailMark.leave,
                        onTap: onLeave,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CreamCard extends StatelessWidget {
  const CreamCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 22, 22, 18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const LinenCardPainter(),
      child: Padding(padding: padding, child: child),
    );
  }
}

class LinenCardPainter extends CustomPainter {
  const LinenCardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    );
    canvas.drawShadow(
      Path()..addRRect(r),
      Colors.black.withValues(alpha: 0.45),
      20,
      true,
    );
    canvas.drawRRect(
      r,
      Looks.imageFill(
        Looks.linen,
        Offset.zero & size,
        fallback: NightPalette.paper,
      ),
    );
    canvas.drawRRect(
      r.deflate(5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x55C9A24A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ScoreStand extends StatelessWidget {
  const ScoreStand({
    super.key,
    required this.name,
    required this.score,
    required this.active,
    this.turn,
    this.sitting,
    this.chip,
    this.onTap,
    this.compact = false,
    this.dense = false,
  });

  final String name;
  final int score;
  final bool active;
  final int? turn;
  final int? sitting;
  final Color? chip;
  final VoidCallback? onTap;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tight = dense && compact;
    final width = tight ? 64.0 : (dense ? 80.0 : (compact ? 108.0 : 152.0));
    final scoreSize = tight ? 18.0 : (dense ? 22.0 : (compact ? 28.0 : 36.0));
    final card = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          painter: ScoreStandPainter(active: active),
          child: Container(
            width: width,
            padding: EdgeInsets.fromLTRB(
              tight ? 5 : (compact ? 8 : 12),
              tight ? 6 : (compact ? 10 : 12),
              tight ? 5 : (compact ? 8 : 12),
              tight ? 5 : (compact ? 8 : 10),
            ),
            child: Column(
              children: [
                Text(
                  name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NightPalette.serif(
                    size: dense ? 10 : (compact ? 11 : 13),
                    letterSpacing: dense ? 1.2 : 1.8,
                    weight: FontWeight.w700,
                    color: NightPalette.ink,
                  ),
                ),
                if (!dense)
                  Text(
                    'BANKED',
                    style: NightPalette.serif(
                      size: 9,
                      letterSpacing: 2.4,
                      weight: FontWeight.w600,
                      color: const Color(0xFF6A4A20),
                    ),
                  ),
                Text(
                  ScoreCopy.comma(score),
                  style: NightPalette.serif(
                    size: scoreSize,
                    weight: FontWeight.w700,
                    color: NightPalette.ink,
                    height: 1.05,
                  ),
                ),
                if (active && (turn != null || sitting != null))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      ScoreCopy.standTurnLine(
                        sitting: sitting ?? 0,
                        toss: turn ?? 0,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: NightPalette.inkOnCream(
                        size: 12,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Container(
                  width: compact ? 28 : 36,
                  height: 1,
                  color: Color.lerp(
                    NightPalette.ink,
                    chip ?? NightPalette.ink,
                    0.12,
                  )!.withValues(alpha: active ? 0.35 : 0.18),
                ),
              ],
            ),
          ),
        ),
        if (!tight)
          CustomPaint(
            painter: const ScoreBlockPainter(),
            child: SizedBox(width: compact ? 44 : 58, height: active ? 18 : 15),
          ),
      ],
    );
    if (onTap == null) return card;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }
}

class ScoreBlockPainter extends CustomPainter {
  const ScoreBlockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    canvas.drawRRect(
      r,
      Looks.imageTile(Looks.walnut, scale: 1, fallback: NightPalette.walnut),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x66E8C989)
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ivory stand with a walnut foot. Active chair gets a brass ring.
class ScoreStandPainter extends CustomPainter {
  const ScoreStandPainter({required this.active});

  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas.drawShadow(
      Path()..addRRect(r),
      Colors.black.withValues(alpha: active ? 0.55 : 0.35),
      active ? 16 : 10,
      true,
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF24140C));
    canvas.drawRRect(
      r,
      Looks.imageTile(
        Looks.walnut,
        scale: 0.85,
        fallback: const Color(0xFF24140C),
      ),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0x88140A06));
    final ivory = r.deflate(7);
    canvas.drawRRect(
      ivory,
      Looks.imageFill(
        Looks.linen,
        ivory.outerRect,
        fallback: const Color(0xFFF6EEDC),
      ),
    );
    if (active) {
      canvas.drawRRect(
        r,
        Paint()
          ..shader = Looks.linear(
            r.outerRect.topCenter,
            r.outerRect.bottomCenter,
            [
              const Color(0x55E8C989),
              const Color(0x00F6EEDC),
              const Color(0x22C9A24A),
            ],
          ),
      );
    }
    canvas.drawRRect(
      ivory.deflate(active ? 1.5 : 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 1.6 : 0.8
        ..color = active ? const Color(0xE0C9A24A) : const Color(0x88A89068),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 2.2 : 1.2
        ..color = active ? const Color(0xFFC9A24A) : const Color(0x88C9A24A),
    );
  }

  @override
  bool shouldRepaint(covariant ScoreStandPainter oldDelegate) =>
      oldDelegate.active != active;
}
