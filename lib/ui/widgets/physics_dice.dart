import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../audio/table_audio.dart';
import '../../engine/match.dart';
import 'dice_sprites.dart';

/// Shared pour beat: asymmetric shake → lip-pivot tip → recover.
///
/// [t] is 0–1 over the cup gesture. Physics uses the same curve so
/// dice leave the rim as the lip drops, not as a separate gimmick.
/// Dice keep tumbling after the cup recovers. Reduced motion skips
/// the tumble and only uses a short lip nod.
class DicePourBeat {
  static const durationMs = 540;
  static const reducedDurationMs = 200;
  static const duration = Duration(milliseconds: durationMs);
  static const seconds = durationMs / 1000.0;
  static const firstPourSec = 0.20;

  static Duration durationFor(bool reduced) =>
      Duration(milliseconds: reduced ? reducedDurationMs : durationMs);

  static double secondsFor(bool reduced) =>
      durationFor(reduced).inMilliseconds / 1000.0;

  static double firstPourSecFor(bool reduced) => reduced ? 0.02 : firstPourSec;

  static ({double rot, double dx, double dy, double tip}) pose(double t) {
    t = t.clamp(0.0, 1.0);
    var rot = 0.0;
    var dx = 0.0;
    var dy = 0.0;
    var tip = 0.0;

    // Beat 1 — asymmetric rattle (~200 ms of 540). Two unequal pulses,
    // second smaller and phase-offset so it is not a metronome.
    if (t < 0.38) {
      final u = t / 0.38;
      final a = math.sin(u * math.pi * 1.08) * (1 - u * 0.22);
      final b = math.sin(u * math.pi * 2.55 + 0.85) * (1 - u) * 0.55;
      rot += a * 0.050 + b * 0.032;
      dx += a * 1.15 - b * 0.95;
      dy += b * 0.55;
    }

    // Beat 2 — committed tip on the held lip (~140 ms), then recover.
    if (t >= 0.34 && t < 0.60) {
      final u = ((t - 0.34) / 0.26).clamp(0.0, 1.0);
      tip = Curves.easeInCubic.transform(u);
    } else if (t >= 0.60) {
      final u = ((t - 0.60) / 0.40).clamp(0.0, 1.0);
      tip = 1 - Curves.easeOutCubic.transform(u);
    }

    rot += tip * 0.54;
    dx += tip * 2.2;
    dy += tip * 3.8;
    return (rot: rot, dx: dx, dy: dy, tip: tip);
  }
}

/// Cup on the left, caller-supplied tray on the right, dice overlay on top.
/// Games pass their own bowl; this file does not own table chrome.
class DicePourTable extends StatelessWidget {
  const DicePourTable({
    super.key,
    required this.dice,
    required this.inFlight,
    required this.epoch,
    required this.onTapDie,
    required this.tray,
    this.enabled = true,
    this.hintIds = const {},
    this.badIds = const {},
    this.asideIds = const {},
    this.cupSize = 78,
    this.cupAsset = CupSprites.rest,
  });

  final List<TableDie> dice;
  final bool inFlight;
  final int epoch;
  final void Function(int id) onTapDie;
  final Widget tray;
  final bool enabled;
  final Set<int> hintIds;
  final Set<int> badIds;

  /// Dice sitting in the kept row. They leave the pit so the felt stays open.
  final Set<int> asideIds;
  final double cupSize;
  final String cupAsset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          children: [
            SizedBox(width: cupSize + 8),
            Expanded(child: tray),
          ],
        ),
        Positioned.fill(
          child: PhysicsDicePit(
            dice: dice,
            inFlight: inFlight,
            epoch: epoch,
            enabled: enabled,
            hintIds: hintIds,
            badIds: badIds,
            asideIds: asideIds,
            onTapDie: onTapDie,
            pourFromCup: true,
            cupReserve: cupSize + 8,
            cupSize: cupSize,
            cupAsset: cupAsset,
          ),
        ),
      ],
    );
  }
}

/// Walnut cup that rattles, then tips toward the tray on every toss.
class DiceCup extends StatefulWidget {
  const DiceCup({
    super.key,
    required this.epoch,
    required this.pouring,
    this.width = 78,
    this.height = 78,
    this.asset = CupSprites.rest,
  });

  final int epoch;
  final bool pouring;
  final double width;
  final double height;
  final String asset;

  @override
  State<DiceCup> createState() => _DiceCupState();
}

class _DiceCupState extends State<DiceCup> with SingleTickerProviderStateMixin {
  late final AnimationController _beat;

  @override
  void initState() {
    super.initState();
    _beat = AnimationController(vsync: this, duration: DicePourBeat.duration);
    if (widget.epoch > 0 && widget.pouring) {
      _beat.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DicePourBeat.durationFor(
      MediaQuery.disableAnimationsOf(context),
    );
    if (_beat.duration != next) _beat.duration = next;
  }

  @override
  void didUpdateWidget(covariant DiceCup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.epoch != oldWidget.epoch && widget.epoch > 0) {
      _beat.forward(from: 0);
    } else if (widget.pouring && !_beat.isAnimating && _beat.value == 0) {
      _beat.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _beat,
      builder: (context, child) {
        final p = DicePourBeat.pose(_beat.value);
        final pouring = widget.pouring || _beat.isAnimating;
        return Transform.translate(
          offset: Offset(p.dx, p.dy),
          child: Transform.rotate(
            angle: p.rot,
            alignment: const Alignment(0.76, 0.94),
            child: Image.asset(
              pouring
                  ? CupSprites.forBeat(_beat.value, pouring: true)
                  : widget.asset,
              key: const Key('dice-cup'),
              width: widget.width,
              height: widget.height,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
            ),
          ),
        );
      },
    );
  }
}

/// Ivory casino dice with bounce, spin, and motion blur inside a tray.
class PhysicsDicePit extends StatefulWidget {
  const PhysicsDicePit({
    super.key,
    required this.dice,
    required this.inFlight,
    required this.epoch,
    required this.onTapDie,
    this.enabled = true,
    this.circular = true,
    this.hintIds = const {},
    this.badIds = const {},
    this.asideIds = const {},
    this.pourFromCup = false,
    this.cupReserve = 0,
    this.cupSize = 78,
    this.cupAsset = CupSprites.rest,
  });

  final List<TableDie> dice;
  final bool inFlight;
  final int epoch;
  final void Function(int id) onTapDie;
  final bool enabled;
  final bool circular;
  final Set<int> hintIds;
  final Set<int> badIds;
  final Set<int> asideIds;
  final bool pourFromCup;
  final double cupReserve;
  final double cupSize;
  final String cupAsset;

