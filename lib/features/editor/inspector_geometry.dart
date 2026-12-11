part of 'right_inspector.dart';

/// 仅显示该图元在协议中具有的字段；所有坐标直接编辑 RM 数值。
class _Geometry extends StatelessWidget {
  const _Geometry({required this.graphic, required this.update});
  final MkuiGraphic graphic;
  final void Function(MkuiGraphic Function(MkuiGraphic)) update;

  @override
  Widget build(BuildContext context) {
    final g = graphic;
    final fields = <Widget>[];
    void integer(
      String label,
      int value,
      int max,
      MkuiGraphic Function(int) edit, {
      int min = 0,
    }) {
      fields.add(
        MkNumberStepper(
          key: ValueKey(label),
          label: label,
          value: value.clamp(min, max).toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          onChanged: (v) => update((_) => edit(v.round())),
        ),
      );
    }

    switch (g) {
      case LineGraphic():
        integer('X1', g.startX, rmCanvasWidth, (v) => g.copyWith(startX: v));
        integer('Y1', g.startY, rmCanvasHeight, (v) => g.copyWith(startY: v));
        integer('X2', g.endX, rmCanvasWidth, (v) => g.copyWith(endX: v));
        integer('Y2', g.endY, rmCanvasHeight, (v) => g.copyWith(endY: v));
      case RectGraphic():
        integer('X1', g.startX, rmCanvasWidth, (v) => g.copyWith(startX: v));
        integer('Y1', g.startY, rmCanvasHeight, (v) => g.copyWith(startY: v));
        integer('X2', g.endX, rmCanvasWidth, (v) => g.copyWith(endX: v));
        integer('Y2', g.endY, rmCanvasHeight, (v) => g.copyWith(endY: v));
      case CircleGraphic():
        integer('CX', g.centerX, rmCanvasWidth, (v) => g.copyWith(centerX: v));
        integer('CY', g.centerY, rmCanvasHeight, (v) => g.copyWith(centerY: v));
        integer(
          'R',
          g.radius,
          RmProtocolLimits.maxRadius,
          (v) => g.copyWith(radius: v),
          min: 1,
        );
      case EllipseGraphic():
        integer('CX', g.centerX, rmCanvasWidth, (v) => g.copyWith(centerX: v));
        integer('CY', g.centerY, rmCanvasHeight, (v) => g.copyWith(centerY: v));
        integer(
          'Rx',
          g.rx,
          RmProtocolLimits.maxSemiAxis,
          (v) => g.copyWith(rx: v),
          min: 1,
        );
        integer(
          'Ry',
          g.ry,
          RmProtocolLimits.maxSemiAxis,
          (v) => g.copyWith(ry: v),
          min: 1,
        );
      case ArcGraphic():
        integer('CX', g.centerX, rmCanvasWidth, (v) => g.copyWith(centerX: v));
        integer('CY', g.centerY, rmCanvasHeight, (v) => g.copyWith(centerY: v));
        integer(
          'Rx',
          g.rx,
          RmProtocolLimits.maxSemiAxis,
          (v) => g.copyWith(rx: v),
          min: 1,
        );
        integer(
          'Ry',
          g.ry,
          RmProtocolLimits.maxSemiAxis,
          (v) => g.copyWith(ry: v),
          min: 1,
        );
        integer('起始 (°)', g.startAngle, 360, (v) => g.copyWith(startAngle: v));
        integer('终止 (°)', g.endAngle, 360, (v) => g.copyWith(endAngle: v));
      case FloatGraphic():
        integer('X', g.x, rmCanvasWidth, (v) => g.copyWith(x: v));
        integer('Y', g.y, rmCanvasHeight, (v) => g.copyWith(y: v));
        integer(
          '字号',
          g.fontSize,
          RmProtocolLimits.maxFontSize,
          (v) => g.copyWith(fontSize: v),
          min: 1,
        );
        const min =
            RmProtocolLimits.int32Min / RmProtocolLimits.floatScaleFactor;
        const max =
            RmProtocolLimits.int32Max / RmProtocolLimits.floatScaleFactor;
        fields.add(
          MkNumberStepper(
            label: '浮点值',
            value: g.value.clamp(min, max),
            min: min,
            max: max,
            step: .1,
            onChanged: (v) => update((_) => g.copyWith(value: v)),
          ),
        );
        fields.add(
          Text(
            '协议传输 int32(val×1000) = ${scaleFloatToInt32(g.value)}',
            style: MkTypography.mono(),
          ),
        );
      case IntGraphic():
        integer('X', g.x, rmCanvasWidth, (v) => g.copyWith(x: v));
        integer('Y', g.y, rmCanvasHeight, (v) => g.copyWith(y: v));
        integer(
          '字号',
          g.fontSize,
          RmProtocolLimits.maxFontSize,
          (v) => g.copyWith(fontSize: v),
          min: 1,
        );
        integer(
          '整数值',
          g.value,
          RmProtocolLimits.int32Max,
          (v) => g.copyWith(value: v),
          min: RmProtocolLimits.int32Min,
        );
      case TextGraphic():
        integer('X', g.x, rmCanvasWidth, (v) => g.copyWith(x: v));
        integer('Y', g.y, rmCanvasHeight, (v) => g.copyWith(y: v));
        integer(
          '字号',
          g.fontSize,
          RmProtocolLimits.maxFontSize,
          (v) => g.copyWith(fontSize: v),
          min: 1,
        );
        fields.add(
          _InspectorField(
            label: '字符内容',
            value: g.text,
            textBudget: true,
            validate: (v) =>
                getUtf8ByteLength(v) > RmProtocolLimits.maxTextUtf8Bytes
                ? '字符内容超过 30 B'
                : null,
            commit: (v) =>
                update((current) => (current as TextGraphic).copyWith(text: v)),
          ),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: fields,
    );
  }
}
