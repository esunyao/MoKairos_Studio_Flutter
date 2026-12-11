part of 'right_inspector.dart';

/// 保留非法草稿以显示行内反馈；撤销或重做时同步文档中的值。
class _InspectorField extends StatefulWidget {
  const _InspectorField({
    required this.label,
    required this.value,
    required this.commit,
    this.validate,
    this.textBudget = false,
  });
  final String label, value;
  final ValueChanged<String> commit;
  final String? Function(String)? validate;
  final bool textBudget;
  @override
  State<_InspectorField> createState() => _InspectorFieldState();
}

class _InspectorFieldState extends State<_InspectorField> {
  late final controller = TextEditingController(text: widget.value);
  @override
  void didUpdateWidget(_InspectorField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && controller.text != widget.value) {
      controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = getUtf8ByteLength(controller.text);
    final limit = RmProtocolLimits.maxTextUtf8Bytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: ValueKey(widget.label),
          controller: controller,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: widget.validate?.call(controller.text),
            isDense: true,
          ),
          onChanged: (value) {
            setState(() {});
            if (widget.validate?.call(value) == null && value != widget.value) {
              widget.commit(value);
            }
          },
        ),
        if (widget.textBudget) ...[
          Text(
            'UTF-8: $bytes / $limit B',
            style: MkTypography.mono(
              color: bytes > limit ? context.colorScheme.error : null,
            ),
          ),
          LinearProgressIndicator(
            value: (bytes / limit).clamp(0.0, 1.0),
            color: bytes > limit ? context.colorScheme.error : null,
          ),
        ],
      ],
    );
  }
}