  @override
  State<PhysicsDicePit> createState() => _PhysicsDicePitState();
}

class _Body {
  _Body(this.id, this.face) : showFace = face, p = Offset.zero, v = Offset.zero;

  final int id;
  int face;
  int showFace;
  Offset p;
  Offset v;
  double z = 0;
  double vz = 0;
  double rx = 0;
  double ry = 0;
  double rz = 0;
  double wx = 0;
  double wy = 0;
  double wz = 0;
  double restYaw = 0;

  /// Ivory cubes are the same size; mass still varies a little so one
  /// die leads the pour and another thuds and sticks in the nap.
  double mass = 1.0;

  /// Felt grab after the first bounce. Higher = shorter slide.
  double nap = 1.0;
  int bounces = 0;

  /// 2–4 felt contacts this toss. Rolled per die so landings differ.
  int hops = 3;
  bool held = false;
  bool locked = false;
  bool aside = false;
  bool settled = true;
  bool released = true;
  bool aligning = false;
  double releaseAt = 0;
  double alignAge = 0;
  double stillFor = 0;
  double glow = 0;
  bool landed = false;
  Offset landP = Offset.zero;
  Offset pourFrom = Offset.zero;
  Offset pourGoal = Offset.zero;
  bool reducedFade = false;
}

class _PhysicsDicePitState extends State<PhysicsDicePit>
    with SingleTickerProviderStateMixin {
  final _rng = math.Random();
  late Ticker _ticker;
  final List<_Body> _bodies = [];
  Size _size = Size.zero;
  int _lastEpoch = -1;
  Duration _last = Duration.zero;
  double _tossAge = 0;
  double _acc = 0;
  bool _pendingToss = false;
  bool _layoutHooked = false;
  bool _reduced = false;
  double _glowAge = 0;

  static const _gravity = 3480.0;
  static const _wallRestitution = 0.16;
  static const _diePx = 56.0;
  static const _dieHit = 52.0;
  static const _stepDt = 1 / 60;
  static const _maxSkid = _diePx * 2;

  double get _pourSeconds => DicePourBeat.secondsFor(_reduced);
  double get _firstPour => DicePourBeat.firstPourSecFor(_reduced);
  double get _settleAfter => _reduced ? 0.28 : 1.35;

  @override
  void initState() {
    super.initState();
    _syncBodies(reset: true);
    _ticker = createTicker(_tick);
    if (widget.epoch > 0 && widget.inFlight) {
      _lastEpoch = widget.epoch;
      _pendingToss = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context) || TableMotion.reduce;
  }

  @override
  void didUpdateWidget(covariant PhysicsDicePit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dice.length != widget.dice.length) {
      _syncBodies(reset: true);
    } else {
      _syncBodies(reset: false);
    }
    if (widget.epoch != _lastEpoch && widget.epoch > 0) {
      _lastEpoch = widget.epoch;
      _toss();
    } else if (widget.inFlight && !_ticker.isActive && !_pendingToss) {
      _toss();
    } else if (!widget.inFlight && oldWidget.inFlight) {
      _forceSettle();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Offset get _trayCenter {
    if (widget.pourFromCup) {
      final left = widget.cupReserve;
      return Offset(left + (_size.width - left) / 2, _size.height / 2);
    }
    return Offset(_size.width / 2, _size.height / 2);
  }

  double get _trayRadius {
    if (_size == Size.zero) return 40;
    final inset = _diePx * 0.62 + 6;
    if (widget.pourFromCup) {
      final box = Size(_size.width - widget.cupReserve, _size.height);
      return math.max(28, math.min(box.width, box.height) / 2 - inset);
    }
    return math.max(28, math.min(_size.width, _size.height) / 2 - inset);
  }

  /// Full cube stays inside the pit so taps hit the die, not the stands.
  void _keepInPit(_Body b) {
    if (_size == Size.zero) return;
    final m = math.min(_diePx / 2, math.min(_size.width, _size.height) / 3);
    if (m < 4) return;
    var minX = widget.pourFromCup ? widget.cupReserve * 0.55 : m;
    if (minX > _size.width - m) minX = m;
    final maxX = math.max(minX, _size.width - m);
    final maxY = math.max(m, _size.height - m);
    b.p = Offset(b.p.dx.clamp(minX, maxX), b.p.dy.clamp(m, maxY));
  }

  void _tapNearest(Offset local) {
    if (!widget.enabled) return;
    if (widget.pourFromCup && local.dx < widget.cupReserve * 0.72) return;
    _Body? best;
    var bestD = _diePx * 1.15;
    for (final b in _bodies) {
      if (b.locked || b.aside || !_visible(b)) continue;
      final d = (Offset(b.p.dx, b.p.dy - b.z * 0.66) - local).distance;
      if (d <= bestD) {
        bestD = d;
        best = b;
      }
    }
    if (best != null) widget.onTapDie(best.id);
  }

  Offset _cupMouth() {
    final p = DicePourBeat.pose((_tossAge / _pourSeconds).clamp(0.0, 1.0));
    return Offset(
      widget.cupReserve * 0.70 + p.dx * 0.40 + p.tip * 22,
      _trayCenter.dy - _trayRadius * 0.16 + p.dy * 0.40 + p.tip * 22,
    );
  }

  void _syncBodies({required bool reset}) {
    if (reset || _bodies.length != widget.dice.length) {
      _bodies
        ..clear()
        ..addAll(widget.dice.map((d) => _Body(d.id, d.face ?? 1)));
      _scatter();
    }
    for (var i = 0; i < widget.dice.length; i++) {
      final d = widget.dice[i];
      final b = _bodies[i];
      b.face = d.face ?? 1;
      b.held = d.selected || d.locked;
      b.locked = d.locked;
      final wasAside = b.aside;
      b.aside = widget.asideIds.contains(d.id);
      if (wasAside && !b.aside) {
        _seatInTray(b);
        b.settled = true;
        b.released = true;
        b.v = Offset.zero;
        b.z = 0;
        b.vz = 0;
        _restPose(b);
      }
      if (!widget.inFlight && b.settled && !b.aside) {
        b.showFace = b.face;
        _restPose(b);
      }
    }
  }

  void _scatter() {
    if (_size == Size.zero) return;
    final n = _bodies.length;
    final c = _trayCenter;
    final rad = _trayRadius * 0.46;
    for (var i = 0; i < n; i++) {
      final t = (i / n) * math.pi * 2 + 0.4;
      _bodies[i].p = Offset(
        c.dx + math.cos(t) * rad * (0.55 + _rng.nextDouble() * 0.5),
        c.dy + math.sin(t) * rad * (0.45 + _rng.nextDouble() * 0.5),
      );
      _bodies[i].v = Offset.zero;
      _bodies[i].z = 0;
      _bodies[i].vz = 0;
      _bodies[i].settled = true;
      _bodies[i].released = true;
      _bodies[i].aligning = false;
      _bodies[i].bounces = 0;
      _bodies[i].hops = 3;
      _bodies[i].alignAge = 0;
      _bodies[i].stillFor = 0;
      _bodies[i].glow = 0;
      _bodies[i].landed = false;
      _bodies[i].reducedFade = false;
      _bodies[i].restYaw = _rng.nextDouble() * 0.5 - 0.25;
      _restPose(_bodies[i]);
      _keepInPit(_bodies[i]);
    }
    _separate();
    for (final b in _bodies) {
      _keepInPit(b);
    }
  }

  void _restPose(_Body b) {
    final top = _faceToTop(b.face);
    b.rx = top.$1;
    b.ry = top.$2;
    b.rz = top.$3 + b.restYaw;
    b.wx = 0;
    b.wy = 0;
    b.wz = 0;
    b.showFace = b.face;
    b.aligning = false;
  }

  void _toss() {
    if (_size == Size.zero) {
      _pendingToss = true;
      return;
    }
    _pendingToss = false;
    _last = Duration.zero;
    _tossAge = 0;
    _acc = 0;
    _glowAge = 0;
    if (_reduced && widget.pourFromCup) {
      _beginReducedPour();
      if (!_ticker.isActive) _ticker.start();
      return;
    }
    var delay = widget.pourFromCup ? _firstPour : 0.0;
    final mouth = _cupMouth();
    final live = _bodies.where((b) => !b.locked && !b.aside).toList();
    final late = live.isEmpty ? -1 : live[_rng.nextInt(live.length)].id;
    for (final b in _bodies) {
      if (b.locked || b.aside) continue;
      b.settled = false;
      b.aligning = false;
      b.bounces = 0;
      b.hops = 2 + _rng.nextInt(3);
      b.alignAge = 0;
      b.stillFor = 0;
      b.glow = 0;
      b.landed = false;
      b.reducedFade = false;
      b.released = !widget.pourFromCup;
      b.mass = 0.92 + _rng.nextDouble() * 0.26;
      b.nap = 0.88 + _rng.nextDouble() * 0.36;
      b.releaseAt = delay;
      b.restYaw = _rng.nextDouble() * 0.7 - 0.35;
      b.showFace = _rng.nextInt(6) + 1;
      b.wx = (_rng.nextDouble() - 0.5) * 18;
      b.wy = (_rng.nextDouble() - 0.5) * 22;
      b.wz = (_rng.nextDouble() - 0.5) * 14;
      if (widget.pourFromCup) {
        b.p =
            mouth +
            Offset(_rng.nextDouble() * 10 - 4, _rng.nextDouble() * 12 - 4);
        b.z = 16 + _rng.nextDouble() * 8 + b.id * 0.6;
        b.v = Offset.zero;
        b.vz = 0;
        // Beat 3 — 15–60 ms exit stagger, plus a small laggard.
        final gap = 0.015 + _rng.nextDouble() * 0.045;
        delay += gap + (b.id == late ? (0.018 + _rng.nextDouble() * 0.020) : 0);
      } else {
        b.v = Offset(
          (_rng.nextDouble() - 0.5) * 980,
          -640 - _rng.nextDouble() * 420,
        );
        b.z = 36 + _rng.nextDouble() * 24;
        b.vz = 220 + _rng.nextDouble() * 160;
      }
    }
    if (!_ticker.isActive) _ticker.start();
  }

  void _beginReducedPour() {
    _scatter();
    final mouth = _cupMouth();
    for (final b in _bodies) {
      if (b.locked || b.aside) continue;
      b.pourFrom =
          mouth + Offset(_rng.nextDouble() * 8 - 3, _rng.nextDouble() * 8 - 3);
      b.pourGoal = b.p;
      b.p = b.pourFrom;
      b.z = 0;
      b.v = Offset.zero;
      b.vz = 0;
      b.released = true;
      b.settled = true;
      b.aligning = false;
      b.reducedFade = true;
      b.glow = 0;
      b.stillFor = 0;
      _restPose(b);
    }
  }

  void _release(_Body b) {
    b.released = true;
    b.p =
        _cupMouth() +
        Offset(_rng.nextDouble() * 6 - 2, _rng.nextDouble() * 6 - 2);
    // Short dump vs a modest carry — never an air-hockey shove.
    final carry = _rng.nextDouble();
    final spread = 0.20 + carry * 0.22;
    final aim =
        _trayCenter +
        Offset(
          (_rng.nextDouble() - 0.42) * _trayRadius * spread,
          (_rng.nextDouble() - 0.12) * _trayRadius * (spread * 0.85),
        );
    final delta = aim - b.p;
    final dist = delta.distance.clamp(48.0, 420.0);
    final inv = 1 / math.sqrt(b.mass);
    final speed = (150 + carry * 90 + _rng.nextDouble() * 36) * inv;
    b.v =
        Offset(delta.dx / dist * speed, delta.dy / dist * speed) +
        Offset(
          (_rng.nextDouble() - 0.5) * 22 * inv,
          18 + _rng.nextDouble() * 28,
        );
    b.vz = (6 + _rng.nextDouble() * 16) * inv;
    // Dense ivory, 150–250 ms cup → felt at _gravity.
    b.z = 50 + _rng.nextDouble() * 22;
    b.wx = (8 + (_rng.nextDouble() - 0.2) * 11) * inv;
    b.wy = (_rng.nextDouble() - 0.5) * 12 * inv;
    b.wz = (_rng.nextDouble() - 0.5) * 10 * inv;
  }

  void _forceSettle() {
    for (final b in _bodies) {
      if (b.locked || b.aside) continue;
      b.released = true;
      b.settled = true;
      b.aligning = false;
      b.reducedFade = false;
      b.v = Offset.zero;
      b.z = 0;
      b.vz = 0;
      b.bounces = 0;
      b.glow = math.max(b.glow, 0.85);
      if (!_insideTray(b.p, pad: _diePx * 0.45)) {
        _seatInTray(b);
      }
      _keepInPit(b);
      _restPose(b);
    }
    _separate();
    for (final b in _bodies) {
      if (b.aside) continue;
      _keepInPit(b);
    }
    if (mounted) setState(() {});
    if (_ticker.isActive) _ticker.stop();
  }

  void _seatInTray(_Body b) {
    final c = _trayCenter;
    final t = (b.id / math.max(1, _bodies.length)) * math.pi * 2 + 0.3;
    final rad = _trayRadius * 0.42;
    b.p = Offset(c.dx + math.cos(t) * rad, c.dy + math.sin(t) * rad);
    _keepInPit(b);
  }

  bool _insideTray(Offset p, {double pad = 0}) {
    final c = _trayCenter;
    final r = _trayRadius - pad;
    if (r <= 4) return true;
    final n = Offset((p.dx - c.dx) / r, (p.dy - c.dy) / r);
    return n.distance <= 1;
  }

  void _tick(Duration elapsed) {
    if (_size == Size.zero) return;
    var raw = _last == Duration.zero
        ? _stepDt
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (raw <= 0) return;
    raw = (raw * TableMotion.speed).clamp(0.0, 0.8);
    _acc += raw;
    var steps = 0;
    while (_acc >= _stepDt && steps < 48) {
      _physicsStep(_stepDt);
      _acc -= _stepDt;
      steps++;
    }
    if (_tossAge > _settleAfter && widget.inFlight) {
      _forceSettle();
      return;
    }
    if (mounted) setState(() {});
    final cupBusy = widget.pourFromCup && _tossAge < _pourSeconds;
    final glowBusy = _tableStill && _glowAge < (_reduced ? 0.16 : 0.22);
    if (!_anyMoving() && !cupBusy && !glowBusy && _ticker.isActive) {
      _ticker.stop();
    }
  }

  bool _anyMoving() {
    for (final b in _bodies) {
      if (b.locked || b.aside) continue;
      if (!b.released || !b.settled) return true;
    }
    return false;
  }

  void _physicsStep(double dt) {
    _tossAge += dt;
    if (_reduced && widget.pourFromCup) {
      _stepReduced(dt);
      return;
    }
    final mouth = widget.pourFromCup ? _cupMouth() : Offset.zero;
    for (final b in _bodies) {
      if (b.locked || b.aside) continue;
      if (!b.released) {
        if (_tossAge >= b.releaseAt) {
          _release(b);
        } else {
          final nest = (b.id * 2.1 + b.mass * 3) % 6.2;
          b.p =
              mouth + Offset(math.cos(nest) * 3.4, math.sin(nest * 1.3) * 3.8);
          b.z = 14 + (b.id % 3) * 2.2 + b.mass * 2;
          continue;
        }
      }
      _step(b, dt);
    }
    _collide();
    _separate();
    _updateGlow(dt);
  }

  void _stepReduced(double dt) {
    final u = (_tossAge / 0.22).clamp(0.0, 1.0);
    final e = Curves.easeOutCubic.transform(u);
    for (final b in _bodies) {
      if (b.locked || b.aside || !b.reducedFade) continue;
      b.p = Offset.lerp(b.pourFrom, b.pourGoal, e)!;
      _keepInPit(b);
      if (u >= 1) {
        b.reducedFade = false;
        b.p = b.pourGoal;
      }
    }
    _separate();
    _updateGlow(dt);
  }

  bool get _tableStill {
    for (final b in _bodies) {
      if (b.locked || b.aside) continue;
      if (!b.released || !b.settled || b.reducedFade) return false;
    }
    return true;
  }

  void _updateGlow(double dt) {
    if (_tableStill && _tossAge > 0.05) {
      _glowAge += dt;
      final fade = _reduced ? 0.12 : 0.16;
      final g = ((_glowAge - 0.04) / fade).clamp(0.0, 1.0);
      for (final b in _bodies) {
        b.glow = g;
        b.stillFor += dt;
      }
    } else {
      _glowAge = 0;
      for (final b in _bodies) {
        if (!b.settled) b.glow = 0;
      }
    }
  }

  void _step(_Body b, double dt) {
    if (b.aligning) {
      _align(b, dt);
      return;
    }

    b.vz -= _gravity * b.mass * dt;
    b.z += b.vz * dt;
    if (b.z < 0) {
      b.z = 0;
      b.bounces++;
      if (b.bounces <= 3 && !TableMotion.reduce) {
        TableAudio.instance.cue(TableSfx.settle);
      }
      if (!b.landed) {
        b.landed = true;
        b.landP = b.p;
      }
      final e = switch (b.bounces) {
        1 => (0.36 + _rng.nextDouble() * 0.10) / (0.72 + 0.28 * b.mass),
        2 => 0.18 / b.mass,
        3 => 0.09 / b.mass,
        _ => 0.04 / b.mass,
      };
      if (b.vz.abs() > 40 && b.bounces <= b.hops) {
        b.vz = -b.vz * e.clamp(0.05, 0.46);
        final grab = (0.36 + b.nap * 0.16).clamp(0.26, 0.58);
        b.v *= grab;
        b.wx = b.wx * 0.44 + b.v.dy * 0.008;
        b.wy = b.wy * 0.40 + (_rng.nextDouble() - 0.5) * (2.4 / b.mass);
        b.wz = b.wz * 0.38 + b.v.dx * 0.007;
      } else {
        b.vz = 0;
      }
    }

    final grounded = b.z <= 0.7;
    final air = math.pow(0.86, dt).toDouble();
    final felt = math.pow((0.010 / b.nap).clamp(0.003, 0.024), dt).toDouble();
    b.v *= grounded ? felt : air;
    if (b.landed && grounded) {
      final skid = (b.p - b.landP).distance;
      if (skid > _maxSkid) {
        b.v = Offset.zero;
      } else if (skid > _maxSkid * 0.72) {
        b.v *= 0.42;
      }
    }

    b.p += b.v * dt;
    b.rx += b.wx * dt;
    b.ry += b.wy * dt;
    b.rz += b.wz * dt;
    final spinDrag = grounded ? (0.012 / b.nap).clamp(0.006, 0.03) : 0.70;
    final damp = math.pow(spinDrag, dt).toDouble();
    b.wx *= damp;
    b.wy *= damp;
    b.wz *= damp;

    _bounce(b);

    final speed = b.v.distance + b.vz.abs() * 0.35;
    final spinning = b.wx.abs() + b.wy.abs() + b.wz.abs();
    final settleSpeed = 64.0;
    if (grounded && speed < settleSpeed && spinning < 4.8 && b.bounces >= 2) {
      b.aligning = true;
      b.v *= 0.35;
      b.wx = 0;
      b.wy = 0;
      b.wz = 0;
      _align(b, dt);
    } else {
      b.showFace = _faceFromRotation(b);
      b.settled = false;
    }
  }

  void _align(_Body b, double dt) {
    b.alignAge += dt;
    b.z = 0;
    b.vz = 0;
    b.v *= math.pow(0.012, dt).toDouble();
    final top = _faceToTop(b.face);
    // 150–400 ms ease onto the engine face — no last-100 ms snap.
    final k = 1 - math.pow(0.018, dt).toDouble();
    b.rx = _turnToward(b.rx, top.$1, k);
    b.ry = _turnToward(b.ry, top.$2, k);
    b.rz = _turnToward(b.rz, top.$3 + b.restYaw, k);
    final err =
        (_angleDelta(b.rx, top.$1)).abs() +
        (_angleDelta(b.ry, top.$2)).abs() +
        (_angleDelta(b.rz, top.$3 + b.restYaw)).abs();
    if (b.alignAge < 0.12) {
      b.showFace = _faceFromRotation(b);
      b.settled = false;
      return;
    }
    if (err < 0.12 && b.v.distance < 18 && b.alignAge >= 0.16) {
      _restPose(b);
      b.v = Offset.zero;
      b.settled = true;
    } else {
      b.showFace = err < 0.22 ? b.face : _faceFromRotation(b);
      b.settled = false;
    }
  }

  void _bounce(_Body b) {
    if (b.z > 18) return;
    final pad = _diePx * 0.42;
    final c = _trayCenter;
    final rx = _trayRadius;
    final ry = widget.circular ? _trayRadius : (_size.height / 2 - pad);
    if (rx < 8 || ry < 8) return;

    if (widget.circular) {
      final n = Offset((b.p.dx - c.dx) / rx, (b.p.dy - c.dy) / ry);
      final mag = n.distance;
      if (mag > 1) {
        final nn = n / mag;
        b.p = Offset(c.dx + nn.dx * rx, c.dy + nn.dy * ry);
        final vel = Offset(b.v.dx / rx, b.v.dy / ry);
        final vn = vel.dx * nn.dx + vel.dy * nn.dy;
        if (vn > 0) {
          final e = (_wallRestitution / b.mass).clamp(0.16, 0.38);
          final reflected = vel - nn * ((1 + e) * vn);
          b.v = Offset(reflected.dx * rx, reflected.dy * ry);
          b.wz += vn * 2.8 / b.mass;
        }
      }
    } else {
      b.p = Offset(
        b.p.dx.clamp(pad, _size.width - pad),
        b.p.dy.clamp(pad, _size.height - pad),
      );
    }
  }

  void _collide() {
    for (var i = 0; i < _bodies.length; i++) {
      for (var j = i + 1; j < _bodies.length; j++) {
        final a = _bodies[i];
        final b = _bodies[j];
        if (!a.released || !b.released) continue;
        if (a.aside || b.aside) continue;
        if ((a.z - b.z).abs() > 26) continue;
        final dx = b.p.dx - a.p.dx;
        final dy = b.p.dy - a.p.dy;
        final ox = _dieHit - dx.abs();
        final oy = _dieHit - dy.abs();
        if (ox <= 0 || oy <= 0) continue;
        final n = ox < oy
            ? Offset(dx < 0 ? -1.0 : 1.0, 0)
            : Offset(0, dy < 0 ? -1.0 : 1.0);
        final rel = b.v - a.v;
        final closing = rel.dx * n.dx + rel.dy * n.dy;
        if (closing >= 0) continue;
        final invA = a.locked ? 0.0 : 1 / a.mass;
        final invB = b.locked ? 0.0 : 1 / b.mass;
        final inv = invA + invB;
        if (inv <= 0) continue;
        const e = 0.14;
        final jImp = -(1 + e) * closing / inv;
        if (!a.locked) {
          a.v -= n * (jImp * invA);
          a.wz -= closing * 0.45 * invA;
        }
        if (!b.locked) {
          b.v += n * (jImp * invB);
          b.wz += closing * 0.45 * invB;
        }
      }
    }
  }

  void _separate() {
    for (var i = 0; i < _bodies.length; i++) {
      for (var j = i + 1; j < _bodies.length; j++) {
        final a = _bodies[i];
        final b = _bodies[j];
        if (!a.released || !b.released) continue;
        if (a.aside || b.aside) continue;
        if (a.z > 20 && b.z > 20) continue;
        final dx = b.p.dx - a.p.dx;
        final dy = b.p.dy - a.p.dy;
        final ox = _dieHit - dx.abs();
        final oy = _dieHit - dy.abs();
        if (ox <= 0 || oy <= 0) continue;
        final shareA = a.locked ? 0.0 : b.mass / (a.mass + b.mass);
        final shareB = b.locked ? 0.0 : a.mass / (a.mass + b.mass);
        if (ox < oy) {
          final s = dx < 0 ? -1.0 : 1.0;
          if (!a.locked && a.z < 16) {
            a.p = Offset(a.p.dx - s * ox * shareA, a.p.dy);
          }
          if (!b.locked && b.z < 16) {
            b.p = Offset(b.p.dx + s * ox * shareB, b.p.dy);
          }
        } else {
          final s = dy < 0 ? -1.0 : 1.0;
          if (!a.locked && a.z < 16) {
            a.p = Offset(a.p.dx, a.p.dy - s * oy * shareA);
          }
          if (!b.locked && b.z < 16) {
            b.p = Offset(b.p.dx, b.p.dy + s * oy * shareB);
          }
        }
      }
    }
    for (final b in _bodies) {
      _keepInPit(b);
    }
  }

  bool _visible(_Body b) {
    if (b.aside) return false;
    if (b.locked || b.released) return true;
    return widget.pourFromCup && _tossAge >= b.releaseAt - 0.10;
  }

  @override
  Widget build(BuildContext context) {
    _reduced = MediaQuery.disableAnimationsOf(context) || TableMotion.reduce;
    return LayoutBuilder(
      builder: (context, box) {
        final next = Size(box.maxWidth, box.maxHeight);
        if (next.width.isFinite &&
            next.height.isFinite &&
            next.width > 8 &&
            next.height > 8 &&
            next != _size) {
          final firstLayout = _size == Size.zero;
          _size = next;
          if (firstLayout && !_layoutHooked) {
            _layoutHooked = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _scatter();
              if (_pendingToss || widget.inFlight) _toss();
              setState(() {});
            });
          }
        }
        final ordered = [
          ..._bodies,
        ]..sort((a, b) => (a.p.dy - a.z * 0.25).compareTo(b.p.dy - b.z * 0.25));
        final cupT = (_tossAge / _pourSeconds).clamp(0.0, 1.0);
        final cupPose = DicePourBeat.pose(cupT);
        final cupPouring = widget.pourFromCup && _tossAge < _pourSeconds;
        final tumbling =
            widget.inFlight && _bodies.any((b) => b.released && !b.settled);
        return GestureDetector(
          behavior: tumbling
              ? HitTestBehavior.opaque
              : HitTestBehavior.deferToChild,
          onTapDown: tumbling
              ? (_) => _forceSettle()
              : widget.enabled
              ? (d) => _tapNearest(d.localPosition)
              : null,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (widget.pourFromCup)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: widget.cupReserve,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Transform.translate(
                        offset: Offset(cupPose.dx, cupPose.dy),
                        child: Transform.rotate(
                          angle: cupPose.rot,
                          alignment: const Alignment(0.76, 0.94),
                          child: Image.asset(
                            CupSprites.forBeat(cupT, pouring: cupPouring),
                            key: const Key('dice-cup'),
                            width: widget.cupSize,
                            height: widget.cupSize,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                            gaplessPlayback: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              for (final b in ordered)
                if (_visible(b))
                  Positioned(
                    left: b.p.dx - (_diePx + 22) / 2,
                    top: b.p.dy - (_diePx + 22) / 2 - b.z * 0.46,
                    child: SizedBox(
                      key: Key('pit-die-${b.id}'),
                      width: _diePx + 22,
                      height: _diePx + 22,
                      child: Center(child: _dieWidget(b)),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _dieWidget(_Body b) {
    final speed = b.v.distance + b.vz.abs() * 0.4;
    final blur = (!b.settled && speed > 780)
        ? ((speed - 780) / 1800).clamp(0.0, 0.45)
        : 0.0;
    final heading = b.v.direction;
    final bad = widget.badIds.contains(b.id);
    final showHint =
        b.settled && widget.hintIds.contains(b.id) && !b.held && !bad;
    final heldLook = b.held && !bad;
    if (!b.settled) {
      return TumblingDie(
        rx: b.rx,
        ry: b.ry,
        rz: b.rz,
        held: heldLook,
        hint: false,
        bad: bad,
        size: _diePx,
        blur: blur,
        heading: heading,
        lift: b.z,
      );
    }
    final fade = b.reducedFade
        ? (0.38 + 0.62 * (_tossAge / 0.22).clamp(0.0, 1.0))
        : 1.0;
    return Opacity(
      opacity: fade,
      child: IvoryDie(
        face: b.showFace,
        held: heldLook,
        hint: showHint && b.glow > 0.08,
        bad: bad,
        glow: showHint ? b.glow : 0,
        angle: b.restYaw,
        blur: 0,
        size: _diePx,
      ),
    );
  }
}

(double, double, double) _faceToTop(int face) {
  switch (face) {
    case 1:
      return (0, 0, 0);
    case 6:
      return (math.pi, 0, 0);
    case 2:
      return (-math.pi / 2, 0, 0);
    case 5:
      return (math.pi / 2, 0, 0);
    case 3:
      return (0, 0, math.pi / 2);
    case 4:
      return (0, 0, -math.pi / 2);
    default:
      return (0, 0, 0);
  }
}

double _angleDelta(double from, double to) =>
    math.atan2(math.sin(to - from), math.cos(to - from));

double _turnToward(double from, double to, double t) =>
    from + _angleDelta(from, to) * t.clamp(0.0, 1.0);

int _faceFromRotation(_Body b) {
  const normals = <int, _Vec>{
    1: _Vec(0, 1, 0),
    6: _Vec(0, -1, 0),
    2: _Vec(0, 0, 1),
    5: _Vec(0, 0, -1),
    3: _Vec(1, 0, 0),
    4: _Vec(-1, 0, 0),
  };
  var best = 1;
  var bestY = -999.0;
  for (final e in normals.entries) {
    final n = _rotate(e.value, b.rx, b.ry, b.rz);
    if (n.y > bestY) {
      bestY = n.y;
      best = e.key;
    }
  }
  return best;
}

class _Vec {
  const _Vec(this.x, this.y, this.z);
  final double x, y, z;

  _Vec operator +(_Vec o) => _Vec(x + o.x, y + o.y, z + o.z);
  _Vec operator -(_Vec o) => _Vec(x - o.x, y - o.y, z - o.z);
  _Vec operator *(double s) => _Vec(x * s, y * s, z * s);
  double get length => math.sqrt(x * x + y * y + z * z);
  _Vec normalized() {
    final l = length;
    if (l < 1e-9) return this;
    return this * (1 / l);
  }

  double dot(_Vec o) => x * o.x + y * o.y + z * o.z;
}

_Vec _rotate(_Vec p, double rx, double ry, double rz) {
  var x = p.x, y = p.y, z = p.z;
  final cx = math.cos(rx), sx = math.sin(rx);
  var y1 = y * cx - z * sx;
  var z1 = y * sx + z * cx;
  y = y1;
  z = z1;
  final cy = math.cos(ry), sy = math.sin(ry);
  final x1 = x * cy + z * sy;
  z1 = -x * sy + z * cy;
  x = x1;
  z = z1;
  final cz = math.cos(rz), sz = math.sin(rz);
  final x2 = x * cz - y * sz;
  final y2 = x * sz + y * cz;
  return _Vec(x2, y2, z1);
}

class TumblingDie extends StatelessWidget {
  const TumblingDie({
    super.key,
    required this.rx,
    required this.ry,
    required this.rz,
    required this.size,
    required this.blur,
    required this.heading,
    this.held = false,
    this.hint = false,
    this.bad = false,
    this.lift = 0,
  });

  final double rx;
  final double ry;
  final double rz;
  final double size;
  final double blur;
  final double heading;
  final bool held;
  final bool hint;
  final bool bad;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final frame = DiceSprites.nearestTumble(rx, ry, rz);
    Widget die = DieSprite(
      asset: DiceSprites.tumble(frame),
      size: size,
      held: held,
      hint: hint,
      bad: bad,
    );
    if (blur > 0.4) {
      die = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: blur * 1.1,
          sigmaY: blur * 1.1,
        ),
        child: die,
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Transform.translate(
              offset: Offset(0, size * 0.08 + (lift * 0.06).clamp(0.0, 16.0)),
              child: DieContactShadow(size: size, lift: lift),
            ),
          ),
          die,
        ],
      ),
    );
  }
}

class TumblingCubePainter extends CustomPainter {
  TumblingCubePainter({
    required this.rx,
    required this.ry,
    required this.rz,
    required this.held,
    this.hint = false,
    this.bad = false,
  });

  final double rx;
  final double ry;
  final double rz;
  final bool held;
  final bool hint;
  final bool bad;

  static const _verts = [
    _Vec(-1, -1, -1),
    _Vec(1, -1, -1),
    _Vec(1, -1, 1),
    _Vec(-1, -1, 1),
    _Vec(-1, 1, -1),
    _Vec(1, 1, -1),
    _Vec(1, 1, 1),
    _Vec(-1, 1, 1),
  ];

  static const _faces = <(int, List<int>, _Vec)>[
    (1, [7, 6, 5, 4], _Vec(0, 1, 0)),
    (6, [3, 2, 1, 0], _Vec(0, -1, 0)),
    (2, [7, 6, 2, 3], _Vec(0, 0, 1)),
    (5, [5, 4, 0, 1], _Vec(0, 0, -1)),
    (3, [6, 5, 1, 2], _Vec(1, 0, 0)),
    (4, [4, 7, 3, 0], _Vec(-1, 0, 0)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height / 2);
    final rotated = [for (final v in _verts) _rotate(v, rx, ry, rz)];
    final scale = size.width * 0.34;
    Offset project(_Vec p) =>
        Offset(origin.dx + p.x * scale, origin.dy - p.y * scale);

    final projected = [for (final v in rotated) project(v)];
    const light = _Vec(-0.42, 0.74, 0.52);
    final lit = light.normalized();

    final drawn =
        <({int face, List<Offset> q, double z, _Vec n, double shade})>[];
    for (final f in _faces) {
      final n = _rotate(f.$3, rx, ry, rz);
      if (n.z <= 0.02) continue;
      final q = [for (final i in f.$2) projected[i]];
      final z =
          [for (final i in f.$2) rotated[i].z].reduce((a, b) => a + b) / 4;
      final shade = (0.50 + 0.50 * n.dot(lit).clamp(0.0, 1.0)).clamp(0.42, 1.0);
      drawn.add((face: f.$1, q: q, z: z, n: n, shade: shade));
    }
    drawn.sort((a, b) => a.z.compareTo(b.z));

    final ivory = bad
        ? const [Color(0xFFE8D4C0), Color(0xFFD4B89A), Color(0xFFB89070)]
        : held
        ? const [Color(0xFFF0D890), Color(0xFFD4A84B), Color(0xFFB8892E)]
        : const [Color(0xFFEDE4C8), Color(0xFFE0D2B4), Color(0xFFCDB892)];

    for (final d in drawn) {
      final path = _roundFace(d.q);
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            d.q[0],
            d.q[2],
            [
              Color.lerp(ivory.first, ivory[1], 0.18 + (1 - d.shade) * 0.22)!,
              ivory[1],
              Color.lerp(ivory.last, ivory[1], d.shade)!,
            ],
            const [0.0, 0.55, 1.0],
          )
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      if (hint) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.2
            ..color = const Color(0x88FFD27A)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.2)
            ..isAntiAlias = true,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = bad
              ? 2.2
              : hint
              ? 2.4
              : held
              ? 1.8
              : 1.05
          ..color = bad
              ? const Color(0xCC8A3A28)
              : held
              ? const Color(0xCCB8892E)
              : hint
              ? const Color(0xEEC9A24A)
              : const Color(0x44120800)
          ..isAntiAlias = true,
      );
      _pipsUv(canvas, d.q, d.face);
    }
  }

  Path _roundFace(List<Offset> q) {
    if (q.length < 4) return Path()..addPolygon(q, true);
    const radius = 0.18;
    const steps = 4;
    Offset uv(double u, double v) {
      final a = Offset.lerp(q[0], q[1], u)!;
      final b = Offset.lerp(q[3], q[2], u)!;
      return Offset.lerp(a, b, v)!;
    }

    final path = Path();
    final r = radius;
    path.moveTo(uv(r, 0).dx, uv(r, 0).dy);
    path.lineTo(uv(1 - r, 0).dx, uv(1 - r, 0).dy);
    for (var i = 0; i <= steps; i++) {
      final a = 1.57079632679 * (i / steps);
      path.lineTo(
        uv(1 - r + r * math.sin(a), r - r * math.cos(a)).dx,
        uv(1 - r + r * math.sin(a), r - r * math.cos(a)).dy,
      );
    }
    path.lineTo(uv(1, 1 - r).dx, uv(1, 1 - r).dy);
    for (var i = 0; i <= steps; i++) {
      final a = 1.57079632679 * (i / steps);
      path.lineTo(
        uv(1 - r + r * math.cos(a), 1 - r + r * math.sin(a)).dx,
        uv(1 - r + r * math.cos(a), 1 - r + r * math.sin(a)).dy,
      );
    }
    path.lineTo(uv(r, 1).dx, uv(r, 1).dy);
    for (var i = 0; i <= steps; i++) {
      final a = 1.57079632679 * (i / steps);
      path.lineTo(
        uv(r - r * math.sin(a), 1 - r + r * math.cos(a)).dx,
        uv(r - r * math.sin(a), 1 - r + r * math.cos(a)).dy,
      );
    }
    path.lineTo(uv(0, r).dx, uv(0, r).dy);
    for (var i = 0; i <= steps; i++) {
      final a = 1.57079632679 * (i / steps);
      path.lineTo(
        uv(r - r * math.cos(a), r - r * math.sin(a)).dx,
        uv(r - r * math.cos(a), r - r * math.sin(a)).dy,
      );
    }
    path.close();
    return path;
  }

  void _pipsUv(Canvas canvas, List<Offset> q, int face) {
    if (q.length < 4) return;
    Offset uv(double u, double v) {
      final a = Offset.lerp(q[0], q[1], u)!;
      final b = Offset.lerp(q[3], q[2], u)!;
      return Offset.lerp(a, b, v)!;
    }

    final edge = (q[0] - q[1]).distance;
    if (edge < 6) return;
    final pr = edge * 0.074;
    final paint = Paint()..color = const Color(0xFF1A1208);
    final well = Paint()..color = const Color(0x331A1208);
    final glint = Paint()..color = Colors.white.withValues(alpha: 0.22);
    void pip(double u, double v) {
      final p = uv(u, v);
      canvas.drawCircle(p, pr * 1.18, well);
      canvas.drawCircle(p, pr, paint);
      canvas.drawCircle(p.translate(-pr * 0.28, -pr * 0.28), pr * 0.28, glint);
    }

    const o = 0.28;
    const m = 0.5;
    switch (face) {
      case 1:
        pip(m, m);
      case 2:
        pip(m - o, m - o);
        pip(m + o, m + o);
      case 3:
        pip(m - o, m - o);
        pip(m, m);
        pip(m + o, m + o);
      case 4:
        pip(m - o, m - o);
        pip(m + o, m - o);
        pip(m - o, m + o);
        pip(m + o, m + o);
      case 5:
        pip(m - o, m - o);
        pip(m + o, m - o);
        pip(m, m);
        pip(m - o, m + o);
        pip(m + o, m + o);
      case 6:
        pip(m - o, m - o);
        pip(m + o, m - o);
        pip(m - o, m);
        pip(m + o, m);
        pip(m - o, m + o);
        pip(m + o, m + o);
    }
  }

  @override
  bool shouldRepaint(covariant TumblingCubePainter oldDelegate) =>
      oldDelegate.rx != rx ||
      oldDelegate.ry != ry ||
      oldDelegate.rz != rz ||
      oldDelegate.held != held ||
      oldDelegate.hint != hint ||
      oldDelegate.bad != bad;
}

