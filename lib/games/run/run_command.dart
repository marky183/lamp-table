/// JSON actions [RunModule.apply] understands.
class RunCommand {
  static const actionPlay = 'play';
  static const actionRemove = 'remove';
  static const actionExchange = 'exchange';
  static const actionAckHandoff = 'ackHandoff';

  static Map<String, Object?> play({
    required String card,
    required int row,
    required int col,
  }) => {'action': actionPlay, 'card': card, 'row': row, 'col': col};

  static Map<String, Object?> remove({
    required String card,
    required int row,
    required int col,
  }) => {'action': actionRemove, 'card': card, 'row': row, 'col': col};

  static Map<String, Object?> exchange(String card) => {
    'action': actionExchange,
    'card': card,
  };

  static Map<String, Object?> ackHandoff() => {'action': actionAckHandoff};
}
