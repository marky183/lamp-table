import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../engine/match.dart';
import '../engine/run_match.dart';

enum TableSfx {
  pour,
  settle,
  hold,
  bank,
  farkle,
  sixDie,
  hotDice,
  handoff,
  win,
  cardPlay,
  chipPlace,
  chipLift,
  runLock,
  deadTrade,
  book,
  tap,
  cardDeal,
  cardFlip,
  pondDraw,
  shelfTap,
}

enum TableHeat { slog, mid, heater, late }

/// Shared by the dice pit. The session writes these when settings change.
class TableMotion {
  static double speed = 1;
  static bool reduce = false;
}

/// Living-room bed + table stings. Needle mute / Help hush stay.
///
/// CC0 parlor pack. Sources and edits are in `assets/audio/LICENSES.md`.
/// - `audio/music/parlor.ogg` loop
/// - `pour` cup shake · `settle` die on the table · `hold` die set down
/// - `bank` chip clink · `farkle` wooden knock · `hot` chip stack
/// - `book` card fan · `tap` plaque · `win` chip flourish
///
/// Tests and missing plugins stay quiet.
class TableAudio {
  TableAudio._();

  static final TableAudio instance = TableAudio._();

  AudioPlayer? _bed;
  final List<AudioPlayer> _voices = [];
  int _voice = 0;
  final Random _rng = Random();

  /// Short effects share this many players so one hit does not cut the last.
  static const voiceCount = 4;

  /// Widget tests read this; play stays silent.
  final List<TableSfx> debugCues = [];

  @visibleForTesting
  String debugAsset(
    TableSfx kind, {
    TableHeat heat = TableHeat.mid,
    int weight = 0,
  }) => _pick(kind, heat: heat, weight: weight);

  bool muted = false;
  bool hushed = false;
  bool sfxMuted = false;
  bool voiceMuted = false;

  /// Master level for the bed and the stings. 1 is the room default.
  double gain = 1;
  bool _ready = false;
  bool _disabled = false;
  int _line = 0;
  TableHeat _heat = TableHeat.mid;

  static const _pours = [
    'audio/sfx/cup_1.ogg',
    'audio/sfx/cup_2.ogg',
  ];
  static const _settles = [
    'audio/sfx/settle_1.ogg',
    'audio/sfx/settle_2.ogg',
    'audio/sfx/settle_3.ogg',
    'audio/sfx/settle_4.ogg',
  ];
  static const _holds = [
    'audio/sfx/hold_1.ogg',
    'audio/sfx/hold_2.ogg',
    'audio/sfx/hold_3.ogg',
    'audio/sfx/hold_4.ogg',
  ];
  static const _banks = [
    'audio/sfx/bank_1.ogg',
    'audio/sfx/bank_2.ogg',
    'audio/sfx/bank_3.ogg',
    'audio/sfx/bank_4.ogg',
  ];
  static const _farkles = [
    'audio/sfx/farkle_1.ogg',
    'audio/sfx/farkle_2.ogg',
    'audio/sfx/farkle_3.ogg',
    'audio/sfx/farkle_4.ogg',
  ];
  static const _hot = [
    'audio/sfx/hot_1.ogg',
    'audio/sfx/hot_2.ogg',
    'audio/sfx/hot_3.ogg',
    'audio/sfx/hot_4.ogg',
  ];
  static const _hands = [
    'audio/sfx/hand_1.ogg',
    'audio/sfx/hand_2.ogg',
    'audio/sfx/hand_3.ogg',
  ];
  static const _wins = [
    'audio/sfx/win_1.ogg',
    'audio/sfx/win_2.ogg',
    'audio/sfx/win_3.ogg',
  ];
  static const _six = ['audio/sfx/six_die_1.ogg', 'audio/sfx/six_die_2.ogg'];
  static const _cards = [
    'audio/sfx/card_1.ogg',
    'audio/sfx/card_2.ogg',
    'audio/sfx/card_3.ogg',
    'audio/sfx/card_4.ogg',
  ];
  static const _chips = [
    'audio/sfx/chip_1.ogg',
    'audio/sfx/chip_2.ogg',
    'audio/sfx/chip_3.ogg',
  ];
  static const _lifts = [
    'audio/sfx/lift_1.ogg',
    'audio/sfx/lift_2.ogg',
    'audio/sfx/lift_3.ogg',
  ];
  static const _locks = [
    'audio/sfx/lock_1.ogg',
    'audio/sfx/lock_2.ogg',
    'audio/sfx/lock_3.ogg',
  ];
  static const _deads = [
    'audio/sfx/dead_1.ogg',
    'audio/sfx/dead_2.ogg',
    'audio/sfx/dead_3.ogg',
  ];
  static const _books = ['audio/sfx/book_1.ogg', 'audio/sfx/book_2.ogg'];
  static const _taps = [
    'audio/sfx/tap_1.ogg',
    'audio/sfx/tap_2.ogg',
    'audio/sfx/tap_3.ogg',
  ];
  static const _deals = [
    'audio/sfx/deal_1.ogg',
    'audio/sfx/deal_2.ogg',
    'audio/sfx/deal_3.ogg',
  ];
  static const _flips = ['audio/sfx/flip_1.ogg', 'audio/sfx/flip_2.ogg'];
  static const _draws = ['audio/sfx/draw_1.ogg', 'audio/sfx/draw_2.ogg'];
  static const _shelves = [
    'audio/sfx/shelf_1.ogg',
    'audio/sfx/shelf_2.ogg',
    'audio/sfx/shelf_3.ogg',
  ];
  static const _beds = [
    'audio/music/parlor.ogg',
    'audio/music/sunday.ogg',
    'audio/music/kitchen.ogg',
    'audio/music/lowlight.ogg',
  ];