class IvoryDie extends StatelessWidget {
  const IvoryDie({
    super.key,
    required this.face,
    required this.held,
    required this.angle,
    required this.blur,
    required this.size,
    this.hint = false,
    this.bad = false,
    this.glow = 1,
  });

  final int face;
  final bool held;
  final bool hint;
  final bool bad;
  final double glow;
  final double angle;
  final double blur;
  final double size;

  @override
  Widget build(BuildContext context) {
    final halo = hint || bad;
    Widget die = DieSprite(
      asset: DiceSprites.rest(face),
      size: size,
      held: held,
      hint: hint,
      bad: bad,
      glow: glow,
      angle: angle,
    );
    if (hint && glow > 0.02) {
      die = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.18),
          boxShadow: [
            BoxShadow(
              color: Color.fromRGBO(
                255,
                192,
                86,
                (0.95 * glow).clamp(0.0, 1.0),
              ),
              blurRadius: 14 * glow,
              spreadRadius: 3.2 * glow,
            ),
            BoxShadow(
              color: Color.fromRGBO(
                240,
                208,
                112,
                (0.91 * glow).clamp(0.0, 1.0),
              ),
              blurRadius: 5 * glow,
              spreadRadius: 1.2 * glow,
            ),
          ],
        ),
        child: die,
      );
    } else if (bad) {
      die = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.18),
          boxShadow: const [
            BoxShadow(
              color: Color(0xBB8A3A28),
              blurRadius: 10,
              spreadRadius: 1.6,
            ),
          ],
        ),
        child: die,
      );
    }
    if (blur > 0.4) {
      die = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: blur * 1.6,
          sigmaY: blur * 1.6,
        ),
        child: die,
      );
    }
    final body = SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Transform.translate(
              offset: Offset(0, size * 0.10),
              child: DieContactShadow(size: size, lift: 0),
            ),
          ),
          die,
        ],
      ),
    );
    if (!halo) return body;
    return SizedBox(
      width: size + 16,
      height: size + 16,
      child: Center(child: body),
    );
  }
}

