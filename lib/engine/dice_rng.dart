import 'dart:math';

/// Source of 1–6 faces. UI-agnostic so tests can script every roll.
abstract class DiceRng {
  int nextFace();
}

class RandomDiceRng implements DiceRng {
  RandomDiceRng([Random? random]) : _random = random ?? Random();

  final Random _random;

  @override
  int nextFace() => _random.nextInt(6) + 1;
}

/// Plays faces in order, then repeats the last face if exhausted.
class ScriptedDiceRng implements DiceRng {
  ScriptedDiceRng(this.faces) : assert(faces.isNotEmpty);

  final List<int> faces;
  int _index = 0;

  int get remaining => faces.length - _index;

  @override
  int nextFace() {
    if (_index >= faces.length) {
      return faces.last;
    }
    return faces[_index++];
  }
}
