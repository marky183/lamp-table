import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../engine/go_fish.dart';
import '../engine/house_rules.dart';
import '../engine/match.dart';
import '../engine/run_match.dart';
import '../engine/scorecard.dart';
import '../net/friend_table.dart';
import '../transport/match_envelope.dart';
import '../transport/offline_transport.dart';
import 'career.dart';
import 'pad_ledger.dart';
import 'roster.dart';
import 'seat_profile.dart';

/// Last pad, in-progress envelope, seat, and friend-table documents. Local first.
class TableStore {
  TableStore({this._prefs});

  static const _rulesKey = 'lamp.table.last_rules';
  static const _houseKey = 'lamp.table.our_house';
  static const _matchKey = 'lamp.table.match';
  static const _albumKey = 'lamp.table.album';
  static const _lampKey = 'lamp.table.lamp_dim';
  static const _satKey = 'lamp.table.sat_down';
  static const _profileKey = 'lamp.table.profile';
  static const _guestKey = 'lamp.table.guest_profile';
  static const _friendActiveKey = 'lamp.table.friend.active';
  static const _friendPrefix = 'lamp.table.friend.doc.';
  static const _lineKey = 'lamp.table.line_up';
  static const _chairKey = 'lamp.table.local_chair';
  static const _deviceKey = 'lamp.table.device_id';
  static const _inviteKey = 'lamp.table.last_invite';
  static const _ledgerKey = 'lamp.table.pad_ledger';
  static const _temperKey = 'lamp.table.ai_temper';
  static const _coachKey = 'lamp.table.coach_seen';
  static const _runCoachKey = 'lamp.table.run_coach_seen';
  static const _scorecardKey = 'lamp.table.scorecard';
  static const _runKey = 'lamp.table.run';
  static const _fishKey = 'lamp.table.go_fish';
  static const _fishCoachKey = 'lamp.table.fish_coach_seen';
  static const _needleKey = 'lamp.table.needle_off';
  static const _hushKey = 'lamp.table.audio_hushed';
  static const _rosterKey = 'lamp.table.roster';
  static const _careerKey = 'lamp.table.career';
  static const _pinsKey = 'lamp.table.shelf_pins';
  static const defaultShelfPins = ['farkle', 'run', 'scorecard'];

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String> loadOrCreateDeviceId() async {
    final existing = _prefs?.getString(_deviceKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final id = newDeviceId();
    await _prefs?.setString(_deviceKey, id);
    return id;
  }

  Future<HouseRules?> loadLastRules() async {
    final raw = _prefs?.getString(_rulesKey);
    if (raw == null) return null;
    return HouseRules.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<HouseRules?> loadOurHouse() async {
    final raw = _prefs?.getString(_houseKey);
    if (raw == null) return null;
    return HouseRules.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveLastRules(HouseRules rules) async {
    await _prefs?.setString(_rulesKey, jsonEncode(rules.toJson()));
  }

  Future<HouseRules?> loadGameRules(String gameId) async {
    final raw = _prefs?.getString('lamp.table.rules.$gameId');
    if (raw == null) return null;
    return HouseRules.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveGameRules(String gameId, HouseRules rules) async {
    await _prefs?.setString(
      'lamp.table.rules.$gameId',
      jsonEncode(rules.toJson()),
    );
  }

  Future<void> saveOurHouse(HouseRules rules) async {
    await _prefs?.setString(_houseKey, jsonEncode(rules.toJson()));
  }

  Future<MatchEnvelope?> loadEnvelope({String deviceId = ''}) async {
    final raw = _prefs?.getString(_matchKey);
    if (raw == null) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if (map.containsKey('state') &&
        map.containsKey('gameId') &&
        map.containsKey('matchId')) {
      return MatchEnvelope.fromJson(map);
    }
    return MatchEnvelope.wrapLegacy(state: map, deviceId: deviceId);
  }

  Future<void> saveEnvelope(MatchEnvelope envelope) async {
    await _prefs?.setString(_matchKey, jsonEncode(envelope.toJson()));
  }

  Future<FarkleMatch?> loadMatch() async {
    final env = await loadEnvelope();
    if (env == null) return null;
    return FarkleMatch.fromJson(env.state);
  }

  Future<void> saveMatch(FarkleMatch match) async {
    final existing = await loadEnvelope();
    if (existing != null) {
      await saveEnvelope(
        existing.copyWith(
          state: MatchEnvelope.jsonMap(match.toJson()),
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      return;
    }
    await _prefs?.setString(_matchKey, jsonEncode(match.toJson()));
  }

  Future<void> clearMatch() async {
    await _prefs?.remove(_matchKey);
  }

  String? loadLastInvite() => _prefs?.getString(_inviteKey);

  Future<void> saveLastInvite(String? code) async {
    if (code == null || code.isEmpty) {
      await _prefs?.remove(_inviteKey);
      return;
    }
    await _prefs?.setString(_inviteKey, code);
  }

  int loadAlbumIndex() => _prefs?.getInt(_albumKey) ?? 0;

  Future<void> saveAlbumIndex(int index) async {
    await _prefs?.setInt(_albumKey, index);
  }

  bool loadLampDim() => _prefs?.getBool(_lampKey) ?? false;

  Future<void> saveLampDim(bool dim) async {
    await _prefs?.setBool(_lampKey, dim);
  }

  bool loadSatDown() => _prefs?.getBool(_satKey) ?? false;

  Future<void> saveSatDown(bool sat) async {
    await _prefs?.setBool(_satKey, sat);
  }

  SeatProfile? loadProfile() {
    final raw = _prefs?.getString(_profileKey);
    if (raw == null) return null;
    return SeatProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProfile(SeatProfile profile) async {
    await _prefs?.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  SeatProfile? loadGuestProfile() {
    final raw = _prefs?.getString(_guestKey);
    if (raw == null) return null;
    return SeatProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveGuestProfile(SeatProfile profile) async {
    await _prefs?.setString(_guestKey, jsonEncode(profile.toJson()));
  }

  String? loadActiveFriendCode() => _prefs?.getString(_friendActiveKey);

  Future<void> saveActiveFriendCode(String? code) async {
    if (code == null || code.isEmpty) {
      await _prefs?.remove(_friendActiveKey);
    } else {
      await _prefs?.setString(_friendActiveKey, code);
    }
  }

  Future<FriendTable?> loadFriendTable(String code) async {
    final raw = _prefs?.getString('$_friendPrefix${code.toUpperCase()}');
    if (raw == null) return null;
    return FriendTable.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveFriendTable(FriendTable table) async {
    await _prefs?.setString(
      '$_friendPrefix${table.code.toUpperCase()}',
      jsonEncode(table.toJson()),
    );
    await saveActiveFriendCode(table.code);
  }

  Future<void> dropFriendTable(String code) async {
    await _prefs?.remove('$_friendPrefix${code.toUpperCase()}');
    if (loadActiveFriendCode() == code.toUpperCase()) {
      await saveActiveFriendCode(null);
    }
  }

  bool loadLineUp() => _prefs?.getBool(_lineKey) ?? true;

  Future<void> saveLineUp(bool up) async {
    await _prefs?.setBool(_lineKey, up);
  }

  LocalChair loadLocalChair() {
    final raw = _prefs?.getString(_chairKey);
    if (raw == LocalChair.guest.name) return LocalChair.guest;
    return LocalChair.host;
  }

  Future<void> saveLocalChair(LocalChair chair) async {
    await _prefs?.setString(_chairKey, chair.name);
  }

  PadLedger loadLedger() {
    final raw = _prefs?.getString(_ledgerKey);
    if (raw == null || raw.isEmpty) return PadLedger();
    try {
      return PadLedger.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return PadLedger();
    }
  }

  Future<void> saveLedger(PadLedger ledger) async {
    await _prefs?.setString(_ledgerKey, jsonEncode(ledger.toJson()));
  }

  AiTemper? loadAiTemper() {
    final raw = _prefs?.getString(_temperKey);
    if (raw == null || raw.isEmpty) return null;
    return HouseRules.parseAiTemper(raw);
  }

  Future<void> saveAiTemper(AiTemper temper) async {
    await _prefs?.setString(_temperKey, temper.name);
  }

  bool loadCoachSeen() => _prefs?.getBool(_coachKey) ?? false;

  Future<void> saveCoachSeen(bool seen) async {
    await _prefs?.setBool(_coachKey, seen);
  }

  bool loadRunCoachSeen() => _prefs?.getBool(_runCoachKey) ?? false;

  Future<void> saveRunCoachSeen(bool seen) async {
    await _prefs?.setBool(_runCoachKey, seen);
  }

  Future<ScorecardMatch?> loadScorecard() async {
    final raw = _prefs?.getString(_scorecardKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return ScorecardMatch.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> saveScorecard(ScorecardMatch match) async {
    await _prefs?.setString(_scorecardKey, jsonEncode(match.toJson()));
  }

  Future<void> clearScorecard() async {
    await _prefs?.remove(_scorecardKey);
  }

  Future<RunMatch?> loadRun() async {
    final raw = _prefs?.getString(_runKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return RunMatch.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> saveRun(RunMatch match) async {
    await _prefs?.setString(_runKey, jsonEncode(match.toJson()));
  }

  Future<void> clearRun() async {
    await _prefs?.remove(_runKey);
  }

  bool loadFishCoachSeen() => _prefs?.getBool(_fishCoachKey) ?? false;

  Future<void> saveFishCoachSeen(bool seen) async {
    await _prefs?.setBool(_fishCoachKey, seen);
  }

  Future<FishMatch?> loadFish() async {
    final raw = _prefs?.getString(_fishKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return FishMatch.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> saveFish(FishMatch match) async {
    await _prefs?.setString(_fishKey, jsonEncode(match.toJson()));
  }

  Future<void> clearFish() async {
    await _prefs?.remove(_fishKey);
  }

  bool loadSfxOn() => _prefs?.getBool('lamp.table.sfx') ?? true;

  Future<void> saveSfxOn(bool on) async {
    await _prefs?.setBool('lamp.table.sfx', on);
  }

  bool loadMusicOn() => _prefs?.getBool('lamp.table.music') ?? true;

  Future<void> saveMusicOn(bool on) async {
    await _prefs?.setBool('lamp.table.music', on);
  }

  bool loadVoiceOn() => _prefs?.getBool('lamp.table.voice') ?? true;

  Future<void> saveVoiceOn(bool on) async {
    await _prefs?.setBool('lamp.table.voice', on);
  }

  bool loadReduceMotion() =>
      _prefs?.getBool('lamp.table.reduce_motion') ?? false;

  Future<void> saveReduceMotion(bool on) async {
    await _prefs?.setBool('lamp.table.reduce_motion', on);
  }

  int loadVolumePercent() => _prefs?.getInt('lamp.table.volume') ?? 100;

  Future<void> saveVolumePercent(int percent) async {
    await _prefs?.setInt('lamp.table.volume', percent);
  }

  int loadAnimPercent() => _prefs?.getInt('lamp.table.anim_percent') ?? 100;

  Future<void> saveAnimPercent(int percent) async {
    await _prefs?.setInt('lamp.table.anim_percent', percent);
  }

  bool loadNeedleOff() => _prefs?.getBool(_needleKey) ?? false;

  Future<void> saveNeedleOff(bool off) async {
    await _prefs?.setBool(_needleKey, off);
  }

  bool loadAudioHushed() => _prefs?.getBool(_hushKey) ?? false;

  Future<void> saveAudioHushed(bool hushed) async {
    await _prefs?.setBool(_hushKey, hushed);
  }

  PlayerRoster loadRoster() {
    final raw = _prefs?.getString(_rosterKey);
    if (raw == null || raw.isEmpty) return PlayerRoster();
    try {
      return PlayerRoster.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return PlayerRoster();
    }
  }

  Future<void> saveRoster(PlayerRoster roster) async {
    await _prefs?.setString(_rosterKey, jsonEncode(roster.toJson()));
  }

  CareerBook loadCareer() {
    final raw = _prefs?.getString(_careerKey);
    if (raw == null || raw.isEmpty) return CareerBook();
    try {
      return CareerBook.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return CareerBook();
    }
  }

  Future<void> saveCareer(CareerBook career) async {
    await _prefs?.setString(_careerKey, jsonEncode(career.toJson()));
  }

  /// Pinned shelf ids, in table order. Null prefs means the family default.
  List<String> loadShelfPins() {
    final raw = _prefs?.getStringList(_pinsKey);
    if (raw == null) return List<String>.of(defaultShelfPins);
    final seen = <String>{};
    final out = <String>[];
    for (final id in raw) {
      if (id.isEmpty || !seen.add(id)) continue;
      out.add(id);
    }
    return out;
  }

  Future<void> saveShelfPins(List<String> ids) async {
    await _prefs?.setStringList(_pinsKey, ids);
  }
}
