import 'package:flutter/material.dart';

import '../../games/catalog.dart';
import '../../theme/looks.dart';
import 'plaques.dart';

/// Short living-room tease. Not a disabled gray, not a store lock.
class ComingSlip extends StatelessWidget {
  const ComingSlip({
    super.key,
    required this.title,
    required this.body,
    required this.onClose,
    this.backLabel = 'Back to the table',
  });

  final String title;
  final String body;
  final VoidCallback onClose;
  final String backLabel;

  factory ComingSlip.kids({
    required String stubId,
    required VoidCallback onClose,
    String backLabel = 'Back to the table',
  }) {
    final copy = GameCatalog.kidsTease(stubId);
    return ComingSlip(
      key: const Key('kids-coming-slip'),
      title: copy.$1,
      body: copy.$2,
      onClose: onClose,
      backLabel: backLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClose,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: CreamCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      key: const Key('coming-title'),
                      textAlign: TextAlign.center,
                      style: NightPalette.serif(size: 26),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      body,
                      key: const Key('coming-body'),
                      style: NightPalette.serif(
                        size: 15,
                        weight: FontWeight.w400,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GoldPill(label: backLabel, selected: true, onTap: onClose),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