  bool get _inWidgetTest {
    try {
      final binding = WidgetsBinding.instance;
      return binding.runtimeType.toString().contains(
        'TestWidgetsFlutterBinding',
      );
    } on Object {
      return false;
    }
  }

  Future<void> warm() async {
    if (_ready || _disabled || _inWidgetTest) return;
    try {
      final bed = AudioPlayer(playerId: 'lamp-bed');
      await bed.setReleaseMode(ReleaseMode.loop);
      await bed.setPlayerMode(PlayerMode.mediaPlayer);
      await bed.setAudioContext(_context);
      final voices = <AudioPlayer>[];
      for (var i = 0; i < voiceCount; i++) {
        final voice = AudioPlayer(playerId: 'lamp-voice-$i');
        await voice.setReleaseMode(ReleaseMode.release);
        await voice.setPlayerMode(PlayerMode.lowLatency);
        await voice.setAudioContext(_context);
        voices.add(voice);
      }
      _bed = bed;
      _voices
        ..clear()
        ..addAll(voices);
      _ready = true;
      await _preload();
    } on Object {
      _disabled = true;
      _ready = false;
    }
  }

  Future<void> _preload() async {
    final paths = <String>{
      ..._pours,
      ..._settles,
      ..._holds,
      ..._banks,
      ..._farkles,
      ..._hot,
      ..._hands,
      ..._wins,
      ..._six,
      ..._cards,
      ..._chips,
      ..._lifts,
      ..._locks,
      ..._deads,
      ..._books,
      ..._taps,
      ..._deals,
      ..._flips,
      ..._draws,
      ..._shelves,
      ..._beds,
    };
    try {
      await AudioCache.instance.loadAll(paths.toList());
    } on Object {
      // First play can still load on demand.
    }
  }

  AudioContext get _context => AudioContext(
    android: const AudioContextAndroid(
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.ambient,
      options: const {AVAudioSessionOptions.mixWithOthers},
    ),
  );

  Future<void> setNeedle({required bool off, int album = 0}) async {
    muted = off;
    if (off) {
      await _stopBed();
      return;
    }
    await startBed(album);
  }

  Future<void> setHeat(TableHeat heat) async {
    _heat = heat;
    final bed = _bed;
    if (!_ready || bed == null || muted) return;
    try {
      await bed.setVolume(_bedVol());
    } on Object {
      // Quiet.
    }
  }

