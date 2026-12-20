import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Nombre saisi au clavier (précision à l'unité) avec boutons − et + par pas
/// (par exemple 5 minutes). Les clés des éléments sont `<keyPrefix>-field`,
/// `<keyPrefix>-minus` et `<keyPrefix>-plus`.
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.keyPrefix,
    this.min = 0,
    this.max = 999,
    this.step = 1,
    this.suffix,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final String keyPrefix;
  final int min;
  final int max;
  final int step;
  final String? suffix;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  late final TextEditingController _controller = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(NumberStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && int.tryParse(_controller.text) != widget.value) {
      _controller.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _limit(int v) => v < widget.min ? widget.min : (v > widget.max ? widget.max : v);

  void _typed(String text) {
    final n = int.tryParse(text);
    if (n == null) return;
    final clamped = _limit(n);
    if (clamped != n) _controller.text = '$clamped';
    widget.onChanged(clamped);
  }

  void _bump(int delta) {
    final next = _limit(widget.value + delta);
    _controller.text = '$next';
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Row(
      children: [
        Expanded(child: Text(widget.label, style: TextStyle(color: c.ink))),
        SizedBox(
          width: 72,
          child: TextField(
            key: ValueKey('${widget.keyPrefix}-field'),
            controller: _controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.end,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(isDense: true),
            onChanged: _typed,
          ),
        ),
        if (widget.suffix != null) ...[
          const SizedBox(width: 6),
          Text(widget.suffix!, style: TextStyle(color: c.muted)),
        ],
        IconButton(
          key: ValueKey('${widget.keyPrefix}-minus'),
          tooltip: 'Moins',
          icon: const Icon(Icons.remove),
          onPressed: widget.value > widget.min ? () => _bump(-widget.step) : null,
        ),
        IconButton(
          key: ValueKey('${widget.keyPrefix}-plus'),
          tooltip: 'Plus',
          icon: const Icon(Icons.add),
          onPressed: widget.value < widget.max ? () => _bump(widget.step) : null,
        ),
      ],
    );
  }
}
