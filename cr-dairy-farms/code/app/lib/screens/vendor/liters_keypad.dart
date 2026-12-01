// Implements: UI-040, LOG-004
import 'package:flutter/material.dart';

/// A large number pad for entering liters (UI-040). Keys: 0-9, "." and "back".
// @req UI-040, LOG-004
class LitersKeypad extends StatelessWidget {
  const LitersKeypad({super.key, required this.onKey});

  final ValueChanged<String> onKey;

  static const List<List<String>> _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', 'back'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final row in _rows)
        Row(children: [
          for (final key in row)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: SizedBox(
                  height: 64,
                  child: FilledButton.tonal(
                    onPressed: () => onKey(key),
                    child: key == 'back' ? const Icon(Icons.backspace_outlined, size: 28) : Text(key, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ),
        ]),
    ]);
  }
}
