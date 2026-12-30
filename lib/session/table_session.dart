import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import '../audio/table_audio.dart';
import '../engine/ai.dart';
import '../engine/errors.dart';
import '../engine/go_fish.dart';
import '../engine/house_rules.dart';
import '../engine/match.dart';
import '../engine/run_ai.dart';
import '../engine/run_board.dart';
import '../engine/run_card.dart';
import '../engine/run_match.dart';
import '../engine/run_rules.dart';
import '../engine/night_talk.dart';
import '../engine/score_copy.dart';
import '../engine/scorecard.dart';
import '../engine/scoring.dart';
import '../games/farkle/farkle_command.dart';
import '../games/farkle/farkle_module.dart';
import '../games/run/run_module.dart';
import '../net/friend_table.dart';
import '../net/line_status.dart';
import '../persist/career.dart';
import '../persist/pad_ledger.dart';
import '../persist/roster.dart';
import '../persist/seat_profile.dart';
import '../persist/table_store.dart';
import '../transport/connectivity_status.dart';
import '../transport/firebase_transport.dart';
import '../transport/game_transport.dart';
import '../transport/local_online_harness.dart';
import '../transport/match_envelope.dart';
import '../transport/network_status.dart';
import '../transport/offline_transport.dart';
import '../transport/table_talk.dart';

enum AppSurface { title, profile, room, setup, rules, play, friends, hall }

enum SetupStep { count, names }

/// Room + pad + match. The UI listens; the engine stays UI-agnostic.
///
/// Human turns go through [GameTransport] so offline and friend-async share
/// the same Farkle module. The local Lamp AI still drives the live match
/// on this phone (offline only). FRIENDS is a pad on this transport —
/// not a second networking stack.
class TableSession extends ChangeNotifier {
  TableSession(
    this.store, {
    NetworkStatus? network,
    OnlineAsyncTransport? online,
    this.module = const FarkleModule(),
    String? deviceId,
  }) : network = network ?? ManualNetworkStatus(online: true),
       deviceId = deviceId ?? 'local-device' {
    _hostDeviceId = this.deviceId;
    _guestDeviceId = 'guest-${this.deviceId}';
    line = LineStatus(up: this.network.isOnline);
    _offline = OfflineTransport();
    _online =
        online ??
        LocalOnlineTransport(bus: LocalOnlineBus.shared, network: this.network);
    _transport = _offline;
  }

  final TableStore store;
  final NetworkStatus network;
  final FarkleModule module;
  late final LineStatus line;

  /// Live policy for Lamp / any AI seat. Reads the pad, not a label.
  FarkleAi get ai => FarkleAi(temper: match?.rules.aiTemper ?? draft.aiTemper);

  RunAi get runAi => RunAi(temper: draft.aiTemper);

  late final OfflineTransport _offline;
  late final OnlineAsyncTransport _online;
  GameTransport? _transport;
  StreamSubscription<MatchEnvelope>? _watchSub;
  StreamSubscription<bool>? _netSub;

  AppSurface surface = AppSurface.title;
  SetupStep setupStep = SetupStep.count;
  bool _rulesFromSetup = false;
  AppSurface? _shelfRulesReturn;
  HouseRules draft = HouseRules.official;
  final Map<String, HouseRules> gameRules = {};
  HouseRules? ourHouse;
  FarkleMatch? _match;
  ScorecardMatch? scorecard;
  RunMatch? run;
  FishMatch? fish;
  MatchEnvelope? envelope;
  String deviceId;
  late String _hostDeviceId;
  late String _guestDeviceId;
  SeatProfile profile = SeatProfile.empty;
  SeatProfile guestProfile = SeatProfile.empty;
  bool satDown = false;
  AppSurface _afterProfile = AppSurface.room;
  AppSurface _afterHall = AppSurface.room;
  bool _editingGuest = false;
  int albumIndex = 0;
  bool lampDim = false;
  bool aiBusy = false;
  bool diceInFlight = false;
  int rollEpoch = 0;
  bool scorePadOpen = false;
  bool talkPadOpen = false;
  bool helpOpen = false;
  bool coachOpen = false;
  int coachBeat = 0;
  bool coachSeen = false;
  bool runCoachSeen = false;
  bool fishCoachSeen = false;
  bool needleOff = false;
  bool audioHushed = false;
  bool sfxOn = true;
  bool musicOn = true;
  bool voiceOn = true;
  bool reduceMotion = false;
  int animPercent = 100;
  int volumePercent = 100;

  bool get soundOn => sfxOn || musicOn || voiceOn;
  bool leavingConfirm = false;

  /// Local felt remark. Not friends TALK. One line, replaced each beat.
  String? feltNote;
  String? _lastFeltKind;
  bool _sawLastRound = false;
  String? stubSheet;
  bool hydrated = false;
  String? notice;
  PadLedger ledger = PadLedger();
  PlayerRoster roster = PlayerRoster();
  CareerBook career = CareerBook();
  List<String> shelfPins = List<String>.of(TableStore.defaultShelfPins);

  FriendTable? friendTable;
  LocalChair localChair = LocalChair.host;

  /// Friend-async could not run (airplane, or Firebase not configured).
  bool onlineDegraded = false;

  /// Tests set these to [Duration.zero] so a full Official game can run.
  Duration thinkPause = const Duration(milliseconds: 520);

  Completer<void>? _fishBeatGate;

  /// Go Fish page holds the AI until the ask / book beats finish or are skipped.
  void openFishBeats() {
    final gate = _fishBeatGate;
    if (gate != null && !gate.isCompleted) return;
    _fishBeatGate = Completer<void>();
  }

