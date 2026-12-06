import 'dart:math';

/// Source of shuffle integers. UI-agnostic so tests can script a deal.
abstract class CardRng {
  int nextInt(int max);
}

class RandomCardRng implements CardRng {
  RandomCardRng([Random? random]) : _random = random ?? Random();

  final Random _random;

  @override
  int nextInt(int max) => _random.nextInt(max);
}

/// Plays values in order, then repeats the last if exhausted.
class ScriptedCardRng implements CardRng {
  ScriptedCardRng(this.values) : assert(values.isNotEmpty);

  final List<int> values;
  int _index = 0;

  @override
  int nextInt(int max) {
    final raw = _index >= values.length ? values.last : values[_index++];
    if (max <= 0) return 0;
    return raw % max;
  }
}
