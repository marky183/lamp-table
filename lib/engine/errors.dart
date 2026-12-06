// Failures the engine and transports share. Pure Dart, no Flutter.

class NotYourTurn implements Exception {
  const NotYourTurn({required this.actorSeatId, required this.authorSeatId});

  final String actorSeatId;
  final String authorSeatId;

  @override
  String toString() =>
      'NotYourTurn: $authorSeatId acted, chair is $actorSeatId';
}

class NotYourSeat implements Exception {
  const NotYourSeat({required this.seatId, required this.deviceId});

  final String seatId;
  final String deviceId;

  @override
  String toString() => 'NotYourSeat: device $deviceId does not own $seatId';
}

class IllegalCommand implements Exception {
  const IllegalCommand(this.reason);

  final String reason;

  @override
  String toString() => 'IllegalCommand: $reason';
}

class RevisionConflict implements Exception {
  const RevisionConflict({required this.expected, required this.actual});

  final int expected;
  final int actual;

  @override
  String toString() =>
      'RevisionConflict: submitted $expected, table is $actual';
}

class TransportOffline implements Exception {
  const TransportOffline([
    this.message = 'The table is offline. Offline modes still work.',
  ]);

  final String message;

  @override
  String toString() => 'TransportOffline: $message';
}

class FirebaseNotConfigured implements Exception {
  const FirebaseNotConfigured([
    this.message =
        'No Firebase project in this environment. See firebase/README.md.',
  ]);

  final String message;

  @override
  String toString() => 'FirebaseNotConfigured: $message';
}

class UnknownGame implements Exception {
  const UnknownGame(this.gameId);

  final String gameId;

  @override
  String toString() => 'UnknownGame: $gameId';
}
