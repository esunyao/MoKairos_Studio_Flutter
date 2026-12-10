import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/mk_shape.dart';
import '../theme/mk_tokens.dart';

/// 数值由调用方持有；文本框仅保留本次编辑的草稿。
class MkNumberStepper extends StatefulWidget {
  const MkNumberStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    this.step = 1,
    this.label,
    this.unit,
  }) : assert(min <= value && value <= max),
       assert(value > double.negativeInfinity && value < double.infinity),
       assert(step > 0 && step < double.infinity);

  final double value, min, max, step;
  final String? label, unit;
  final ValueChanged<double>? onChanged;

  @override
  State<MkNumberStepper> createState() => _MkNumberStepperState();
}

class _MkNumberStepperState extends State<MkNumberStepper> {
  late final _text = TextEditingController(text: _format(widget.value));
  final _focus = FocusNode();
  bool _dirty = false;

  static String _format(double value) {
    final text = value.toString();
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(MkNumberStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value || widget.onChanged == null) {
      _setText(widget.value);
    }
  }

  void _setText(double value) {
    _dirty = false;
    final text = _format(value);
    if (_text.text == text) return;
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _publish(double value) {
    final next = value.clamp(widget.min, widget.max);
    _setText(next);
    if (next != widget.value) widget.onChanged?.call(next);
  }

  // 回车和 Tab 离开均经过失焦提交。非法或非有限数字还原为外部值。
  void _onFocus() {
    if (_focus.hasFocus) {
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
      return;
    }
    if (!_dirty) return;
    final draft = double.tryParse(_text.text);
    if (widget.onChanged == null || draft == null || !draft.isFinite) {
      _setText(widget.value);
      return;
    }
    final rounded = draft - draft.floorToDouble() >= .5
        ? draft.ceilToDouble()
        : draft.floorToDouble();
    _publish(widget.step >= 1 ? rounded : draft);
  }

  void _nudge(int count) {
    final draft = double.tryParse(_text.text);
    final base = draft != null && draft.isFinite ? draft : widget.value;
    final next = base + widget.step * count;
    if (!next.isFinite) return;
    // 只消除小数加减引入的尾数，例如 0.1 + 0.2。
    final places = _fractionDigits(base).clamp(0, 324);
    final stepPlaces = _fractionDigits(widget.step);
    final digits = places > stepPlaces ? places : stepPlaces;
    _publish(digits <= 20 ? double.parse(next.toStringAsFixed(digits)) : next);
  }

  static int _fractionDigits(double value) {
    final parts = value.toString().split('e');
    final point = parts.first.indexOf('.');
    final fraction = point < 0 ? 0 : parts.first.length - point - 1;
    return fraction - (parts.length == 2 ? int.parse(parts.last) : 0);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final field = TextField(
      controller: _text,
      focusNode: _focus,
      enabled: widget.onChanged != null,
      selectAllOnFocus: true,
      textAlign: TextAlign.right,
      style: MkTypography.mono(),
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      onChanged: (_) => _dirty = true,
      onEditingComplete: _focus.unfocus,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: colors.surfaceContainerHighest,
        prefixIcon: widget.label == null ? null : _affix(widget.label!),
        suffixIcon: widget.unit == null ? null : _affix(widget.unit!),
        prefixIconConstraints: const BoxConstraints(),
        suffixIconConstraints: const BoxConstraints(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        border: const MkInputBorder(shape: MkShape.sm),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        for (final shift in [false, true])
          for (final up in [false, true])
            SingleActivator(
              up ? LogicalKeyboardKey.arrowUp : LogicalKeyboardKey.arrowDown,
              shift: shift,
            ): () =>
                _nudge((up ? 1 : -1) * (shift ? 10 : 1)),
      },
      child: field,
    );
  }

  Widget _affix(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Text(text, style: Theme.of(context).textTheme.labelSmall),
  );
}
