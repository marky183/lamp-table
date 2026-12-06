import 'package:flutter/material.dart';

import '../../session/table_session.dart';
import 'shelf_art.dart';
import 'shelf_model.dart';

const shelfPinnable = [farkleEntry, runEntry, goFishEntry, scorecardEntry];

Future<void> showShelfPins(BuildContext context, TableSession session) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _PinsSheet(session: session),
  );
}

class _PinsSheet extends StatefulWidget {
  const _PinsSheet({required this.session});

  final TableSession session;

  @override
  State<_PinsSheet> createState() => _PinsSheetState();
}

class _PinsSheetState extends State<_PinsSheet> {
  late List<String> _pins;

  @override
  void initState() {
    super.initState();
    _pins = List<String>.of(widget.session.shelfPins);
  }

  Future<void> _commit() async {
    await widget.session.setShelfPins(_pins);
    if (mounted) setState(() {});
  }

  void _toggle(String id) {
    if (_pins.contains(id)) {
      _pins.remove(id);
    } else {
      _pins.add(id);
    }
    _commit();
  }

  void _move(String id, int delta) {
    final index = _pins.indexOf(id);
    if (index < 0) return;
    final next = index + delta;
    if (next < 0 || next >= _pins.length) return;
    final swap = _pins[index];
    _pins[index] = _pins[next];
    _pins[next] = swap;
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: const Color(0xFFF8EEDB),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC4AD86),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Edit pins',
                  style: TextStyle(
                    fontFamily: 'Playfair',
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    color: ShelfColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pinned games stay on your table. Arrows change the order.',
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 14,
                    color: ShelfColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 12),
                for (final entry in shelfPinnable)
                  _PinRow(
                    entry: entry,
                    pinned: _pins.contains(entry.id),
                    canUp: _pins.indexOf(entry.id) > 0,
                    canDown:
                        _pins.contains(entry.id) &&
                        _pins.indexOf(entry.id) < _pins.length - 1,
                    onToggle: () => _toggle(entry.id),
                    onUp: () => _move(entry.id, -1),
                    onDown: () => _move(entry.id, 1),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PinRow extends StatelessWidget {
  const _PinRow({
    required this.entry,
    required this.pinned,
    required this.canUp,
    required this.canDown,
    required this.onToggle,
    required this.onUp,
    required this.onDown,
  });

  final ShelfEntry entry;
  final bool pinned;
  final bool canUp;
  final bool canDown;
  final VoidCallback onToggle;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              entry.name,
              style: const TextStyle(
                fontFamily: 'Playfair',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: ShelfColors.ink,
              ),
            ),
          ),
          IconButton(
            key: Key('shelf-pin-up-${entry.id}'),
            onPressed: pinned && canUp ? onUp : null,
            icon: const Icon(Icons.arrow_upward),
            color: ShelfColors.ink,
          ),
          IconButton(
            key: Key('shelf-pin-down-${entry.id}'),
            onPressed: pinned && canDown ? onDown : null,
            icon: const Icon(Icons.arrow_downward),
            color: ShelfColors.ink,
          ),
          TextButton(
            key: Key('shelf-pin-toggle-${entry.id}'),
            onPressed: onToggle,
            style: TextButton.styleFrom(minimumSize: const Size(72, 44)),
            child: Text(
              pinned ? 'Pinned' : 'Pin',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontWeight: FontWeight.w700,
                color: pinned ? const Color(0xFF24452F) : ShelfColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
