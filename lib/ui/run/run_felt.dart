import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../engine/run_card.dart';
import '../../engine/run_match.dart';
import '../../theme/looks.dart';

/// Bone / brick / brass / muted pine — sit in the square, not on the rail.
/// Bone is pale ivory so it silhouettes on the darker tan cell.
const runTeamFill = <Color>[
  Color(0xFFF4E8C4),
  Color(0xFF8B3A32),
  Color(0xFFB8954A),
  Color(0xFF4A5C52),
];

/// Unfolded Official board: lacquered card-stock on a walnut tray.
class RunBoardCanvas extends StatelessWidget {
  const RunBoardCanvas({
    super.key,
    required this.match,
    required this.legal,
    required this.onSquare,
    this.teamFill = runTeamFill,
  });

  final RunMatch match;
  final Set<BoardCoord> legal;
  final List<Color> teamFill;
  final ValueChanged<BoardCoord> onSquare;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final span = math.min(box.maxWidth, box.maxHeight);
        return Center(
          child: SizedBox(
            width: span,
            height: span,
            child: CustomPaint(
              painter: RunBoardPainter(
                match: match,
                legal: legal,
                teamFill: teamFill,
              ),
              child: Column(
                children: [
                  for (var r = 0; r < 10; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < 10; c++)
                            Expanded(
                              child: GestureDetector(
                                key: Key('run-square-$r-$c'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onSquare(BoardCoord(r, c)),
                                child: legal.contains(BoardCoord(r, c))
                                    ? SizedBox.expand(
                                        key: Key('run-legal-$r-$c'),
                                      )
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class RunBoardPainter extends CustomPainter {
  RunBoardPainter({
    required this.match,
    required this.legal,
    required this.teamFill,
  });

  final RunMatch match;
  final Set<BoardCoord> legal;
  final List<Color> teamFill;

  @override
  void paint(Canvas canvas, Size size) {
    final tray = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(
      tray,
      Paint()
        ..shader = Looks.linear(
          Offset.zero,
          Offset(size.width, size.height),
          const [Color(0xFF3A2416), Color(0xFF24140C), Color(0xFF4A2E1C)],
        ),
    );
    canvas.drawRRect(
      tray,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFC9A24A).withValues(alpha: 0.55),
    );

    const inset = 3.5;
    final sheet = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final sheetR = RRect.fromRectAndRadius(sheet, const Radius.circular(3));
    canvas.drawRRect(
      sheetR,
      Paint()
        ..shader = Looks.linear(sheet.topLeft, sheet.bottomRight, const [
          Color(0xFF8A6234),
          Color(0xFF734E28),
          Color(0xFF5C3C1C),
        ]),
    );
    canvas.drawRRect(
      sheetR,
      Paint()
        ..shader = ui.Gradient.radial(
          sheet.center,
          sheet.width * 0.72,
          [
            const Color(0x33FFF6E0),
            const Color(0x00000000),
            const Color(0x220A0604),
          ],
          const [0.0, 0.62, 1.0],
        ),
    );

    final cell = sheet.width / 10;
    for (var r = 0; r < 10; r++) {
      for (var c = 0; c < 10; c++) {
        final at = BoardCoord(r, c);
        _paintCell(
          canvas,
          Rect.fromLTWH(
            sheet.left + c * cell,
            sheet.top + r * cell,
            cell,
            cell,
          ),
          at,
        );
      }
    }
  }

  void _paintCell(Canvas canvas, Rect rect, BoardCoord at) {
    final square = match.board.at(at.row, at.col);
    final lit = legal.contains(at);
    final team = match.chipAt(at);
    final locked = match.isLocked(at);
    final pad = rect.inflate(-0.45);

    if (square.isFree) {
      final well = RRect.fromRectAndRadius(pad, const Radius.circular(2.2));
      canvas.drawRRect(
        well,
        Paint()
          ..shader = Looks.linear(pad.topLeft, pad.bottomRight, const [
            Color(0xFF2A1A10),
            Color(0xFF140A06),
          ]),
      );
      final pin = math.min(pad.width, pad.height) * 0.28;
      final center = pad.center;
      canvas.drawCircle(
        center,
        pin,
        Paint()
          ..shader = Looks.radial(
            center.translate(-pin * 0.25, -pin * 0.25),
            pin,
            const [Color(0xFFE8D5A3), Color(0xFFB8954A), Color(0xFF7A5A22)],
          ),
      );
    } else {
      final occupied = team != null;
      final lightChip =
          occupied &&
          teamFill[team.clamp(0, teamFill.length - 1)].computeLuminance() >
              0.42;
      canvas.drawRect(
        pad,
        Paint()
          ..color = occupied
              ? (lightChip ? const Color(0xFF3E2814) : const Color(0xFF8A6234))
              : const Color(0xFFC4A06C),
      );
      if (!occupied) {
        canvas.drawRect(
          pad,
          Paint()
            ..shader = Looks.linear(pad.topCenter, pad.bottomCenter, const [
              Color(0x22FFF0D0),
              Color(0x00000000),
              Color(0x22081410),
            ]),
        );
      }
      canvas.drawRect(
        pad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = occupied ? 1.0 : 0.85
          ..color = const Color(0xFF2A160C)
              .withValues(alpha: occupied ? 0.82 : 0.62),
      );
      final card = square.card;
      if (card != null && !occupied) {
        _paintPictured(canvas, pad, card);
      }
    }

    if (team != null) {
      _paintChip(
        canvas,
        pad,
        teamFill[team.clamp(0, teamFill.length - 1)],
        locked: locked,
      );
    }

    if (lit) {
      final glow = RRect.fromRectAndRadius(
        pad.deflate(0.15),
        const Radius.circular(2.2),
      );
      canvas.drawRRect(glow, Paint()..color = const Color(0x99E8C989));
      canvas.drawRRect(
        glow.inflate(1.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..color = NightPalette.brass.withValues(alpha: 0.92),
      );
      canvas.drawRRect(
        glow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFF0D7A0),
      );
    }
  }

  void _paintPictured(
    Canvas canvas,
    Rect pad,
    RunCard card, {
    bool dim = false,
  }) {
    final ink = (card.isRed ? const Color(0xFFC41A22) : const Color(0xFF12100C))
        .withValues(alpha: dim ? 0.28 : 1);
    final size = math.min(pad.width, pad.height);
    canvas.drawRect(
      pad,
      Paint()
        ..color = (card.isRed
            ? const Color(0x28C41A22)
            : const Color(0x18000000)),
    );
    final tight = size < 40;
    final ten = card.rank == RunRank.ten;
    final rankSize = size * (tight ? (ten ? 0.58 : 0.72) : (ten ? 0.50 : 0.60));
    final tp = TextPainter(
      text: TextSpan(
        text: card.rankLabel,
        style: TextStyle(
          fontFamily: 'Playfair',
          fontSize: rankSize,
          fontWeight: FontWeight.w800,
          color: ink,
          height: 1,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: pad.width);
    tp.paint(
      canvas,
      Offset(
        pad.left + (pad.width - tp.width) / 2,
        pad.top + (pad.height - tp.height) / 2,
      ),
    );
    if (!(tight && ten)) {
      final pip = TextPainter(
        text: TextSpan(
          text: card.suitGlyph,
          style: TextStyle(
            fontFamily: 'Playfair',
            fontSize: size * (tight ? 0.20 : 0.18),
            fontWeight: FontWeight.w700,
            color: ink,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      pip.paint(canvas, Offset(pad.left + size * 0.05, pad.top + size * 0.04));
    }
  }

  void _paintChip(Canvas canvas, Rect pad, Color fill, {required bool locked}) {
    final span = math.min(pad.width, pad.height);
    final light = fill.computeLuminance() > 0.42;
    final radius = span * (locked ? 0.40 : 0.38);
    final center = pad.center.translate(0, span * 0.01);
    final umbra = Paint()
      ..color = Color(0x99000000)
          .withValues(alpha: locked || light ? 0.58 : 0.32)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, locked ? 2.8 : 1.8);
    canvas.drawCircle(center.translate(0, span * 0.07), radius * 0.94, umbra);
    if (light) {
      canvas.drawCircle(
        center,
        radius * 1.16,
        Paint()..color = const Color(0xFF1A1008),
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = Looks.radial(
          center.translate(-radius * 0.28, -radius * 0.32),
          radius * 1.15,
          [
            Color.lerp(fill, Colors.white, light ? 0.10 : 0.22)!,
            fill,
            Color.lerp(fill, const Color(0xFF1A0C06), light ? 0.36 : 0.28)!,
          ],
        ),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = locked
            ? span * 0.10
            : (light ? span * 0.10 : span * 0.05)
        ..color = locked ? NightPalette.brass : const Color(0xFF120A06),
    );
    if (locked) {
      canvas.drawCircle(
        center,
        radius * 0.72,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0xAA2A1C10),
      );
    }
  }

  @override
  bool shouldRepaint(covariant RunBoardPainter old) => true;
}

/// Playing card on the near rail or the discard caddy.
class RunPlayingCard extends StatelessWidget {
  const RunPlayingCard({
    super.key,
    required this.card,
    required this.selected,
    required this.acting,
    required this.onHold,
    this.width = 46,
    this.height = 58,
  });

  final RunCard card;
  final bool selected;
  final bool acting;
  final ValueChanged<RunCard> onHold;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: GestureDetector(
        onTap: acting ? () => onHold(card) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          transform: Matrix4.translationValues(0, selected ? -5 : 0, 0),
          width: width,
          height: height,
          child: CustomPaint(
            painter: RunCardPainter(card: card, selected: selected),
          ),
        ),
      ),
    );
  }
}

class RunCardPainter extends CustomPainter {
  RunCardPainter({required this.card, this.selected = false});

  final RunCard card;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(5),
    );
    canvas.drawRRect(
      r.shift(const Offset(0.6, 1.4)),
      Paint()
        ..color = const Color(0x66120A06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..shader = Looks.linear(Offset.zero, Offset(0, size.height), const [
          Color(0xFFFBF3DC),
          Color(0xFFF0E2C0),
          Color(0xFFE4D2A8),
        ]),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.1 : 0.9
        ..color = selected ? NightPalette.brass : const Color(0xFF5A3C20),
    );

    final ink = card.isRed ? const Color(0xFF8B1E1E) : const Color(0xFF1A140C);
    _glyph(canvas, card.rankLabel, Offset(4, 2), size.width * 0.34, ink);
    _glyph(
      canvas,
      card.suitGlyph,
      Offset(4, size.height * 0.28),
      size.width * 0.26,
      ink,
    );

    if (card.isJack) {
      _paintJack(canvas, size, ink);
    } else {
      _glyph(
        canvas,
        card.suitGlyph,
        Offset(size.width * 0.32, size.height * 0.42),
        size.width * 0.42,
        ink.withValues(alpha: 0.92),
      );
    }
  }

  void _glyph(Canvas canvas, String text, Offset at, double font, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Playfair',
          fontSize: font,
          fontWeight: FontWeight.w700,
          color: color,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  /// One pupil vs two — never a trade name.
  void _paintJack(Canvas canvas, Size size, Color ink) {
    final oval = Rect.fromCenter(
      center: Offset(size.width * 0.58, size.height * 0.58),
      width: size.width * 0.52,
      height: size.height * 0.46,
    );
    canvas.drawOval(oval, Paint()..color = const Color(0x26C9A24A));
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = ink.withValues(alpha: 0.55),
    );
    final eyeY = oval.center.dy - oval.height * 0.06;
    final eyeR = oval.width * 0.11;
    if (card.isOneEyed) {
      canvas.drawCircle(
        Offset(oval.center.dx - oval.width * 0.08, eyeY),
        eyeR,
        Paint()..color = ink,
      );
      canvas.drawLine(
        Offset(oval.center.dx + oval.width * 0.04, eyeY - 1),
        Offset(oval.center.dx + oval.width * 0.20, eyeY + 1),
        Paint()
          ..color = ink
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawCircle(
        Offset(oval.center.dx - oval.width * 0.12, eyeY),
        eyeR,
        Paint()..color = ink,
      );
      canvas.drawCircle(
        Offset(oval.center.dx + oval.width * 0.12, eyeY),
        eyeR,
        Paint()..color = ink,
      );
    }
  }

  @override
  bool shouldRepaint(covariant RunCardPainter old) =>
      old.card != card || old.selected != selected;
}

/// Walnut discard well. Shows the last played face.
class RunCaddy extends StatelessWidget {
  const RunCaddy({super.key, required this.discard});

  final List<RunCard> discard;

  @override
  Widget build(BuildContext context) {
    final top = discard.isEmpty ? null : discard.last;
    return SizedBox(
      key: const Key('run-caddy'),
      width: 40,
      height: 58,
      child: CustomPaint(
        painter: _CaddyPainter(empty: top == null),
        child: top == null
            ? const SizedBox.expand()
            : Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 5),
                child: CustomPaint(
                  key: Key('run-caddy-top-${top.code}'),
                  painter: RunCardPainter(card: top),
                ),
              ),
      ),
    );
  }
}

class _CaddyPainter extends CustomPainter {
  _CaddyPainter({required this.empty});

  final bool empty;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..shader = Looks.linear(Offset.zero, Offset(0, size.height), const [
          Color(0xFF3A2416),
          Color(0xFF1C100A),
        ]),
    );
    canvas.drawRRect(
      r.deflate(2.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x66C9A24A),
    );
    if (empty) {
      final tp = TextPainter(
        text: const TextSpan(
          text: '—',
          style: TextStyle(
            fontFamily: 'Playfair',
            fontSize: 16,
            color: Color(0x88F3E6D0),
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width);
      tp.paint(canvas, Offset((size.width - tp.width) / 2, size.height * 0.38));
    }
  }

  @override
  bool shouldRepaint(covariant _CaddyPainter old) => old.empty != empty;
}