  void closeFishBeats() {
    final gate = _fishBeatGate;
    _fishBeatGate = null;
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  Future<void> waitFishBeats() async {
    final gate = _fishBeatGate;
    if (gate == null) return;
    await gate.future.timeout(const Duration(seconds: 8), onTimeout: () {});
  }

  /// Which saved table the play surface should show.
  String? foreground;
  Duration tossPause = const Duration(milliseconds: 1520);

  /// Reduced-motion lock. Null uses [tossPause]. Tests keep tossPause at zero.
  Duration? tossPauseOverride;

  GameTransport get transport => _transport ?? _offline;

  FarkleMatch? get match => _match;

  /// Tests assign a live match; it rides [OfflineTransport] unless FRIENDS
  /// already opened a shared table on this phone.
  set match(FarkleMatch? value) {
    _match = value;
    _primeFeltTalk(value);
    if (value == null) {
      envelope = null;
      return;
    }
    if (friendTable != null && !airplaneMode) {
      _attachFriendMatch(value);
      return;
    }
    _transport = _offline;
    envelope = _offline.attach(
      match: value,
      module: module,
      deviceId: deviceId,
    );
  }

  String get gameId {
    if (fish != null) return 'go-fish';
    if (run != null) return RunModule.gameId;
    if (scorecard != null) return 'scorecard';
    return envelope?.gameId ?? FarkleModule.gameId;
  }

  bool get isOnlineMatch => envelope?.isOnline ?? false;

  bool get airplaneMode => !network.isOnline;

  /// Shared-table pad is open and the line is up.
  bool get onlineAsync => friendTable != null && !airplaneMode && line.up;

  String get myPlayerId => localChair == LocalChair.host ? 'p0' : 'p1';

  /// Seat this device owns. Pass-and-play still acts as the current chair.
  String get localSeatId {
    final env = envelope;
    if (env == null) return myPlayerId;
    for (final entry in env.seatOwners.entries) {
      if (entry.value == deviceId) return entry.key;
    }
    return myPlayerId;
  }

  bool get isLocalTurn {
    final m = _match;
    if (m == null || m.actor.isAi) return false;
    if (!isOnlineMatch) return true;
    return m.actor.id == localSeatId;
  }

  bool get canActNow => isLocalTurn && !(isOnlineMatch && airplaneMode);

  bool get waitingOnFriend =>
      isOnlineMatch && _match != null && !_match!.isOver && !isLocalTurn;

  bool get waitingForOtherChair => waitingOnFriend;

  bool get isMySeat {
    final m = match;
    if (m == null || m.isOver) return true;
    if (!isOnlineMatch) return !m.actor.isAi;
    return m.actor.id == localSeatId;
  }

  bool get seatingGuest => _editingGuest;

  bool get canHumanAct =>
      canActNow && !waitingForOtherChair && !diceInFlight && !aiBusy;

  String? get inviteCode =>
      envelope?.inviteCode ?? friendTable?.code ?? store.loadLastInvite();

  (String, String) get friendsSheetCopy {
    if (airplaneMode) {
      return (
        'The other chairs',
        'You are offline. You vs Lamp and pass-and-play still work on this phone. Friend async waits until you have a connection.',
      );
    }
    if (!FirebaseTransport.isConfigured) {
      final code = inviteCode;
      final harness = code == null || code.isEmpty
          ? 'Friend async uses the local two-seat harness until Firebase is wired (firebase/README.md). Deal a Friend · async pad, then join the invite from a second session.'
          : 'Open invite $code on the other seat. Firebase is not configured in this build — the local harness is the online table.';
      return ('The other chairs', harness);
    }
    return (
      'The other chairs',
      'Host a Friend · async pad and send the invite. Turns travel on the same Farkle engine.',
    );
  }

  Future<void> hydrate() async {
    await store.init();
    deviceId = await store.loadOrCreateDeviceId();
    _hostDeviceId = deviceId;
    _guestDeviceId = 'guest-$deviceId';
    draft = await store.loadLastRules() ?? HouseRules.official;
    for (final id in const ['farkle', 'run', 'go-fish', 'scorecard']) {
      final saved = await store.loadGameRules(id);
      if (saved != null) gameRules[id] = saved;
    }
    ourHouse = await store.loadOurHouse();
    envelope = await store.loadEnvelope(deviceId: deviceId);
    if (envelope != null) {
      _match = FarkleMatch.fromJson(envelope!.state);
    } else {
      _match = await store.loadMatch();
    }
    albumIndex = store.loadAlbumIndex();
    lampDim = store.loadLampDim();
    satDown = store.loadSatDown();
    profile = (store.loadProfile() ?? SeatProfile.empty).ensureId();
    if (profile.seatId.isNotEmpty) {
      await store.saveProfile(profile);
    }
    guestProfile = store.loadGuestProfile() ?? SeatProfile.empty;
    line.up = store.loadLineUp();
    localChair = store.loadLocalChair();
    if (localChair == LocalChair.guest) {
      deviceId = _guestDeviceId;
    }

    final code = store.loadActiveFriendCode();
    if (code != null) {
      friendTable = await store.loadFriendTable(code);
    }

    ledger = store.loadLedger();
    roster = store.loadRoster();
    career = store.loadCareer();
    shelfPins = store.loadShelfPins();
    coachSeen = store.loadCoachSeen();
    runCoachSeen = store.loadRunCoachSeen();
    fishCoachSeen = store.loadFishCoachSeen();
    scorecard = await store.loadScorecard();
    run = await store.loadRun();
    fish = await store.loadFish();
    needleOff = store.loadNeedleOff();
    audioHushed = store.loadAudioHushed();
    sfxOn = store.loadSfxOn();
    musicOn = store.loadMusicOn() && !needleOff;
    voiceOn = store.loadVoiceOn();
    reduceMotion = store.loadReduceMotion();
    animPercent = store.loadAnimPercent();
    volumePercent = store.loadVolumePercent();
    _applySound();
    final storedTemper = store.loadAiTemper();
    if (storedTemper != null) {
      draft = draft.copyWith(aiTemper: storedTemper);
      if (ourHouse != null) {
        ourHouse = ourHouse!.copyWith(aiTemper: storedTemper);
      }
    }
    if (_match != null && _match!.isOver) {
      await _recordFinishIfNeeded();
    }
    _bindRestoredMatch();
    _primeFeltTalk(_match);
    hydrated = true;
    if (!satDown) {
      surface = AppSurface.title;
    } else if (!profile.isComplete) {
      surface = AppSurface.profile;
    } else if (_match != null ||
        (scorecard != null && !scorecard!.isOver) ||
        (run != null && !run!.isOver) ||
        (fish != null && !fish!.over)) {
      surface = AppSurface.play;
    } else {
      surface = AppSurface.room;
    }
    onlineDegraded = isOnlineMatch && airplaneMode;
    _netSub ??= network.changes.listen((_) {
      onlineDegraded = isOnlineMatch && airplaneMode;
      notifyListeners();
    });
    if (surface == AppSurface.play &&
        (_match != null || run != null || fish != null)) {
      maybeStartCoach();
    }
    notifyListeners();
    if (surface == AppSurface.play) {
      _syncNeedle();
    }
    if (surface == AppSurface.play &&
        _match != null &&
        _match!.actor.isAi &&
        !_match!.isOver) {
      _runAi();
    }
    if (surface == AppSurface.play &&
        run != null &&
        run!.actor.isAi &&
        !run!.isOver) {
      _runRunAi();
    }
  }

  void _bindRestoredMatch() {
    final m = _match;
    final env = envelope;
    if (m == null) {
      _transport = _offline;
      return;
    }
    if (env != null && env.isOnline) {
      _transport = _online;
      final online = _online;
      if (online is LocalOnlineTransport) {
        online.bus.put(env);
      }
      _listen(env.matchId);
      return;
    }
    _transport = _offline;
    if (env != null) {
      _offline.restore(env, m);
    } else {
      envelope = _offline.attach(match: m, module: module, deviceId: deviceId);
    }
  }

  RulesPreset get preset => classifyPreset(draft, ourHouse);

  RulesPreset get runPreset => classifyRunPreset(draft, ourHouse);

  bool get rulesAreLocked =>
      match?.rulesLocked ??
      scorecard?.rulesLocked ??
      (run != null && !run!.isOver);

  /// Picture locks on the first chip, dead-card trade, or stuck pass.
  bool get runLayoutLocked => run?.layoutLocked ?? false;

  String labelFor(FarklePlayer player) {
    final claim = friendTable?.claimForPlayer(player.id);
    if (claim != null) return claim.displayName;
    final typed = player.name.trim();
    final generic = typed.isEmpty || typed.toLowerCase() == 'you';
    if (!player.isAi &&
        generic &&
        profile.isComplete &&
        (player.id == localSeatId || player.id == 'p0') &&
        !isOnlineMatch) {
      return profile.name;
    }
    return typed.isEmpty ? 'You' : typed;
  }

  Color chipFor(FarklePlayer player) {
    final claim = friendTable?.claimForPlayer(player.id);
    if (claim != null) {
      return SeatChip
          .swatches[claim.chipIndex.clamp(0, SeatChip.swatches.length - 1)]
          .color;
    }
    if (!player.isAi &&
        (player.id == 'p0' || player.name.toLowerCase() == 'you')) {
      return profile.chipColor;
    }
    return const Color(0xFFC9A24A);
  }

  /// Fresh title: which shelf object they lifted. Consumed after the seat card.
  bool _sitForRun = false;
  bool _sitForScorecard = false;
  bool _sitForFish = false;

  Future<void> sitDown({
    bool runBox = false,
    bool scorecardPad = false,
    bool goFish = false,
  }) async {
    _sitForRun = runBox;
    _sitForScorecard = !runBox && scorecardPad;
    _sitForFish = !runBox && !scorecardPad && goFish;
    satDown = true;
    await store.saveSatDown(true);
    if (!profile.isComplete) {
      _afterProfile = AppSurface.room;
      surface = AppSurface.profile;
    } else {
      _openAfterSit();
    }
    notifyListeners();
  }

  void _openAfterSit() {
    if (_sitForRun) {
      _sitForRun = false;
      _sitForScorecard = false;
      _sitForFish = false;
      openRunSetup();
      return;
    }
    if (_sitForScorecard) {
      _sitForScorecard = false;
      _sitForFish = false;
      openScorecardSetup();
      return;
    }
    if (_sitForFish) {
      _sitForFish = false;
      openGoFish();
      return;
    }
    surface = AppSurface.room;
  }

  void openProfile() {
    _editingGuest = false;
    _afterProfile = surface == AppSurface.profile ? AppSurface.room : surface;
    if (_afterProfile == AppSurface.title) _afterProfile = AppSurface.room;
    surface = AppSurface.profile;
    stubSheet = null;
    notifyListeners();
  }

  Future<void> saveProfile(SeatProfile next) async {
    if (!next.isComplete) return;
    final stamped = next.ensureId();
    if (_editingGuest) {
      guestProfile = stamped;
      await store.saveGuestProfile(stamped);
      _editingGuest = false;
      await _claimGuestChair(stamped);
      surface = friendTable != null ? AppSurface.friends : AppSurface.room;
    } else {
      profile = stamped;
      await store.saveProfile(stamped);
      if (friendTable != null && localChair == LocalChair.host) {
        friendTable!.host = TableClaim.fromProfile(stamped);
        friendTable!.revision++;
        await store.saveFriendTable(friendTable!);
      }
      if (_afterProfile == AppSurface.room) {
        _openAfterSit();
      } else {
        surface = _afterProfile;
      }
    }
    notifyListeners();
  }

  void cancelProfile() {
    if (_editingGuest) {
      _editingGuest = false;
      surface = AppSurface.friends;
      notifyListeners();
      return;
    }
    if (!profile.isComplete) return;
    surface = _afterProfile;
    notifyListeners();
  }

  void openRules() {
    scorePadOpen = false;
    talkPadOpen = false;
    _rulesFromSetup = false;
    if (match != null && !match!.isOver) {
      draft = match!.rules;
    } else if (scorecard != null && !scorecard!.isOver) {
      draft = scorecard!.rules;
    } else if (run != null && !run!.isOver) {
      draft = draft.copyWith(runTable: true, scorecardOnly: false);
    }
    surface = AppSurface.rules;
    notifyListeners();
  }

  /// Tray tap: resume a live pad, or sit count → names before the first pour.
  void pickUpTray() {
    stubSheet = null;
    if (match != null && !match!.isOver) {
      resumeMatch();
      return;
    }
    if (scorecard != null && !scorecard!.isOver) {
      surface = AppSurface.play;
      notifyListeners();
      return;
    }
    if (run != null && !run!.isOver) {
      surface = AppSurface.play;
      notifyListeners();
      return;
    }
    setupStep = SetupStep.count;
    _rulesFromSetup = false;
    if (draft.mode == PlayMode.friendAsync) {
      draft = draft.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: HouseRules.minPassSeats,
        aiSeats: const [],
        scorecardOnly: false,
        runTable: false,
      );
    }
    surface = AppSurface.setup;
    notifyListeners();
  }

  /// Shelf pad: resume a parked scorecard, or names → enter scores.
  void openScorecardSetup() {
    stubSheet = null;
    if (scorecard != null && !scorecard!.isOver) {
      surface = AppSurface.play;
      notifyListeners();
      return;
    }
    setScorecardOnly(true);
    setupStep = SetupStep.count;
    _rulesFromSetup = false;
    surface = AppSurface.setup;
    notifyListeners();
  }

  /// Room rail / drawer: count chairs for Run, or resume a live board.
  void openRunSetup() {
    stubSheet = null;
    if (run != null && !run!.isOver) {
      surface = AppSurface.play;
      notifyListeners();
      if (run!.actor.isAi) _runRunAi();
      return;
    }
    setRunTable(true);
    setupStep = SetupStep.count;
    _rulesFromSetup = false;
    surface = AppSurface.setup;
    notifyListeners();
  }

  /// Kids drawer: resume a live pond, or deal 2–6 pass-and-play seats.
  Future<void> openGoFish({int seats = 2, bool lamp = false}) async {
    stubSheet = null;
    if (fish != null && !fish!.over) {
      surface = AppSurface.play;
      notifyListeners();
      maybeStartCoach();
      if (!fish!.actorSeat.isHuman && !fish!.over) {
        await _runFishAi();
      }
      return;
    }
    if (fish != null && fish!.over) {
      await _dealFish(
        names: [for (final s in fish!.seats) s.name],
        humans: [for (final s in fish!.seats) s.isHuman],
      );
      return;
    }
    await _dealFish(
      names: fishSeatNames(seats.clamp(fishMinSeats, fishMaxSeats)),
      humans: [
        for (var i = 0; i < seats.clamp(fishMinSeats, fishMaxSeats); i++)
          !(lamp && i == seats.clamp(fishMinSeats, fishMaxSeats) - 1),
      ],
    );
  }

  Future<void> setFishSeats(int n) async {
    final live = fish;
    if (live != null && live.unlocked) return;
    final seats = n.clamp(fishMinSeats, fishMaxSeats);
    final lamp = live != null && live.seats.any((s) => !s.isHuman);
    await _dealFish(
      names: fishSeatNames(seats),
      humans: [for (var i = 0; i < seats; i++) !(lamp && i == seats - 1)],
    );
  }

  Future<void> seatFishLamp(bool on) async {
    final live = fish;
    if (live != null && live.unlocked) return;
    final n = live?.seatCount ?? 2;
    await _dealFish(
      names: [
        for (var i = 0; i < n; i++)
          i == n - 1 && on ? 'Lamp' : fishSeatNames(n)[i],
      ],
      humans: [for (var i = 0; i < n; i++) !(on && i == n - 1)],
    );
  }

  Future<void> _dealFish({
    required List<String> names,
    List<bool>? humans,
  }) async {
    final seated = List<String>.of(names);
    if (seated.isNotEmpty &&
        profile.isComplete &&
        (seated[0].isEmpty || seated[0].toLowerCase() == 'you')) {
      seated[0] = profile.name;
    }
    fish = FishMatch.newGame(names: seated, humans: humans);
    TableAudio.instance.cue(TableSfx.cardDeal);
    foreground = 'go-fish';
    surface = AppSurface.play;
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    leavingConfirm = false;
    await store.saveFish(fish!);
    maybeStartCoach();
    notifyListeners();
    if (!fish!.actorSeat.isHuman && !fish!.over) {
      await _runFishAi();
    }
  }

  Future<void> askFish(int target, int rank) async {
    final pond = fish;
    if (pond == null || pond.over || aiBusy) return;
    if (!pond.actorSeat.isHuman) return;
    if (!pond.canAsk(target, rank)) return;
    pond.ask(target, rank);
    await store.saveFish(pond);
    if (pond.handingOff &&
        pond.pendingHandTo != null &&
        !pond.seats[pond.pendingHandTo!].isHuman) {
      pond.handToNext();
      await store.saveFish(pond);
      notifyListeners();
      await _runFishAi();
      return;
    }
    notifyListeners();
  }

  Future<void> _runFishAi() async {
    final pond = fish;
    if (pond == null || pond.actorSeat.isHuman || pond.over || aiBusy) {
      return;
    }
    aiBusy = true;
    notifyListeners();
    try {
      var guard = 0;
      while (!pond.over && guard < 40) {
        if (pond.handingOff) {
          final next = pond.pendingHandTo;
          if (next != null &&
              next >= 0 &&
              next < pond.seats.length &&
              !pond.seats[next].isHuman) {
            pond.handToNext();
            await store.saveFish(pond);
            notifyListeners();
            continue;
          }
          break;
        }
        if (pond.actorSeat.isHuman || pond.phase != FishPhase.asking) break;
        guard++;
        if (thinkPause > Duration.zero) {
          if (guard == 1) {
            await Future<void>.delayed(thinkPause);
          } else {
            await Future<void>.delayed(Duration.zero);
            await waitFishBeats();
            await Future<void>.delayed(thinkPause);
          }
        }
        final pick = pond.lampAsk();
        if (pick == null) break;
        if (thinkPause > Duration.zero) openFishBeats();
        pond.ask(pick.target, pick.rank);
        await store.saveFish(pond);
        notifyListeners();
      }
    } finally {
      aiBusy = false;
      if (fish != null) await store.saveFish(fish!);
      notifyListeners();
    }
  }

