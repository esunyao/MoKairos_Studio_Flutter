part of 'simulator_view.dart';

/// 控件只提交有变化的字段，让同一图元的多项覆盖相互保留。
class _TelemetryControl extends StatelessWidget {
  const _TelemetryControl({
    required this.graphic,
    required this.patch,
    required this.onChanged,
  });
  final MkuiGraphic graphic;
  final TelemetryOverride? patch;
  final ValueChanged<TelemetryOverride> onChanged;

  @override
  Widget build(BuildContext context) {
    final g = graphic;
    final control = switch (g) {
      ArcGraphic() => _slider(
        '终止角',
        patch?.endAngle ?? g.endAngle,
        0,
        360,
        (v) => onChanged(TelemetryOverride(endAngle: v)),
        unit: '°',
      ),
      LineGraphic() => _slider(
        '终点 X',
        patch?.endX ?? g.endX,
        (g.startX - 200).clamp(0, rmCanvasWidth),
        (g.startX + 200).clamp(0, rmCanvasWidth),
        (v) => onChanged(TelemetryOverride(endX: v)),
      ),
      FloatGraphic() => MkNumberStepper(
        label: '浮点值',
        step: .5,
        value: (patch?.value ?? g.value).toDouble(),
        onChanged: (v) => onChanged(TelemetryOverride(value: v)),
      ),
      IntGraphic() => MkNumberStepper(
        label: '整数值',
        value: (patch?.value ?? g.value).toDouble(),
        onChanged: (v) => onChanged(TelemetryOverride(value: v.round())),
      ),
      TextGraphic() => _TelemetryText(
        value: patch?.text ?? g.text,
        onChanged: (v) => onChanged(TelemetryOverride(text: v)),
      ),
      _ => const SizedBox.shrink(),
    };
    return MkSurfaceCard(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${g.displayName} · ${g.varKey?.isNotEmpty == true ? g.varKey : '#${g.figureName}'}',
          ),
          control,
        ],
      ),
    );
  }

  Widget _slider(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> change, {
    String unit = '',
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label  $value$unit', style: MkTypography.mono()),
      MkSlider(
        value: value.clamp(min, max).toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: max > min ? max - min : null,
        onChanged: max > min ? (v) => change(v.round()) : null,
      ),
    ],
  );
}

/// 保留编辑光标，重置覆盖或切换文档时再同步外部文本。
class _TelemetryText extends StatefulWidget {
  const _TelemetryText({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_TelemetryText> createState() => _TelemetryTextState();
}

class _TelemetryTextState extends State<_TelemetryText> {
  late final controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_TelemetryText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != controller.text) {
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
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: widget.onChanged,
    decoration: InputDecoration(
      labelText: '字符',
      counterText: 'UTF-8  ${getUtf8ByteLength(widget.value)} / 30 B',
    ),
    inputFormatters: [
      TextInputFormatter.withFunction(
        (old, next) =>
            getUtf8ByteLength(next.text) <= RmProtocolLimits.maxTextUtf8Bytes
            ? next
            : old,
      ),
    ],
  );
}