  double _bedVol() {
    var v = switch (_heat) {
      TableHeat.slog => 0.10,
      TableHeat.mid => 0.14,
      TableHeat.heater => 0.18,
      TableHeat.late => 0.22,
    };
    if (hushed) v *= 0.3;
    return (v * gain).clamp(0.0, 1.0);
  }

  void setGain(double value) {
    gain = value.clamp(0.0, 1.0);
    final bed = _bed;
    if (!_ready || bed == null || muted) return;
    unawaited(bed.setVolume(_bedVol()));
  }

  Future<void> startBed(int album) async {
    if (muted || !_shouldPlay) return;
    await warm();
    final bed = _bed;
    if (!_ready || bed == null) return;
    try {
      final src = _beds[album % _beds.length];
      await bed.setVolume(_bedVol());
      await bed.play(AssetSource(src));
    } on Object {
      // Quiet if the codec or asset is missing.
    }
  }

  Future<void> _stopBed() async {
    try {
      await _bed?.stop();
    } on Object {
      // Quiet.
    }
  }

  static bool _isSoftFelt(TableSfx kind) =>
      kind == TableSfx.hold ||
      kind == TableSfx.cardPlay ||
      kind == TableSfx.chipPlace ||
      kind == TableSfx.chipLift ||
      kind == TableSfx.deadTrade;

  Future<void> cue(
    TableSfx kind, {
    TableHeat heat = TableHeat.mid,
    int weight = 0,
  }) async {
    debugCues.add(kind);
    if (sfxMuted || !_shouldPlay || _inWidgetTest) return;
    if (hushed && _isSoftFelt(kind)) return;
    _heat = heat;
    await warm();
    final voice = _nextVoice();
    if (voice == null) return;
    await _playOn(voice, kind, heat: heat, weight: weight, stopFirst: false);
  }

  /// Second felt hit so a card slap and a chip sit can overlap.
  Future<void> layer(TableSfx kind, {TableHeat heat = TableHeat.mid}) async {
    debugCues.add(kind);
    if (sfxMuted || !_shouldPlay || _inWidgetTest) return;
    if (hushed && _isSoftFelt(kind)) return;
    _heat = heat;
    await warm();
    final voice = _nextVoice();
    if (voice == null) return;
    await _playOn(voice, kind, heat: heat, weight: 0, stopFirst: false);
  }

  AudioPlayer? _nextVoice() {
    if (!_ready || _voices.isEmpty) return null;
    final voice = _voices[_voice % _voices.length];
    _voice++;
    return voice;
  }

  Future<void> _playOn(
    AudioPlayer player,
    TableSfx kind, {
    required TableHeat heat,
    required int weight,
    required bool stopFirst,
  }) async {
    final path = _pick(kind, heat: heat, weight: weight);
    final volume = _volumeFor(kind, heat);
    try {
      if (stopFirst) await player.stop();
      await player.setVolume(volume);
      await player.setPlaybackRate(_rateFor(kind, heat));
      await player.play(AssetSource(path));
    } on Object {
      // Tests and missing codecs stay silent.
    }
  }

  String _pick(TableSfx kind, {required TableHeat heat, required int weight}) {
    if (kind == TableSfx.farkle) {
      final i = (weight <= 0 ? 1 : weight).clamp(1, _farkles.length) - 1;
      return _farkles[i];
    }
    if (kind == TableSfx.bank) {
      return _banks[_heatIndex(heat, _banks.length)];
    }
    if (kind == TableSfx.hotDice) {
      return _hot[_heatIndex(heat, _hot.length)];
    }
    final bank = switch (kind) {
      TableSfx.pour => _pours,
      TableSfx.settle => _settles,
      TableSfx.hold => _holds,
      TableSfx.bank => _banks,
      TableSfx.farkle => _farkles,
      TableSfx.sixDie => _six,
      TableSfx.hotDice => _hot,
      TableSfx.handoff => _hands,
      TableSfx.win => _wins,
      TableSfx.cardPlay => _cards,
      TableSfx.chipPlace => _chips,
      TableSfx.chipLift => _lifts,
      TableSfx.runLock => _locks,
      TableSfx.deadTrade => _deads,
      TableSfx.book => _books,
      TableSfx.tap => _taps,
      TableSfx.cardDeal => _deals,
      TableSfx.cardFlip => _flips,
      TableSfx.pondDraw => _draws,
      TableSfx.shelfTap => _shelves,
    };
    _line++;
    return bank[(_line + _rng.nextInt(bank.length)) % bank.length];
  }