  void backToSetupFromRules() {
    _rulesFromSetup = false;
    setupStep = SetupStep.count;
    surface = AppSurface.setup;
    notifyListeners();
  }

  void setSetupCount(int n) {
    if (rulesAreLocked) return;
    final seats = n.clamp(HouseRules.minPassSeats, HouseRules.maxPassSeats);
    var shape = draft.runShape;
    if (draft.runTable) {
      final parsed = shape.isEmpty
          ? RunRules.defaultShape(seats)
          : RunShapeId.parse(shape);
      if (!RunRules.shapeLegal(seats, parsed)) {
        shape = RunRules.defaultShape(seats).name;
      }
    }
    draft = draft
        .copyWith(
          mode: PlayMode.passAndPlay,
          humanCount: seats,
          aiSeats: const [],
          runShape: shape,
        )
        .withSeatTotal(seats)
        .copyWith(
          aiSeats: const [],
          mode: PlayMode.passAndPlay,
          humanCount: seats,
          runShape: shape,
        );
    _persistDraft();
    notifyListeners();
  }

  void setScorecardOnly(bool on) {
    draft = draft.copyWith(
      scorecardOnly: on,
      runTable: on ? false : draft.runTable,
      mode: PlayMode.passAndPlay,
      aiSeats: on ? const [] : draft.aiSeats,
      humanCount: draft.seatCount.clamp(
        HouseRules.minPassSeats,
        HouseRules.maxPassSeats,
      ),
    );
    _persistDraft();
    notifyListeners();
  }

  void setRunTable(bool on) {
    final seats = draft.seatCount.clamp(
      HouseRules.minPassSeats,
      HouseRules.maxPassSeats,
    );
    final shape = on
        ? (draft.runShape.isEmpty
              ? RunRules.defaultShape(seats).name
              : (RunRules.shapeLegal(seats, RunShapeId.parse(draft.runShape))
                    ? draft.runShape
                    : RunRules.defaultShape(seats).name))
        : draft.runShape;
    draft = draft
        .copyWith(
          runTable: on,
          scorecardOnly: on ? false : draft.scorecardOnly,
          mode: PlayMode.passAndPlay,
          aiSeats: on ? const [] : draft.aiSeats,
          humanCount: seats,
          runShape: shape,
        )
        .withSeatTotal(seats)
        .copyWith(
          runTable: on,
          scorecardOnly: on ? false : draft.scorecardOnly,
          mode: PlayMode.passAndPlay,
          humanCount: seats,
          aiSeats: on ? const [] : draft.aiSeats,
          runShape: shape,
        );
    _persistDraft();
    notifyListeners();
  }

  void setRunShape(RunShape shape) {
    if (rulesAreLocked || !draft.runTable) return;
    final n = draft.seatCount.clamp(2, 8);
    if (!RunRules.shapeLegal(n, shape)) return;
    draft = draft.copyWith(runShape: shape.name);
    _persistDraft();
    notifyListeners();
  }

  RunLayout get draftRunLayout => RunLayoutCopy.parse(
    draft.runLayout.isEmpty ? RunLayout.official.name : draft.runLayout,
  );

  bool get hasSavedRunPicture =>
      draft.runLayoutCodes.length == 100 &&
      RunBoard.codesAreLegal(draft.runLayoutCodes);

  void setRunLayout(RunLayout layout) {
    if (!draft.runTable) return;
    if (runLayoutLocked) return;
    var codes = draft.runLayoutCodes;
    if (layout != RunLayout.custom) {
      codes = const [];
    } else if (!RunBoard.codesAreLegal(codes)) {
      layout = RunLayout.official;
      codes = const [];
    }
    draft = draft.copyWith(runLayout: layout.name, runLayoutCodes: codes);
    _applyLiveRunBoard();
    if (layout != RunLayout.official) {
      _rememberRunLayout();
    }
    _persistDraft();
    notifyListeners();
  }

  void applyRunNight(RulesPreset which) {
    if (!draft.runTable || runLayoutLocked) return;
    switch (which) {
      case RulesPreset.official:
        setRunLayout(RunLayout.official);
      case RulesPreset.kids:
        setRunLayout(RunLayout.lantern);
      case RulesPreset.ourHouse:
        final house = ourHouse;
        final saved = house?.runLayout ?? '';
        if (saved.isNotEmpty && saved != RunLayout.official.name) {
          draft = draft.copyWith(
            runLayout: saved,
            runLayoutCodes: house?.runLayoutCodes ?? const [],
          );
          _applyLiveRunBoard();
          _persistDraft();
          notifyListeners();
        } else if (house != null &&
            house.runLayoutCodes.length == 100 &&
            RunBoard.codesAreLegal(house.runLayoutCodes)) {
          draft = draft.copyWith(
            runLayout: RunLayout.custom.name,
            runLayoutCodes: house.runLayoutCodes,
          );
          _applyLiveRunBoard();
          _persistDraft();
          notifyListeners();
        } else {
          setRunLayout(RunLayout.mirror);
        }
      case RulesPreset.custom:
        break;
    }
  }

  /// Keep the live picture as Our house custom. Cheap save/load.
  void keepRunPicture() {
    final board = run;
    if (board == null || !board.board.isLegal) return;
    draft = draft.copyWith(
      runLayout: RunLayout.custom.name,
      runLayoutCodes: List<String?>.from(board.board.codes),
    );
    _rememberRunLayout();
    _persistDraft();
    notifyListeners();
  }

  void _applyLiveRunBoard() {
    final live = run;
    if (live == null || live.layoutLocked) return;
    final picture = RunBoard.fromLayout(
      draftRunLayout,
      rng: live.rng,
      custom: draft.runLayoutCodes,
    );
    if (live.applyBoard(picture)) {
      store.saveRun(live);
    }
  }

  void _rememberRunLayout() {
    final base = ourHouse ?? HouseRules.ourHouse;
    ourHouse = base.copyWith(
      runLayout: draft.runLayout,
      runLayoutCodes: draft.runLayoutCodes,
    );
    store.saveOurHouse(ourHouse!);
  }

  RunRules get draftRunRules {
    final n = draft.seatCount.clamp(2, 8);
    final shape = draft.runShape.isEmpty
        ? RunRules.defaultShape(n)
        : RunShapeId.parse(draft.runShape);
    return RunRules.forTable(
      n,
      shape: shape,
      names: [
        for (var i = 0; i < n; i++)
          i < draft.playerNames.length ? draft.playerNames[i] : '',
      ],
      layout: draftRunLayout,
      layoutCodes: draft.runLayoutCodes,
    );
  }

  void continueToNames() {
    setupStep = SetupStep.names;
    notifyListeners();
  }

  void backToCount() {
    setupStep = SetupStep.count;
    notifyListeners();
  }

  static final _lampTyped = RegExp(
    r'^(?:the\s+)?lamp(?:\s+\d+)?$',
    caseSensitive: false,
  );

  void setSeatName(int index, String name) {
    // Names stay editable at setup even when a parked game locks the rules.
    if (index > 0 && _lampTyped.hasMatch(name.trim())) {
      if (!draft.seatIsAi(index)) {
        draft = draft.toggleChairAi(index);
      }
      _persistDraft();
      notifyListeners();
      return;
    }
    draft = draft.withSeatName(index, name);
    _persistDraft();
    notifyListeners();
  }

  void toggleSetupLamp(int index) {
    if (rulesAreLocked || draft.scorecardOnly) return;
    draft = draft.toggleChairAi(index);
    _persistDraft();
    notifyListeners();
  }

  void openHouseFromSetup() {
    _rulesFromSetup = true;
    surface = AppSurface.rules;
    notifyListeners();
  }

  /// House pad opened from the scaled-shelf setup sheet. Back returns there.
  void openHouseFromShelf() {
    _rulesFromSetup = false;
    _shelfRulesReturn = surface == AppSurface.title
        ? AppSurface.title
        : AppSurface.room;
    surface = AppSurface.rules;
    notifyListeners();
  }

  Future<void> setShelfPins(List<String> ids) async {
    final seen = <String>{};
    final next = <String>[];
    for (final id in ids) {
      if (id.isEmpty || !seen.add(id)) continue;
      next.add(id);
    }
    shelfPins = next;
    await store.saveShelfPins(next);
    notifyListeners();
  }

  /// Deal a shelf game through the existing Farkle, Run, or Go Fish paths.
  Future<void> startShelfTable({
    required String gameId,
    required int seats,
    required AiTemper mood,
    required Set<int> lampSeats,
    List<String>? seatNames,
  }) async {
    if (!satDown) {
      satDown = true;
      await store.saveSatDown(true);
    }
    final saved = gameRules[gameId];
    if (saved != null) {
      draft = saved.copyWith(
        aiTemper: mood,
        runTable: gameId == 'run',
        scorecardOnly: gameId == 'scorecard',
      );
    }
    if (gameId == 'go-fish') {
      await _startShelfFish(seats, lampSeats, seatNames: seatNames, mood: mood);
      return;
    }
    final n = seats.clamp(HouseRules.minPassSeats, HouseRules.maxPassSeats);
    final lamps = lampSeats.where((i) => i > 0 && i < n).toList()..sort();
    var rules = draft.copyWith(
      aiTemper: mood,
      mode: PlayMode.passAndPlay,
      humanCount: n,
      aiSeats: const [],
      scorecardOnly: gameId == 'scorecard',
      runTable: gameId == 'run',
      runShape: gameId == 'run'
          ? RunRules.defaultShape(n).name
          : draft.runShape,
    );
    rules = rules
        .withSeatTotal(n)
        .copyWith(
          aiSeats: const [],
          mode: PlayMode.passAndPlay,
          humanCount: n,
          aiTemper: mood,
          scorecardOnly: gameId == 'scorecard',
          runTable: gameId == 'run',
        );
    if (gameId != 'scorecard') {
      for (final seat in lamps) {
        rules = rules.toggleChairAi(seat);
      }
    }
    if (profile.isComplete) {
      rules = rules.withSeatName(0, profile.name);
    }
    if (seatNames != null) {
      for (var i = 0; i < seatNames.length && i < rules.seatCount; i++) {
        final typed = seatNames[i].trim();
        if (typed.isNotEmpty) rules = rules.withSeatName(i, typed);
      }
    }
    draft = rules;
    _rememberGameRules(rules);
    _persistDraft();
    await store.saveAiTemper(mood);
    await dealMeIn();
  }

