/// Commands the Farkle module accepts. Maps, not Dart enums, so a
/// serialized turn looks the same offline, on the local harness, and on
/// Firestore.
class FarkleCommand {
  const FarkleCommand._();

  static const actionRoll = 'roll';
  static const actionToggleDie = 'toggleDie';
  static const actionBank = 'bank';
  static const actionAckFarkle = 'acknowledgeFarkle';
  static const actionAckHandoff = 'acknowledgeHandoff';
  static const actionBust = 'bust';
  static const actionApplyRules = 'applyUnlockedRules';
  static const actionRenameSeat = 'renameSeat';

  static Map<String, Object?> roll([List<int>? faces]) => {
    'action': actionRoll,
    'faces': ?faces,
  };

  static Map<String, Object?> toggleDie(int dieId) => {
    'action': actionToggleDie,
    'dieId': dieId,
  };

  static Map<String, Object?> bank() => {'action': actionBank};

  static Map<String, Object?> acknowledgeFarkle() => {
    'action': actionAckFarkle,
  };

  static Map<String, Object?> acknowledgeHandoff() => {
    'action': actionAckHandoff,
  };

  static Map<String, Object?> bust() => {'action': actionBust};

  static Map<String, Object?> applyUnlockedRules(Map<String, Object?> rules) =>
      {'action': actionApplyRules, 'rules': rules};

  static Map<String, Object?> renameSeat(String seatId, String name) => {
    'action': actionRenameSeat,
    'seatId': seatId,
    'name': name,
  };
}