  int _heatIndex(TableHeat heat, int n) {
    final i = switch (heat) {
      TableHeat.slog => 0,
      TableHeat.mid => 1,
      TableHeat.heater => n - 2,
      TableHeat.late => n - 1,
    };
    return i.clamp(0, n - 1);
  }

  double _volumeFor(TableSfx kind, TableHeat heat) {
    var v = switch (kind) {
      TableSfx.pour => 0.55,
      TableSfx.settle => 0.42,
      TableSfx.hold => 0.28,
      TableSfx.bank => 0.58,
      TableSfx.farkle => 0.62,
      TableSfx.sixDie => 0.88,
      TableSfx.hotDice => 0.78,
      TableSfx.handoff => 0.48,
      TableSfx.win => 0.78,
      TableSfx.cardPlay => 0.38,
      TableSfx.chipPlace => 0.5,
      TableSfx.chipLift => 0.42,
      TableSfx.runLock => 0.64,
      TableSfx.deadTrade => 0.36,
      TableSfx.book => 0.52,
      TableSfx.tap => 0.32,
      TableSfx.cardDeal => 0.4,
      TableSfx.cardFlip => 0.36,
      TableSfx.pondDraw => 0.34,
      TableSfx.shelfTap => 0.22,
    };
    v *= switch (heat) {
      TableHeat.slog => 0.78,
      TableHeat.mid => 1,
      TableHeat.heater => 1.08,
      TableHeat.late => 1.16,
    };
    if (hushed) v *= 0.55;
    return (v * gain).clamp(0.0, 1.0);
  }

  double _rateFor(TableSfx kind, TableHeat heat) {
    // Small rate drift so repeated real hits do not land on the same pitch.
    final drift = (_rng.nextDouble() - 0.5) * 0.06;
    final late = heat == TableHeat.late && kind == TableSfx.win ? 0.01 : 0.0;
    return (1 + drift + late).clamp(0.96, 1.05);
  }

  bool get _shouldPlay {
    if (_disabled) return false;
    try {
      if (_inWidgetTest) return false;
      if (kIsWeb) return true;
      return WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused;
    } on Object {
      return false;
    }
  }

  static TableHeat heatFromProgress(int lead, int playTo, {bool late = false}) {
    if (late) return TableHeat.late;
    final line = playTo <= 0 ? 10000 : playTo;
    final r = lead / line;
    if (r >= 0.82) return TableHeat.late;
    if (r >= 0.52) return TableHeat.heater;
    if (r >= 0.22) return TableHeat.mid;
    return TableHeat.slog;
  }

  static TableHeat heatOfRun(RunMatch? match) {
    if (match == null) return TableHeat.mid;
    var lead = 0;
    for (final p in match.players) {
      final n = match.runsForTeam(p.teamId);
      if (n > lead) lead = n;
    }
    return heatFromProgress(
      lead,
      match.rules.runsToWin,
      late: match.isOver || lead + 1 >= match.rules.runsToWin,
    );
  }

  static TableHeat heatOf(FarkleMatch? match) {
    if (match == null) return TableHeat.mid;
    var lead = 0;
    for (final p in match.players) {
      if (p.score > lead) lead = p.score;
    }
    return heatFromProgress(
      lead,
      match.rules.playTo,
      late: match.inFinalRound || match.isOver,
    );
  }

  Future<void> dispose() async {
    await _stopBed();
    try {
      for (final voice in _voices) {
        await voice.dispose();
      }
      _voices.clear();
      await _bed?.dispose();
    } on Object {
      // Quiet.
    }
  }
}