  Future<void> _startShelfFish(
    int seats,
    Set<int> lampSeats, {
    List<String>? seatNames,
    AiTemper? mood,
  }) async {
    final n = seats.clamp(fishMinSeats, fishMaxSeats);
    final lamps = lampSeats.where((i) => i > 0 && i < n).toList()..sort();
    final names = <String>[];
    final humans = <bool>[];
    var lampNo = 0;
    for (var i = 0; i < n; i++) {
      final lamp = lamps.contains(i);
      humans.add(!lamp);
      final typed = seatNames != null && i < seatNames.length
          ? seatNames[i].trim()
          : '';
      if (lamp) {
        lampNo++;
        names.add(lamps.length == 1 ? 'Lamp' : 'Lamp $lampNo');
      } else if (typed.isNotEmpty) {
        names.add(typed);
      } else if (i == 0 && profile.isComplete) {
        names.add(profile.name);
      } else if (i == 0) {
        names.add('You');
      } else {
        names.add(HouseRules.passSeatNames[i]);
      }
    }
    await _dealFish(names: names, humans: humans);
    final sitting = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: n,
      aiSeats: lamps,
      aiTemper: mood ?? draft.aiTemper,
      seatNames: names,
    );
    gameRules['go-fish'] = sitting;
    await store.saveGameRules('go-fish', sitting);
  }

  void showFriendsComing() {
    stubSheet = 'friends-coming';
    notifyListeners();
  }

  void openFriends() {
    stubSheet = null;
    notice = null;
    surface = AppSurface.friends;
    notifyListeners();
  }

  void backToRoom() {
    surface = AppSurface.room;
    stubSheet = null;
    notifyListeners();
  }

  Future<void> setLineUp(bool up) async {
    line.up = up;
    await store.saveLineUp(up);
    final net = network;
    if (net is ManualNetworkStatus) {
      net.setOnline(up);
    } else if (net is ConnectivityNetworkStatus) {
      net.setLineUp(up);
    }
    if (!up && (isOnlineMatch || friendTable != null)) {
      await fallbackOffline();
      notice = 'The line is down. This table is local now.';
    }
    notifyListeners();
  }

  Future<String?> createFriendTable() async {
    if (!line.up || airplaneMode) {
      notice = 'Airplane. Deal solo or pass-and-play instead.';
      notifyListeners();
      return notice;
    }
    if (!profile.isComplete) {
      notice = 'Take a chair before you invite one.';
      notifyListeners();
      return notice;
    }
    var code = InviteCode.mint();
    while (await store.loadFriendTable(code) != null || _inviteTaken(code)) {
      code = InviteCode.mint();
    }
    final host = TableClaim.fromProfile(profile.ensureId());
    friendTable = FriendTable(code: code, gameId: module.id, host: host);
    localChair = LocalChair.host;
    deviceId = _hostDeviceId;
    draft = draft.copyWith(mode: PlayMode.friendAsync, humanCount: 2);
    await store.saveFriendTable(friendTable!);
    await store.saveLocalChair(localChair);
    await store.saveLastInvite(code);
    notice = null;
    notifyListeners();
    return null;
  }

  Future<String?> joinFriendTable(String raw) async {
    if (!line.up || airplaneMode) {
      notice = 'Airplane. Join later, or deal a local table.';
      notifyListeners();
      return notice;
    }
    final code = raw.trim().toUpperCase();
    if (code.length < 4 || code.length > 8) {
      notice = 'A table code is four letters.';
      notifyListeners();
      return notice;
    }

    final existingMatch = _match;
    try {
      final table = await store.loadFriendTable(code);
      if (table != null) {
        friendTable = table;
        if (table.host.seatId == profile.ensureId().seatId) {
          localChair = LocalChair.host;
          deviceId = _hostDeviceId;
        } else {
          if (!profile.isComplete) {
            notice = 'Take a chair before you join.';
            notifyListeners();
            return notice;
          }
          await _claimGuestChair(profile.ensureId());
        }
        if (table.matchJson != null && _match == null) {
          match = FarkleMatch.fromJson(table.matchJson!);
        }
        await store.saveLocalChair(localChair);
        await store.saveActiveFriendCode(code);
        notice = null;
        notifyListeners();
        return null;
      }

      await joinFriendMatch(
        code,
        displayName: profile.isComplete ? profile.name : null,
      );
      notice = null;
      notifyListeners();
      return null;
    } on Object {
      if (existingMatch != null) {
        _match = existingMatch;
      }
      if (!isOnlineMatch) {
        _transport = _offline;
      }
      notice = 'No table sits on $code.';
      notifyListeners();
      return notice;
    }
  }

  Future<void> sitAsOtherChair() async {
    if (friendTable == null) return;
    if (localChair == LocalChair.host) {
      if (!guestProfile.isComplete) {
        _editingGuest = true;
        _afterProfile = AppSurface.friends;
        surface = AppSurface.profile;
        notifyListeners();
        return;
      }
      await _claimGuestChair(guestProfile.ensureId());
    } else {
      localChair = LocalChair.host;
      deviceId = _hostDeviceId;
      await store.saveLocalChair(localChair);
    }
    notifyListeners();
  }

  Future<void> leaveFriendTable() async {
    await fallbackOffline();
    notifyListeners();
  }

  /// Airplane / failed remote: keep the match, stop treating it as shared.
  Future<void> fallbackOffline() async {
    final live = _match;
    friendTable = null;
    localChair = LocalChair.host;
    deviceId = _hostDeviceId;
    await store.saveActiveFriendCode(null);
    await store.saveLocalChair(localChair);
    await _watchSub?.cancel();
    _watchSub = null;
    _transport = _offline;
    if (live != null) {
      envelope = _offline.attach(
        match: live,
        module: module,
        deviceId: deviceId,
        talk: envelope?.talk,
      );
      await store.saveEnvelope(envelope!);
    } else {
      envelope = null;
    }
  }

  void applyPreset(RulesPreset which) {
    if (rulesAreLocked) return;
    switch (which) {
      case RulesPreset.official:
        draft = draft.withScoringFrom(HouseRules.official);
      case RulesPreset.kids:
        draft = draft.withScoringFrom(HouseRules.kids);
      case RulesPreset.ourHouse:
        draft = draft.withScoringFrom(ourHouse ?? HouseRules.ourHouse);
      case RulesPreset.custom:
        break;
    }
    if (onlineAsync) {
      draft = draft.copyWith(mode: PlayMode.friendAsync, humanCount: 2);
    }
    _persistDraft();
    _syncUnlockedMatch();
    notifyListeners();
  }

  bool get tuningNextGame => _shelfRulesReturn != null;

  void editDraft(HouseRules next) {
    if (rulesAreLocked && !tuningNextGame) return;
    var rules = next;
    if (onlineAsync) {
      rules = rules.copyWith(mode: PlayMode.friendAsync, humanCount: 2);
    }
    draft = rules;
    if (!rules.sameScoring(HouseRules.official) &&
        !rules.sameScoring(HouseRules.kids)) {
      ourHouse = rules;
      store.saveOurHouse(rules);
    } else if (ourHouse != null &&
        (ourHouse!.aiTemper != rules.aiTemper ||
            !ourHouse!.sameSeating(rules))) {
      ourHouse = ourHouse!.copyWith(
        aiTemper: rules.aiTemper,
        mode: rules.mode,
        humanCount: rules.humanCount,
        aiSeats: List<int>.from(rules.aiSeats),
      );
      store.saveOurHouse(ourHouse!);
    }
    store.saveAiTemper(rules.aiTemper);
    _persistDraft();
    if (!rulesAreLocked) _syncUnlockedMatch();
    _rememberGameRules(rules);
    notifyListeners();
  }

  void _rememberGameRules(HouseRules rules) {
    final id = rules.runTable
        ? 'run'
        : rules.scorecardOnly
        ? 'scorecard'
        : 'farkle';
    gameRules[id] = rules;
    store.saveGameRules(id, rules);
  }

  void tuneShelf(String id, HouseRules next) {
    draft = next.copyWith(
      runTable: id == 'run',
      scorecardOnly: id == 'scorecard',
    );
    gameRules[id] = draft;
    store.saveGameRules(id, draft);
    _persistDraft();
    notifyListeners();
  }

  HouseRules rulesForShelf(String id) {
    final saved = gameRules[id];
    if (saved != null) return saved;
    return HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: id == 'go-fish' ? 3 : 3,
      aiSeats: const [],
      runTable: id == 'run',
      scorecardOnly: id == 'scorecard',
    );
  }

  Future<void> dealMeIn() async {
    if (draft.runTable) {
      foreground = 'run';
      await _dealRun();
      return;
    }
    if (draft.scorecardOnly) {
      foreground = 'scorecard';
      await _dealScorecard();
      return;
    }
    // Continue and the tray resume a parked game. Start deals a fresh one,
    // even when an old Farkle is still saved.
    final shared = friendTable != null || draft.mode == PlayMode.friendAsync;
    if (!shared && match != null && !match!.isOver && match!.rulesLocked) {
      _match = null;
      envelope = null;
      await store.clearMatch();
    } else if (shared &&
        match != null &&
        !match!.isOver &&
        match!.rulesLocked) {
      foreground = 'farkle';
      surface = AppSurface.play;
      notifyListeners();
      return;
    }
    foreground = 'farkle';
    if (shared && airplaneMode) {
      onlineDegraded = true;
      notifyListeners();
      return;
    }
    if (shared) {
      draft = draft.copyWith(mode: PlayMode.friendAsync, humanCount: 2);
    }
    final dealt = FarkleMatch.newGame(draft);
    _match = dealt;
    _primeFeltTalk(dealt);
    await store.saveLastRules(draft);
    await store.saveAiTemper(draft.aiTemper);
    if (!draft.sameScoring(HouseRules.official) &&
        !draft.sameScoring(HouseRules.kids)) {
      ourHouse = draft;
      await store.saveOurHouse(draft);
    }
    final matchId = newMatchId();
    if (draft.mode == PlayMode.friendAsync) {
      onlineDegraded = false;
      _transport = _online;
      final owners = <String, String>{
        for (final p in dealt.players) p.id: p.id == 'p0' ? _hostDeviceId : '',
      };
      envelope = await _online.host(
        matchId: matchId,
        module: module,
        match: dealt,
        hostDeviceId: _hostDeviceId,
        seatOwners: owners,
        inviteCode: friendTable?.code,
      );
      await store.saveLastInvite(envelope!.inviteCode);
      _rememberHostedFriend();
      _listen(envelope!.matchId);
    } else {
      _transport = _offline;
      envelope = await _offline.host(
        matchId: matchId,
        module: module,
        match: dealt,
        hostDeviceId: deviceId,
        seatOwners: {for (final p in dealt.players) p.id: deviceId},
      );
    }
    await store.saveEnvelope(envelope!);
    await _rememberSittingNames();
    foreground = 'farkle';
    surface = AppSurface.play;
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    maybeStartCoach();
    _syncNeedle();
    notifyListeners();
  }

  Future<void> _dealScorecard() async {
    final n = draft.seatCount.clamp(
      HouseRules.minPassSeats,
      HouseRules.maxPassSeats,
    );
    draft = draft.copyWith(
      scorecardOnly: true,
      mode: PlayMode.passAndPlay,
      humanCount: n,
      aiSeats: const [],
    );
    scorecard = ScorecardMatch.newGame(draft);
    foreground = 'scorecard';
    await store.saveScorecard(scorecard!);
    await store.saveLastRules(draft);
    await _rememberSittingNames();
    surface = AppSurface.play;
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    coachOpen = false;
    _syncNeedle();
    notifyListeners();
  }

  Future<void> _dealRun() async {
    final n = draft.seatCount.clamp(2, 8);
    draft = draft.copyWith(runTable: true, scorecardOnly: false);
    final names = [for (var i = 0; i < n; i++) draft.playerNames[i]];
    if (profile.isComplete &&
        (names[0].isEmpty || names[0].toLowerCase() == 'you')) {
      names[0] = profile.name;
    }
    run = RunMatch.newGame(
      draftRunRules.copyWith(seatNames: names),
      aiSeats: draft.resolvedAiSeats,
    );
    foreground = 'run';
    await store.saveRun(run!);
    await store.saveLastRules(draft);
    await _rememberSittingNames();
    surface = AppSurface.play;
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    maybeStartCoach();
    _syncNeedle();
    notifyListeners();
    if (run!.actor.isAi && !run!.isOver) {
      await _runRunAi();
    }
  }

  /// Second seat at a friend-async table (harness or Firebase).
  Future<void> joinFriendMatch(String code, {String? displayName}) async {
    if (airplaneMode) {
      onlineDegraded = true;
      notifyListeners();
      return;
    }
    onlineDegraded = false;
    final joined = await _online.join(
      matchId: code,
      deviceId: deviceId,
      seatId: 'p1',
      displayName: displayName ?? (profile.isComplete ? profile.name : null),
      module: module,
    );
    _transport = _online;
    envelope = joined;
    _match = module.decode(envelope!.state);
    await store.saveEnvelope(envelope!);
    await store.saveLastInvite(envelope!.inviteCode);
    _rememberJoinedFriend();
    _listen(envelope!.matchId);
    surface = AppSurface.play;
    notifyListeners();
  }

  void resumeGame(String gameId) {
    foreground = gameId;
    resumeMatch();
  }

  void resumeMatch() {
    if (match == null && scorecard == null && run == null && fish == null) {
      return;
    }
    foreground ??= switch ((
      fish != null && !fish!.over,
      run != null && !run!.isOver,
      scorecard != null,
      match != null,
    )) {
      (true, _, _, _) => 'go-fish',
      (_, true, _, _) => 'run',
      (_, _, true, _) => 'scorecard',
      (_, _, _, true) => 'farkle',
      _ => foreground,
    };
    surface = AppSurface.play;
    _syncNeedle();
    notifyListeners();
    if (match != null && match!.actor.isAi) _runAi();
    if (run != null && run!.actor.isAi && !run!.isOver) _runRunAi();
    if (fish != null && !fish!.actorSeat.isHuman && !fish!.over) {
      _runFishAi();
    }
  }

  void putTheTrayDown() {
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    coachOpen = false;
    leavingConfirm = false;
    surface = AppSurface.room;
    notifyListeners();
  }

  /// Dealt and already in motion — leaving would abandon the match.
  bool get matchInProgress {
    final pond = fish;
    if (pond != null && !pond.over) return true;
    final board = run;
    if (board != null && !board.isOver) return true;
    final card = scorecard;
    if (card != null && !card.isOver && card.rulesLocked) return true;
    final m = match;
    if (m == null || m.isOver) return false;
    if (m.rulesLocked) return true;
    if (m.pendingTurnTotal > 0) return true;
    if (m.players.any((p) => p.score > 0)) return true;
    return m.phase == TurnPhase.farkled ||
        m.phase == TurnPhase.handingOff ||
        m.phase == TurnPhase.mustBank ||
        m.phase == TurnPhase.selecting;
  }

  /// Next chair the phone should go to (handoff) or the seat after a Farkle.
  FarklePlayer? get handoffSeat {
    final m = match;
    if (m == null || m.players.isEmpty) return null;
    if (m.phase == TurnPhase.handingOff) return m.actor;
    final next = m.players[(m.currentPlayer + 1) % m.players.length];
    return next;
  }

  /// Large control copy: "Hand to Blair" / "Lamp's turn".
  String get handoffPrompt {
    final seat = handoffSeat;
    if (seat == null) return 'Next turn';
    if (seat.isAi) return "Lamp's turn";
    return 'Hand to ${labelFor(seat)}';
  }

  /// BACK closes a pad. LEAVE on play confirms if the match is live.
  void goBack() {
    if (leavingConfirm) {
      cancelLeave();
      return;
    }
    if (helpOpen) {
      hideHelp();
      return;
    }
    if (coachOpen) {
      skipCoach();
      return;
    }
    if (scorePadOpen) {
      hideScorePad();
      return;
    }
    if (talkPadOpen) {
      hideTalkPad();
      return;
    }
    switch (surface) {
      case AppSurface.play:
        askToLeaveTable();
      case AppSurface.rules:
        if (_shelfRulesReturn != null) {
          final back = _shelfRulesReturn!;
          _shelfRulesReturn = null;
          surface = back;
          notifyListeners();
        } else if (_rulesFromSetup) {
          _rulesFromSetup = false;
          surface = AppSurface.setup;
          setupStep = SetupStep.names;
          notifyListeners();
        } else if (match != null && !match!.isOver && rulesAreLocked) {
          resumeMatch();
        } else if (scorecard != null && !scorecard!.isOver) {
          surface = AppSurface.play;
          notifyListeners();
        } else if (run != null && !run!.isOver) {
          surface = AppSurface.play;
          notifyListeners();
        } else if (fish != null && !fish!.over) {
          surface = AppSurface.play;
          notifyListeners();
        } else {
          putTheTrayDown();
        }
      case AppSurface.setup:
        if (setupStep == SetupStep.names) {
          backToCount();
        } else {
          putTheTrayDown();
        }
      case AppSurface.friends:
        backToRoom();
      case AppSurface.profile:
        cancelProfile();
      case AppSurface.hall:
        surface = _afterHall == AppSurface.hall ? AppSurface.room : _afterHall;
        notifyListeners();
      case AppSurface.room:
      case AppSurface.title:
        break;
    }
  }

  void askToLeaveTable() {
    scorePadOpen = false;
    talkPadOpen = false;
    final m = match;
    final card = scorecard;
    final board = run;
    final pond = fish;
    if (m == null && card == null && board == null && pond == null) {
      surface = AppSurface.room;
      notifyListeners();
      return;
    }
    if ((m == null || m.isOver) &&
        (card == null || card.isOver) &&
        (board == null || board.isOver) &&
        (pond == null || pond.over)) {
      clearTable();
      return;
    }
    leavingConfirm = true;
    notifyListeners();
  }

  void cancelLeave() {
    leavingConfirm = false;
    notifyListeners();
  }

  Future<void> confirmLeave() async {
    leavingConfirm = false;
    await abandonCurrentGame();
  }

  bool newGameConfirm = false;

  bool get _aiHoldsTheTable {
    if (aiBusy) return true;
    final pond = fish;
    if (foreground == 'go-fish' && pond != null && !pond.actorSeat.isHuman) {
      return true;
    }
    final board = run;
    if (foreground == 'run' && board != null && board.actor.isAi) return true;
    final m = match;
    if ((foreground == null || foreground == 'farkle') &&
        m != null &&
        m.actor.isAi) {
      return true;
    }
    return false;
  }

  void askNewGame() {
    if (_aiHoldsTheTable) return;
    leavingConfirm = false;
    newGameConfirm = true;
    notifyListeners();
  }

  void keepPlaying() {
    newGameConfirm = false;
    notifyListeners();
  }

  Future<void> restartSameGame() async {
    newGameConfirm = false;
    final game = foreground ?? 'farkle';
    final rules = draft;
    final pond = fish;
    final fishNames = pond == null
        ? const <String>[]
        : [for (final seat in pond.seats) seat.name];
    final fishHumans = pond == null
        ? const <bool>[]
        : [for (final seat in pond.seats) seat.isHuman];
    await _clearForegroundGame();
    draft = rules;
    if (game == 'go-fish') {
      await _dealFish(names: fishNames, humans: fishHumans);
      return;
    }
    draft = rules.copyWith(
      scorecardOnly: game == 'scorecard',
      runTable: game == 'run',
    );
    await dealMeIn();
  }

  Future<void> backToSetupFromNewGame() async {
    newGameConfirm = false;
    final game = foreground ?? 'farkle';
    await _clearForegroundGame();
    draft = draft.copyWith(
      scorecardOnly: game == 'scorecard',
      runTable: game == 'run',
    );
    setupStep = SetupStep.names;
    surface = AppSurface.setup;
    notifyListeners();
  }

  Future<void> abandonCurrentGame() async {
    await _clearForegroundGame();
    surface = AppSurface.room;
    notifyListeners();
  }

  Future<void> _clearForegroundGame() async {
    final game = foreground;
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    coachOpen = false;
    leavingConfirm = false;
    newGameConfirm = false;
    if (game == 'go-fish' || (game == null && fish != null)) {
      fish = null;
      await store.clearFish();
    } else if (game == 'run' || (game == null && run != null)) {
      run = null;
      await store.clearRun();
    } else if (game == 'scorecard' || (game == null && scorecard != null)) {
      scorecard = null;
      await store.clearScorecard();
    } else {
      _match = null;
      envelope = null;
      await store.clearMatch();
    }
  }

  void openScorePad() {
    if (match == null) return;
    talkPadOpen = false;
    helpOpen = false;
    scorePadOpen = true;
    notifyListeners();
  }

  void hideScorePad() {
    scorePadOpen = false;
    notifyListeners();
  }

  bool get tableTalkEnabled {
    final m = match;
    if (m == null) return false;
    return m.rules.mode == PlayMode.friendAsync || isOnlineMatch;
  }

  TableTalk get tableTalk => envelope?.talk ?? const TableTalk();

  String? get feltTalkLine {
    if (!tableTalkEnabled) return null;
    return tableTalk.feltLine(localSeatId, _nameForSeat);
  }

  /// Friends line if they said something; otherwise the table's own remark.
  String? get railTalkLine => feltTalkLine ?? feltNote;

  /// End-of-night or mid-leave note. Local only. Null on Run / empty table.
  String? get nightNote {
    if (run != null || fish != null) return null;
    final m = match;
    if (m == null) return null;
    if (m.isOver) return NightTalk.recap(m, labelFor);
    return NightTalk.midLeave(m, labelFor);
  }

  String? get emptyChairSeatId {
    final env = envelope;
    if (env == null) return null;
    for (final entry in env.seatOwners.entries) {
      if (entry.key != localSeatId && entry.value.isEmpty) return entry.key;
    }
    return null;
  }

  bool get canLeaveChairNote =>
      tableTalkEnabled && emptyChairSeatId != null && !matchOver;

  bool get matchOver => match?.isOver ?? true;

  bool get canReactAtTable {
    if (!tableTalkEnabled || matchOver) return false;
    if (isLocalTurn) return true;
    return envelope?.lastAuthorSeatId == localSeatId;
  }

  bool get canPostTableTalk => canReactAtTable || canLeaveChairNote;

  TableTalkBeat? get chairNoteWaiting => tableTalk.chairNoteFor(localSeatId);

  void openTalkPad() {
    if (!tableTalkEnabled) return;
    scorePadOpen = false;
    helpOpen = false;
    talkPadOpen = true;
    notifyListeners();
  }

  void hideTalkPad() {
    talkPadOpen = false;
    notifyListeners();
  }

  Future<void> postTableTalk({
    required String text,
    bool chair = false,
    TableTalkKind? kind,
  }) async {
    final env = envelope;
    final transport = _transport;
    if (env == null || transport == null) return;
    if (chair && !canLeaveChairNote) return;
    if (!chair && !canReactAtTable) return;
    final cleaned = TableTalk.sanitize(text);
    if (cleaned.isEmpty) return;
    final beat = TableTalkBeat(
      id: '',
      fromSeatId: localSeatId,
      text: cleaned,
      kind:
          kind ??
          (chair
              ? TableTalkKind.chair
              : (TableTalk.canned.contains(cleaned)
                    ? TableTalkKind.reaction
                    : TableTalkKind.note)),
      at: DateTime.now().toUtc(),
      forSeatId: chair ? emptyChairSeatId : null,
    );
    try {
      final next = await transport.patchTalk(
        matchId: env.matchId,
        authorSeatId: localSeatId,
        authorDeviceId: deviceId,
        beat: beat,
      );
      _adopt(next);
      talkPadOpen = false;
      await _persistEnvelope();
      notifyListeners();
    } on TransportOffline {
      onlineDegraded = true;
      notifyListeners();
    } on NotYourSeat {
      return;
    } on IllegalCommand {
      return;
    } on FirebaseNotConfigured {
      onlineDegraded = true;
      notifyListeners();
    }
  }

  String _nameForSeat(String seatId) {
    final m = match;
    if (m != null) {
      for (final p in m.players) {
        if (p.id == seatId) return labelFor(p);
      }
    }
    return seatId;
  }

  /// Race from the human who should care — you in solo, the local chair online,
  /// the person holding the phone in pass-and-play.
  FarklePlayer? get scoreFocus {
    final m = match;
    if (m == null || m.players.isEmpty) return null;
    if (isOnlineMatch) {
      for (final p in m.players) {
        if (p.id == localSeatId) return p;
      }
    }
    if (!m.actor.isAi) return m.actor;
    for (final p in m.players) {
      if (!p.isAi) return p;
    }
    return m.actor;
  }

  String get raceLine {
    final m = match;
    final from = scoreFocus;
    if (m == null || from == null) return '';
    return ScoreCopy.raceLine(m, from, labelFor);
  }

  String get standingsLine {
    final m = match;
    if (m == null) return '';
    return ScoreCopy.standingsLine(m, labelFor);
  }

  String get playToLine {
    final m = match;
    if (m == null) return '';
    return ScoreCopy.playToLine(m);
  }

  Future<void> clearTable() async {
    final id = envelope?.matchId;
    if (id != null) {
      await _watchSub?.cancel();
      _watchSub = null;
      try {
        await _transport?.abandon(id);
      } on FirebaseNotConfigured {
        // Local copy still clears.
      } on TransportOffline {
        // Keep the remote document; drop the local one.
      }
    }
    _match = null;
    _primeFeltTalk(null);
    envelope = null;
    scorecard = null;
    run = null;
    fish = null;
    scorePadOpen = false;
    talkPadOpen = false;
    helpOpen = false;
    coachOpen = false;
    leavingConfirm = false;
    _transport = _offline;
    await store.clearMatch();
    await store.clearScorecard();
    await store.clearRun();
    await store.clearFish();
    if (friendTable != null) {
      friendTable!.matchJson = null;
      friendTable!.revision++;
      await store.saveFriendTable(friendTable!);
    }
    surface = AppSurface.room;
    notifyListeners();
  }

  Future<void> roll() async {
    final m = match;
    if (m == null || m.actor.isAi || aiBusy) return;
    if (!canActNow) return;
    if (!m.canRoll && m.phase != TurnPhase.awaitingRoll) return;
    final before = TalkSnap.of(m);
    final faces = m.takeRollFaces();
    final applied = await _submit(FarkleCommand.roll(faces));
    if (!applied) return;
    TableAudio.instance.cue(TableSfx.pour, heat: tableHeat);
    await _playToss();
    _speakNight(before, match);
    final live = match;
    if (live != null && live.sixDieFarkle) {
      TableAudio.instance.cue(TableSfx.sixDie, heat: TableHeat.late);
    } else if (live != null && live.phase == TurnPhase.farkled) {
      TableAudio.instance.cue(
        TableSfx.farkle,
        heat: tableHeat,
        weight: live.actor.consecutiveFarkles,
      );
    } else if (live != null &&
        live.phase == TurnPhase.awaitingRoll &&
        live.turnScore > 0 &&
        live.dice.every((d) => !d.locked && d.face == null)) {
      TableAudio.instance.cue(TableSfx.hotDice, heat: tableHeat);
    } else {
      TableAudio.instance.cue(TableSfx.settle, heat: tableHeat);
    }
    await _afterHuman();
  }

  Future<void> toggleDie(int id) async {
    final m = match;
    if (m == null || m.actor.isAi || aiBusy) return;
    if (!canActNow) return;
    await _submit(FarkleCommand.toggleDie(id));
    TableAudio.instance.cue(TableSfx.hold, heat: tableHeat);
    await _persistEnvelope();
    notifyListeners();
  }

  Future<void> bank() async {
    final m = match;
    if (m == null || m.actor.isAi || aiBusy) return;
    if (!canActNow) return;
    if (!m.canBank) return;
    final before = TalkSnap.of(m);
    final applied = await _submit(FarkleCommand.bank());
    if (!applied) return;
    TableAudio.instance.cue(TableSfx.bank, heat: tableHeat);
    _speakNight(before, match);
    if (match?.isOver ?? false) {
      TableAudio.instance.cue(TableSfx.win, heat: TableHeat.late);
    } else if (match?.phase == TurnPhase.handingOff) {
      TableAudio.instance.cue(TableSfx.handoff, heat: tableHeat);
    }
    await _afterHuman();
  }

  bool _aiFarkleHeard = false;

  /// Sting on the curtain. Safe to call twice — one cue per miss.
  void hearAiFarkle() {
    final m = match;
    if (m == null || m.phase != TurnPhase.farkled || !m.actor.isAi) return;
    if (_aiFarkleHeard) return;
    _aiFarkleHeard = true;
    _cueAiFarkle(m);
  }

  /// Human or Lamp miss. Lamp stays on the Farkle beat until a person taps.
  Future<void> acknowledgeFarkle() async {
    final m = match;
    if (m == null || m.phase != TurnPhase.farkled) return;
    final aiMiss = m.actor.isAi;
    if (!aiMiss && !canActNow) return;
    _aiFarkleHeard = false;
    final applied = await _submit(FarkleCommand.acknowledgeFarkle());
    if (!applied) return;
    // Combined beat already named the next chair — do not stack a second Hand to.
    if (aiMiss && match?.phase == TurnPhase.handingOff) {
      await _submit(FarkleCommand.acknowledgeHandoff());
    }
    await _afterHuman();
  }

  /// Live AI seat only. Engine [FarkleAi.finishSeat] still auto-clears Farkles in tests.
  @visibleForTesting
  Future<void> driveAiSeat() => _runAi();

  /// Live Go Fish AI seat. Tests use this to start Lamp without a shelf deal.
  @visibleForTesting
  Future<void> driveFishAi() => _runFishAi();

  Future<void> acknowledgeHandoff() async {
    final pond = fish;
    if (pond != null) {
      if (!pond.handingOff) return;
      pond.handToNext();
      await store.saveFish(pond);
      notifyListeners();
      if (!pond.actorSeat.isHuman && !pond.over) {
        await _runFishAi();
      }
      return;
    }
    final board = run;
    if (board != null) {
      if (!board.acknowledgeHandoff()) return;
      TableAudio.instance.cue(TableSfx.handoff, heat: tableHeat);
      await store.saveRun(board);
      notifyListeners();
      if (board.actor.isAi && !board.isOver) {
        await _runRunAi();
      }
      return;
    }
    final m = match;
    if (m == null) return;
    final applied = await _submit(FarkleCommand.acknowledgeHandoff());
    if (!applied) return;
    TableAudio.instance.cue(TableSfx.handoff, heat: tableHeat);
    await _persistEnvelope();
    notifyListeners();
  }

  Future<void> playRunCard(RunCard card, BoardCoord at) async {
    final board = run;
    if (board == null || board.isOver || aiBusy) return;
    if (board.phase != RunPhase.play || board.actor.isAi) return;
    final runsBefore = board.runs.length;
    if (!board.playCard(card, at)) return;
    _cueRunPlay(board, card: card, runsBefore: runsBefore);
    await store.saveRun(board);
    notifyListeners();
    if (!board.isOver && board.actor.isAi && board.phase == RunPhase.play) {
      await _runRunAi();
    }
  }

  Future<void> exchangeRunDead(RunCard card) async {
    final board = run;
    if (board == null || board.isOver || aiBusy) return;
    if (board.actor.isAi) return;
    if (!board.exchangeDead(card)) return;
    TableAudio.instance.cue(TableSfx.deadTrade, heat: tableHeat);
    await store.saveRun(board);
    notifyListeners();
  }

  void _cueRunPlay(
    RunMatch board, {
    required RunCard card,
    required int runsBefore,
  }) {
    _cueRunOutcome(board, runsBefore: runsBefore, removed: card.isOneEyed);
  }

  void _cueRunAi(RunMatch board, RunAiAct act, int runsBefore) {
    switch (act) {
      case RunAiAct.placed:
        _cueRunOutcome(board, runsBefore: runsBefore, removed: false);
      case RunAiAct.removed:
        _cueRunOutcome(board, runsBefore: runsBefore, removed: true);
      case RunAiAct.exchanged:
        TableAudio.instance.cue(TableSfx.deadTrade, heat: tableHeat);
      case RunAiAct.handed:
        TableAudio.instance.cue(TableSfx.handoff, heat: tableHeat);
      case RunAiAct.passed:
      case RunAiAct.none:
        break;
    }
  }

  void _cueRunOutcome(
    RunMatch board, {
    required int runsBefore,
    required bool removed,
  }) {
    final heat = tableHeat;
    if (board.isOver) {
      TableAudio.instance.cue(TableSfx.win, heat: TableHeat.late);
      return;
    }
    if (board.runs.length > runsBefore) {
      TableAudio.instance.cue(TableSfx.runLock, heat: heat);
      return;
    }
    if (removed) {
      TableAudio.instance.cue(TableSfx.chipLift, heat: heat);
      return;
    }
    TableAudio.instance.cue(TableSfx.cardPlay, heat: heat);
    TableAudio.instance.layer(TableSfx.chipPlace, heat: heat);
  }

  String get fishHandoffName {
    final pond = fish;
    if (pond == null) return 'Next';
    final i = pond.pendingHandTo ?? pond.actor;
    final name = pond.seats[i].name;
    if (profile.isComplete && (name.toLowerCase() == 'you' || i == 0)) {
      return profile.name;
    }
    return name;
  }

  String get runHandoffName {
    final board = run;
    if (board == null) return 'Next';
    final name = board.actor.name;
    if (profile.isComplete &&
        (name.toLowerCase() == 'you' || board.actor.id == 'p0')) {
      return profile.name;
    }
    return name;
  }

  String _scorecardMatchId(ScorecardMatch card) =>
      'scorecard-${card.players.map((p) => '${p.id}:${p.score}').join('-')}';

  Future<void> _retractScorecardIfRecorded(ScorecardMatch card) async {
    final id = _scorecardMatchId(card);
    final winners = card.winnerIds.isEmpty && card.winnerId != null
        ? [card.winnerId!]
        : card.winnerIds;
    career.retractMatch(
      players: card.players,
      winnerIds: winners,
      youName: youLabel,
      roster: roster,
      matchId: id,
    );
    ledger.results.removeWhere((r) => r.matchId == id);
    await store.saveRoster(roster);
    await store.saveCareer(career);
    await store.saveLedger(ledger);
  }

  /// Rename a chair on the open pad. A typed name wins over the profile and
  /// over a roster chip. The roster remembers the new spelling.
  Future<void> renameScorecardSeat(int index, String name) async {
    final card = scorecard;
    if (card == null) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    card.renameSeat(index, trimmed);
    draft = draft.withSeatName(index, trimmed);
    _persistDraft();
    roster.remember(trimmed);
    await store.saveRoster(roster);
    await store.saveScorecard(card);
    notifyListeners();
  }

  Future<void> undoScorecard() async {
    final card = scorecard;
    if (card == null || !card.canUndo) return;
    final wasOver = card.isOver;
    final finished = wasOver ? ScorecardMatch.fromJson(card.toJson()) : null;
    if (!card.undo()) return;
    if (finished != null) await _retractScorecardIfRecorded(finished);
    await store.saveScorecard(card);
    notifyListeners();
  }

  Future<void> editScorecardTurn(int index, int points) async {
    final card = scorecard;
    if (card == null) return;
    final wasOver = card.isOver;
    final finished = wasOver ? ScorecardMatch.fromJson(card.toJson()) : null;
    if (!card.editTurn(index, points)) return;
    if (finished != null) await _retractScorecardIfRecorded(finished);
    await store.saveScorecard(card);
    await _recordScorecardIfNeeded();
    notifyListeners();
  }

  Future<void> deleteScorecardTurn(int index) async {
    final card = scorecard;
    if (card == null) return;
    final wasOver = card.isOver;
    final finished = wasOver ? ScorecardMatch.fromJson(card.toJson()) : null;
    if (!card.deleteTurn(index)) return;
    if (finished != null) await _retractScorecardIfRecorded(finished);
    await store.saveScorecard(card);
    await _recordScorecardIfNeeded();
    notifyListeners();
  }

  Future<void> postScorecard(int points) async {
    final card = scorecard;
    if (card == null || card.isOver) return;
    if (!card.addScore(points)) return;
    TableAudio.instance.cue(TableSfx.bank, heat: tableHeat);
    if (card.isOver) {
      TableAudio.instance.cue(TableSfx.win, heat: TableHeat.late);
    }
    await store.saveScorecard(card);
    await _recordScorecardIfNeeded();
    TableAudio.instance.setHeat(tableHeat);
    notifyListeners();
  }

  Future<void> skipScorecardSeat({bool sixDie = false}) async {
    final card = scorecard;
    if (card == null || card.isOver) return;
    final streak = card.actor.farklesThisGame + 1;
    if (!card.skipTurn(sixDie: sixDie)) return;
    if (sixDie) {
      TableAudio.instance.cue(TableSfx.sixDie, heat: TableHeat.late);
    } else {
      TableAudio.instance.cue(TableSfx.farkle, heat: tableHeat, weight: streak);
    }
    if (card.isOver) {
      TableAudio.instance.cue(TableSfx.win, heat: TableHeat.late);
    }
    await store.saveScorecard(card);
    await _recordScorecardIfNeeded();
    TableAudio.instance.setHeat(tableHeat);
    notifyListeners();
  }

  Future<void> _recordScorecardIfNeeded() async {
    final card = scorecard;
    if (card == null || !card.isOver) return;
    final id = _scorecardMatchId(card);
    await _foldCareer(
      players: card.players,
      winnerIds: card.winnerIds.isEmpty && card.winnerId != null
          ? [card.winnerId!]
          : card.winnerIds,
      scorecard: true,
      matchId: id,
    );
    if (ledger.results.any((r) => r.matchId == id)) return;
    final fake = FarkleMatch(
      rules: card.rules,
      players: card.players,
      scoring: FarkleScoring(card.rules),
      currentPlayer: card.currentPlayer,
      phase: card.phase,
      winnerId: card.winnerId,
      winnerIds: card.winnerIds,
    );
    ledger.add(PadResult.fromMatch(fake, youName: youLabel, matchId: id));
    await store.saveLedger(ledger);
  }

  void cycleAlbum() {
    albumIndex = (albumIndex + 1) % RecordAlbum.catalog.length;
    store.saveAlbumIndex(albumIndex);
    if (!needleOff) _syncNeedle();
    notifyListeners();
  }

  void toggleNeedle() => toggleSpeaker();

  void toggleSpeaker() {
    if (soundOn) {
      sfxOn = false;
      musicOn = false;
      voiceOn = false;
    } else {
      sfxOn = true;
      musicOn = true;
      voiceOn = true;
    }
    _applySound();
  }

  void setSfx(bool on) {
    sfxOn = on;
    _applySound();
  }

  void setMusic(bool on) {
    musicOn = on;
    _applySound();
  }

  void setVoice(bool on) {
    voiceOn = on;
    _applySound();
  }

  void setReduceMotion(bool on) {
    reduceMotion = on;
    store.saveReduceMotion(on);
    TableMotion.reduce = on;
    notifyListeners();
  }

  void setAnimPercent(int percent) {
    animPercent = percent.clamp(70, 140);
    store.saveAnimPercent(animPercent);
    TableMotion.speed = animPercent / 100;
    notifyListeners();
  }

  void setVolumePercent(int percent) {
    volumePercent = percent.clamp(40, 100);
    store.saveVolumePercent(volumePercent);
    TableAudio.instance.setGain(volumePercent / 100);
    notifyListeners();
  }

  void _applySound() {
    needleOff = !musicOn;
    store.saveNeedleOff(needleOff);
    store.saveSfxOn(sfxOn);
    store.saveMusicOn(musicOn);
    store.saveVoiceOn(voiceOn);
    TableAudio.instance.muted = !musicOn;
    TableAudio.instance.sfxMuted = !sfxOn;
    TableAudio.instance.voiceMuted = !voiceOn;
    TableAudio.instance.hushed = audioHushed;
    TableMotion.reduce = reduceMotion;
    TableMotion.speed = animPercent / 100;
    TableAudio.instance.setGain(volumePercent / 100);
    TableAudio.instance.setNeedle(off: !musicOn, album: albumIndex);
    unawaited(TableAudio.instance.warm());
    notifyListeners();
  }

  void toggleHush() {
    audioHushed = !audioHushed;
    store.saveAudioHushed(audioHushed);
    TableAudio.instance.hushed = audioHushed;
    if (!needleOff) _syncNeedle();
    notifyListeners();
  }

  void _syncNeedle() {
    _applySound();
  }

  TableHeat get tableHeat {
    if (run != null) return TableAudio.heatOfRun(run);
    final m = _match;
    if (m != null) return TableAudio.heatOf(m);
    final card = scorecard;
    if (card == null) return TableHeat.mid;
    var lead = 0;
    for (final p in card.players) {
      if (p.score > lead) lead = p.score;
    }
    return TableAudio.heatFromProgress(
      lead,
      card.rules.playTo,
      late: card.inFinalRound || card.isOver,
    );
  }

  void toggleLamp() {
    lampDim = !lampDim;
    store.saveLampDim(lampDim);
    notifyListeners();
  }

  void showStub(String id) {
    stubSheet = id;
    notifyListeners();
  }

  /// Kids drawer tease — a living-room slip, not a grayed-out lock.
  void teaseKids([String? gameId]) {
    stubSheet = (gameId == null || gameId.isEmpty) ? 'kids' : 'kids-$gameId';
    notifyListeners();
  }

  void hideStub() {
    stubSheet = null;
    notifyListeners();
  }

  /// Help plaque — rail or play crown. Never over a pour or a chip in flight.
  void openHelp() {
    if (diceInFlight || chipInFlight) return;
    stubSheet = null;
    scorePadOpen = false;
    talkPadOpen = false;
    leavingConfirm = false;
    helpOpen = true;
    notifyListeners();
  }

  void hideHelp() {
    helpOpen = false;
    notifyListeners();
  }

  /// No chip-drop flight yet — keep the same gate Farkle uses for the pour.
  bool get chipInFlight => false;

  /// Live chips, or the tray is already set for a Run night.
  bool get runNight => run != null || draft.runTable;

  bool get coachVisible {
    if (!coachOpen || helpOpen || scorePadOpen || talkPadOpen) return false;
    if (leavingConfirm || diceInFlight || chipInFlight) return false;
    if (run != null && run!.phase == RunPhase.handingOff) return false;
    if (fish != null && fish!.handingOff) return false;
    return true;
  }

  bool get _runCoachTable => run != null;

  bool get _fishCoachTable => fish != null;

  int get coachLastBeat => _fishCoachTable
      ? 1
      : _runCoachTable
      ? 4
      : 3;

  /// First deal / first sit at a live pad, once, until they skip forever.
  /// Run, Farkle, and Go Fish remember "don't show again" separately.
  void maybeStartCoach() {
    if (coachOpen) return;
    if (_fishCoachTable) {
      if (fishCoachSeen) return;
    } else if (_runCoachTable) {
      if (runCoachSeen) return;
    } else if (coachSeen) {
      return;
    }
    coachOpen = true;
    coachBeat = 0;
  }

  /// Re-open from Help, even after "Don't show again."
  void startCoach() {
    helpOpen = false;
    scorePadOpen = false;
    talkPadOpen = false;
    leavingConfirm = false;
    coachOpen = true;
    coachBeat = 0;
    notifyListeners();
  }

  void skipCoach() {
    coachOpen = false;
    notifyListeners();
  }

  Future<void> dismissCoachForever() async {
    coachOpen = false;
    if (_fishCoachTable) {
      fishCoachSeen = true;
      await store.saveFishCoachSeen(true);
    } else if (_runCoachTable) {
      runCoachSeen = true;
      await store.saveRunCoachSeen(true);
    } else {
      coachSeen = true;
      await store.saveCoachSeen(true);
    }
    notifyListeners();
  }

  Future<void> coachNext() async {
    if (coachBeat >= coachLastBeat) {
      await dismissCoachForever();
      return;
    }
    coachBeat++;
    notifyListeners();
  }

  Future<bool> _submit(Map<String, Object?> command) async {
    final m = _match;
    final env = envelope;
    final transport = _transport;
    if (m == null || env == null || transport == null) return false;
    final author = isOnlineMatch ? localSeatId : m.actor.id;
    try {
      final next = await transport.submit(
        matchId: env.matchId,
        authorSeatId: author,
        authorDeviceId: deviceId,
        command: command,
        module: module,
        expectedRevision: env.revision,
      );
      _adopt(next);
      return true;
    } on TransportOffline {
      onlineDegraded = true;
      notifyListeners();
      return false;
    } on NotYourTurn {
      return false;
    } on NotYourSeat {
      return false;
    } on IllegalCommand {
      return false;
    } on RevisionConflict {
      return false;
    } on FirebaseNotConfigured {
      onlineDegraded = true;
      notifyListeners();
      return false;
    }
  }

  void _adopt(MatchEnvelope next) {
    envelope = next;
    if (_transport is OfflineTransport) {
      final live = _offline.liveMatch;
      if (live is FarkleMatch) {
        _match = live;
        _syncFriendDoc();
        return;
      }
    }
    _match = module.decode(next.state, rng: _match?.rng);
    _syncFriendDoc();
  }

  Future<void> _persistEnvelope() async {
    final env = envelope;
    if (env != null) {
      await store.saveEnvelope(env);
      _syncFriendDoc();
      await _recordFinishIfNeeded();
      return;
    }
    final m = _match;
    if (m != null) await store.saveMatch(m);
    await _recordFinishIfNeeded();
  }

  String get youLabel => profile.isComplete ? profile.name : 'You';

  int get youWins => ledger.winsFor(youLabel);

  int get youHighScore => ledger.highScoreFor(youLabel);

  List<PadResult> get recentPads => ledger.recent;

  Future<void> _recordFinishIfNeeded() async {
    final m = _match;
    if (m == null || !m.isOver) return;
    var id = envelope?.matchId ?? '';
    if (id.isEmpty) {
      id = 'dice-${m.players.map((p) => '${p.id}:${p.score}').join('-')}';
    }
    await _foldCareer(
      players: m.players,
      winnerIds: m.winnerIds.isEmpty && m.winnerId != null
          ? [m.winnerId!]
          : m.winnerIds,
      scorecard: false,
      matchId: id,
    );
    if (ledger.results.any((r) => r.matchId == id)) return;
    ledger.add(PadResult.fromMatch(m, youName: youLabel, matchId: id));
    await store.saveLedger(ledger);
  }

  Future<void> _foldCareer({
    required List<FarklePlayer> players,
    required List<String> winnerIds,
    required bool scorecard,
    required String matchId,
  }) async {
    if (career.alreadyRecorded(matchId)) return;
    career.foldMatch(
      players: players,
      winnerIds: winnerIds,
      scorecard: scorecard,
      youName: youLabel,
      roster: roster,
      matchId: matchId,
    );
    await store.saveRoster(roster);
    await store.saveCareer(career);
  }

  Future<void> _rememberSittingNames() async {
    for (var i = 0; i < draft.seatCount; i++) {
      if (draft.seatIsAi(i)) {
        roster.remember('Lamp');
        continue;
      }
      var name = draft.playerNames[i].trim();
      if (i == 0 &&
          (name.isEmpty || name.toLowerCase() == 'you') &&
          profile.isComplete) {
        name = profile.name;
      }
      if (name.isNotEmpty) roster.remember(name);
    }
    await store.saveRoster(roster);
  }

  /// Tap a remembered name onto the next chair that has not been typed.
  void fillNextSeatFromRoster(String name) {
    final sitting = [for (final n in draft.playerNames) n.trim().toLowerCase()];
    if (sitting.contains(name.trim().toLowerCase())) return;
    for (var i = 0; i < draft.seatCount; i++) {
      if (draft.seatIsAi(i)) continue;
      final custom = i < draft.seatNames.length
          ? draft.seatNames[i].trim()
          : '';
      if (custom.isEmpty) {
        setSeatName(i, name);
        return;
      }
    }
  }

  void assignRosterToSeat(int seat, String name) {
    setSeatName(seat, name);
  }

  void openHall() {
    helpOpen = false;
    coachOpen = false;
    stubSheet = null;
    scorePadOpen = false;
    talkPadOpen = false;
    leavingConfirm = false;
    _afterHall = surface == AppSurface.hall ? AppSurface.room : surface;
    surface = AppSurface.hall;
    notifyListeners();
  }

  Future<void> _afterHuman() async {
    final m = match;
    if (m == null) return;
    if (isOnlineMatch && m.phase == TurnPhase.handingOff) {
      await _submit(FarkleCommand.acknowledgeHandoff());
    }
    await _persistEnvelope();
    TableAudio.instance.setHeat(tableHeat);
    notifyListeners();
    if (m.isOver) return;
    if (m.actor.isAi && m.phase != TurnPhase.handingOff) {
      await _runAi();
    }
  }

  Future<void> _runRunAi() async {
    final board = run;
    if (board == null || !board.actor.isAi || board.isOver || aiBusy) return;
    aiBusy = true;
    notifyListeners();
    try {
      var guard = 0;
      while (board.actor.isAi &&
          !board.isOver &&
          board.phase != RunPhase.handingOff &&
          guard < 80) {
        guard++;
        if (thinkPause > Duration.zero) {
          await Future<void>.delayed(thinkPause);
        }
        final runsBefore = board.runs.length;
        final act = runAi.step(board);
        if (act == RunAiAct.none) {
          runAi.finishSeat(board);
          break;
        }
        _cueRunAi(board, act, runsBefore);
        await store.saveRun(board);
        notifyListeners();
      }
      if (board.actor.isAi &&
          !board.isOver &&
          board.phase != RunPhase.handingOff) {
        runAi.finishSeat(board, maxSteps: 40);
      }
    } finally {
      aiBusy = false;
      if (run != null) await store.saveRun(run!);
      notifyListeners();
    }
  }

  Future<void> _runAi() async {
    final m = match;
    if (m == null || !m.actor.isAi || m.isOver || aiBusy) return;
    if (m.phase == TurnPhase.farkled || m.phase == TurnPhase.handingOff) {
      return;
    }
    aiBusy = true;
    notifyListeners();
    final before = TalkSnap.of(m);
    try {
      var guard = 0;
      while (m.actor.isAi &&
          !m.isOver &&
          m.phase != TurnPhase.handingOff &&
          m.phase != TurnPhase.farkled &&
          guard < 400) {
        guard++;
        if (thinkPause > Duration.zero) {
          await Future<void>.delayed(thinkPause);
        }
        final act = ai.step(m);
        if (act == AiAct.rolled) {
          await _playToss();
          if (m.phase == TurnPhase.farkled) {
            _cueAiFarkle(m);
            break;
          }
        } else if (act == AiAct.busted) {
          _cueAiFarkle(m);
          break;
        } else if (act == AiAct.none) {
          if (m.phase != TurnPhase.farkled) {
            ai.finishSeat(m, maxSteps: 8);
          }
          break;
        }
      }
      if (m.actor.isAi &&
          !m.isOver &&
          m.phase != TurnPhase.handingOff &&
          m.phase != TurnPhase.farkled) {
        ai.finishSeat(m, maxSteps: 400);
      }
    } finally {
      aiBusy = false;
      if (_transport is OfflineTransport && envelope != null) {
        envelope = _offline.commitLive(m, module);
      }
      await _persistEnvelope();
      _speakNight(before, m);
      notifyListeners();
    }
  }

  void _primeFeltTalk(FarkleMatch? live) {
    feltNote = null;
    _lastFeltKind = null;
    _sawLastRound = live?.inFinalRound ?? false;
  }

  void _speakNight(TalkSnap? before, FarkleMatch? after) {
    if (after == null) return;
    final now = TalkSnap.of(after);
    final line = _lineForTalk(before, now, after);
    if (line == null) return;
    feltNote = line;
  }

  String? _lineForTalk(TalkSnap? before, TalkSnap now, FarkleMatch live) {
    if (now.over && (before == null || !before.over)) {
      _lastFeltKind = 'win';
      _sawLastRound = true;
      final ids = live.winnerIds.isEmpty && live.winnerId != null
          ? [live.winnerId!]
          : live.winnerIds;
      var names = [
        for (final id in ids)
          for (final p in live.players)
            if (p.id == id) labelFor(p),
      ];
      if (names.isEmpty && live.players.isNotEmpty) {
        var best = live.players.first;
        for (final p in live.players) {
          if (p.score > best.score) best = p;
        }
        names = [labelFor(best)];
      }
      return NightTalk.win(names);
    }
    if (now.lastRound && !_sawLastRound) {
      _sawLastRound = true;
      _lastFeltKind = 'lastRound';
      final who = before?.bankerId(now);
      FarklePlayer? named;
      if (who != null) {
        for (final p in live.players) {
          if (p.id == who) named = p;
        }
      }
      return NightTalk.lastRound(labelFor(named ?? live.actor));
    }
    if (now.phase == TurnPhase.farkled &&
        (before == null || before.phase != TurnPhase.farkled)) {
      final kind = now.sixDie ? 'sixDie' : 'farkle';
      if (_lastFeltKind == kind && !now.sixDie) {
        // Same miss twice in a row — still remark, cooler cup on a streak.
      }
      _lastFeltKind = kind;
      return NightTalk.farkle(
        labelFor(live.actor),
        sixDie: now.sixDie,
        streak: now.streak,
      );
    }
    if (now.hotTray && _lastFeltKind != 'hotDice') {
      _lastFeltKind = 'hotDice';
      return NightTalk.hotDice(labelFor(live.actor));
    }
    if (before != null) {
      final banker = before.bankerId(now);
      if (banker != null) {
        final gained = before.gained(now, banker);
        FarklePlayer? named;
        for (final p in live.players) {
          if (p.id == banker) named = p;
        }
        final name = labelFor(named ?? live.actor);
        if (before.justOpened(now, banker) && live.rules.onTheBoard > 0) {
          _lastFeltKind = 'opening';
          return NightTalk.opened(name, gained);
        }
        _lastFeltKind = 'bank';
        return NightTalk.bank(name, gained);
      }
    }
    return null;
  }

  void _cueAiFarkle(FarkleMatch m) {
    _aiFarkleHeard = true;
    if (m.sixDieFarkle) {
      TableAudio.instance.cue(TableSfx.sixDie, heat: TableHeat.late);
    } else {
      TableAudio.instance.cue(
        TableSfx.farkle,
        heat: tableHeat,
        weight: m.actor.consecutiveFarkles,
      );
    }
  }

  Future<void> _playToss() async {
    diceInFlight = true;
    rollEpoch++;
    notifyListeners();
    try {
      final pause = tossPause <= Duration.zero
          ? Duration.zero
          : (tossPauseOverride ?? tossPause);
      if (pause > Duration.zero) {
        await Future<void>.delayed(pause);
      }
    } finally {
      diceInFlight = false;
      notifyListeners();
    }
  }

  void _persistDraft() {
    store.saveLastRules(draft);
  }

  void _syncUnlockedMatch() {
    final m = match;
    if (m == null || m.isOver || m.rulesLocked) return;
    m.applyUnlockedRules(draft);
    if (_transport is OfflineTransport && envelope != null) {
      envelope = _offline.commitLive(m, module);
      store.saveEnvelope(envelope!);
    } else if (isOnlineMatch && envelope != null) {
      _attachFriendMatch(m);
      store.saveEnvelope(envelope!);
    } else {
      store.saveMatch(m);
    }
  }

  void _listen(String matchId) {
    _watchSub?.cancel();
    _watchSub = _transport?.watch(matchId).listen((next) {
      if (envelope != null) {
        if (next.revision < envelope!.revision) return;
        if (next.revision == envelope!.revision &&
            next.talk == envelope!.talk) {
          return;
        }
      }
      _adopt(next);
      store.saveEnvelope(next);
      notifyListeners();
    });
  }

  void _attachFriendMatch(FarkleMatch live) {
    if (live.rules.mode != PlayMode.friendAsync && !live.rulesLocked) {
      live.applyUnlockedRules(
        live.rules.copyWith(mode: PlayMode.friendAsync, humanCount: 2),
      );
    }
    _transport = _online;
    final matchId = envelope?.matchId ?? newMatchId();
    final code = friendTable?.code ?? InviteCode.mint();
    final owners = Map<String, String>.from(envelope?.seatOwners ?? {});
    owners.putIfAbsent('p0', () => _hostDeviceId);
    owners.putIfAbsent('p1', () => '');
    if (localChair == LocalChair.host) {
      owners['p0'] = _hostDeviceId;
    } else {
      owners['p1'] = _guestDeviceId;
    }
    envelope = MatchEnvelope(
      matchId: matchId,
      gameId: module.id,
      revision: envelope?.revision ?? 0,
      seatOwners: owners,
      hostDeviceId: _hostDeviceId,
      state: MatchEnvelope.jsonMap(module.encode(live)),
      kind: TransportKind.onlineAsync,
      updatedAt: DateTime.now().toUtc(),
      inviteCode: code,
      talk: envelope?.talk ?? const TableTalk(),
    );
    final online = _online;
    if (online is LocalOnlineTransport) {
      online.bus.put(envelope!);
    }
    _listen(matchId);
    _syncFriendDoc();
  }

  Future<void> _claimGuestChair(SeatProfile guest) async {
    localChair = LocalChair.guest;
    deviceId = _guestDeviceId;
    guestProfile = guest;
    await store.saveGuestProfile(guest);
    await store.saveLocalChair(localChair);
    if (friendTable != null) {
      friendTable!.guest = TableClaim.fromProfile(guest);
      friendTable!.revision++;
      await store.saveFriendTable(friendTable!);
    }
    if (envelope != null && isOnlineMatch) {
      final owner = envelope!.ownerOf('p1') ?? '';
      if (owner.isEmpty || owner == _guestDeviceId) {
        try {
          envelope = await _online.join(
            matchId: envelope!.matchId,
            deviceId: _guestDeviceId,
            seatId: 'p1',
            displayName: guest.name,
            module: module,
          );
          _match = module.decode(envelope!.state, rng: _match?.rng);
          await store.saveEnvelope(envelope!);
          _listen(envelope!.matchId);
        } on Object {
          // Harness may already list this seat; local claim still stands.
        }
      }
    }
  }

  void _rememberHostedFriend() {
    final code = envelope?.inviteCode;
    if (code == null || code.isEmpty) return;
    friendTable ??= FriendTable(
      code: code,
      gameId: module.id,
      host: TableClaim.fromProfile(profile.ensureId()),
    );
    friendTable!.matchJson = _match == null
        ? null
        : Map<String, dynamic>.from(_match!.toJson());
    store.saveFriendTable(friendTable!);
    store.saveActiveFriendCode(code);
  }

  void _rememberJoinedFriend() {
    final code = envelope?.inviteCode ?? '';
    if (code.isEmpty) return;
    localChair = LocalChair.guest;
    friendTable = FriendTable(
      code: code,
      gameId: module.id,
      host: TableClaim(
        seatId: 'p0',
        displayName: _match?.players.first.name ?? 'Host',
        chipIndex: 2,
      ),
      guest: profile.isComplete ? TableClaim.fromProfile(profile) : null,
    );
    store.saveFriendTable(friendTable!);
    store.saveActiveFriendCode(code);
    store.saveLocalChair(localChair);
  }

  void _syncFriendDoc() {
    final table = friendTable;
    final m = _match;
    if (table == null || m == null) return;
    table.matchJson = Map<String, dynamic>.from(m.toJson());
    store.saveFriendTable(table);
  }

  bool _inviteTaken(String code) {
    final online = _online;
    if (online is LocalOnlineTransport) {
      return online.bus.byInvite(code) != null;
    }
    return false;
  }

  @override
  void dispose() {
    _watchSub?.cancel();
    _netSub?.cancel();
    super.dispose();
  }
}

class RecordAlbum {
  const RecordAlbum(this.title, this.vinyl);

  final String title;
  final int vinyl;

  static const catalog = [
    RecordAlbum('After Midnight', 0xFF2C1810),
    RecordAlbum('Sunday Gin', 0xFF1A2A4A),
    RecordAlbum('Kitchen Radio', 0xFF3D1F2B),
    RecordAlbum('Low Light', 0xFF1F2E1A),
  ];
}