class IvoryDiePainter extends CustomPainter {
  IvoryDiePainter({
    required this.face,
    required this.held,
    this.hint = false,
    this.bad = false,
  });

  final int face;
  final bool held;
  final bool hint;
  final bool bad;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(1.8, 1.8, size.width - 3.6, size.height - 3.6),
      Radius.circular(size.width * 0.10),
    );
    canvas.drawRRect(
      r.shift(const Offset(1.4, 2.0)),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );

    if (hint) {
      canvas.drawRRect(
        r.inflate(1.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..color = const Color(0xFFF2C45A),
      );
    }

    final ivory = bad
        ? const [Color(0xFFE8D4C0), Color(0xFFD4B89A), Color(0xFFB89070)]
        : held
        ? const [Color(0xFFF0D890), Color(0xFFD4A84B), Color(0xFFB8892E)]
        : hint
        ? const [Color(0xFFF6E6B8), Color(0xFFE8D49A), Color(0xFFD4B46A)]
        : const [Color(0xFFEDE4C8), Color(0xFFE0D2B4), Color(0xFFCDB892)];
    canvas.drawRRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          r.outerRect.topLeft,
          r.outerRect.bottomRight,
          ivory,
          const [0.0, 0.55, 1.0],
        ),
    );

    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bad
            ? 2.4
            : hint
            ? 2.8
            : held
            ? 2.0
            : 1.15
        ..color = bad
            ? const Color(0xCC8A3A28)
            : held
            ? const Color(0xCCB8892E)
            : hint
            ? const Color(0xFFF0C45A)
            : const Color(0x44120800),
    );

    _pips(canvas, r.outerRect.deflate(size.width * 0.16), face);
  }

  void _pips(Canvas canvas, Rect box, int face) {
    final paint = Paint()..color = const Color(0xFF1A1208);
    final cx = box.center.dx;
    final cy = box.center.dy;
    final o = box.width * 0.28;
    final pr = box.width * 0.09;
    void pip(double x, double y) {
      canvas.drawCircle(Offset(x, y), pr, paint);
      canvas.drawCircle(
        Offset(x - 0.6, y - 0.6),
        pr * 0.35,
        Paint()..color = Colors.white.withValues(alpha: 0.25),
      );
    }

    switch (face) {
      case 1:
        pip(cx, cy);
      case 2:
        pip(cx - o, cy - o);
        pip(cx + o, cy + o);
      case 3:
        pip(cx - o, cy - o);
        pip(cx, cy);
        pip(cx + o, cy + o);
      case 4:
        pip(cx - o, cy - o);
        pip(cx + o, cy - o);
        pip(cx - o, cy + o);
        pip(cx + o, cy + o);
      case 5:
        pip(cx - o, cy - o);
        pip(cx + o, cy - o);
        pip(cx, cy);
        pip(cx - o, cy + o);
        pip(cx + o, cy + o);
      case 6:
        pip(cx - o, cy - o);
        pip(cx + o, cy - o);
        pip(cx - o, cy);
        pip(cx + o, cy);
        pip(cx - o, cy + o);
        pip(cx + o, cy + o);
    }
  }

  @override
  bool shouldRepaint(covariant IvoryDiePainter oldDelegate) =>
      oldDelegate.face != face ||
      oldDelegate.held != held ||
      oldDelegate.hint != hint ||
      oldDelegate.bad != bad;
}
