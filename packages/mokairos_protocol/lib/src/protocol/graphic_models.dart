part of 'models.dart';

/// 八种协议图元的共有编辑属性；坐标均以左下角为原点。
sealed class MkuiGraphic extends _Model {
  const MkuiGraphic({
    required this.id,
    required this.figureName,
    required this.displayName,
    this.varKey,
    required this.groupId,
    this.layer = 0,
    this.color = 0,
    this.lineWidth = 1,
    this.dynamic = false,
    this.visible = true,
    this.locked = false,
  });
  final String id;
  final String figureName;
  final String displayName;
  final String? varKey;
  final String groupId;
  final int layer;
  final int color;
  final int lineWidth;
  final bool dynamic;
  final bool visible;
  final bool locked;
  GraphicKind get kind;
  MkuiGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
  });
  factory MkuiGraphic.fromJson(Map<String, Object?> json) =>
      switch (GraphicKind.fromJson(json['kind'] as String)) {
        GraphicKind.line => LineGraphic.fromJson(json),
        GraphicKind.rect => RectGraphic.fromJson(json),
        GraphicKind.circle => CircleGraphic.fromJson(json),
        GraphicKind.ellipse => EllipseGraphic.fromJson(json),
        GraphicKind.arc => ArcGraphic.fromJson(json),
        GraphicKind.float => FloatGraphic.fromJson(json),
        GraphicKind.intValue => IntGraphic.fromJson(json),
        GraphicKind.text => TextGraphic.fromJson(json),
      };
  Map<String, Object?> _commonJson() => {
    'kind': kind.jsonValue,
    'id': id,
    'figureName': figureName,
    'displayName': displayName,
    if (varKey != null) 'varKey': varKey,
    'groupId': groupId,
    'layer': layer,
    'color': color,
    'lineWidth': lineWidth,
    'dynamic': dynamic,
    'visible': visible,
    'locked': locked,
  };
}

/// 线段图元。
final class LineGraphic extends MkuiGraphic {
  const LineGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
  });
  final int startX;
  final int startY;
  final int endX;
  final int endY;
  @override
  GraphicKind get kind => GraphicKind.line;
  factory LineGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.line);
    return LineGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      startX: json['startX'] as int,
      startY: json['startY'] as int,
      endX: json['endX'] as int,
      endY: json['endY'] as int,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'startX': startX,
    'startY': startY,
    'endX': endX,
    'endY': endY,
  };
  @override
  LineGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? startX,
    int? startY,
    int? endX,
    int? endY,
  }) => LineGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    startX: startX ?? this.startX,
    startY: startY ?? this.startY,
    endX: endX ?? this.endX,
    endY: endY ?? this.endY,
  );
}

/// 矩形图元。
final class RectGraphic extends MkuiGraphic {
  const RectGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
  });
  final int startX;
  final int startY;
  final int endX;
  final int endY;
  @override
  GraphicKind get kind => GraphicKind.rect;
  factory RectGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.rect);
    return RectGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      startX: json['startX'] as int,
      startY: json['startY'] as int,
      endX: json['endX'] as int,
      endY: json['endY'] as int,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'startX': startX,
    'startY': startY,
    'endX': endX,
    'endY': endY,
  };
  @override
  RectGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? startX,
    int? startY,
    int? endX,
    int? endY,
  }) => RectGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    startX: startX ?? this.startX,
    startY: startY ?? this.startY,
    endX: endX ?? this.endX,
    endY: endY ?? this.endY,
  );
}

/// 正圆图元。
final class CircleGraphic extends MkuiGraphic {
  const CircleGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.centerX,
    required this.centerY,
    required this.radius,
  });
  final int centerX;
  final int centerY;
  final int radius;
  @override
  GraphicKind get kind => GraphicKind.circle;
  factory CircleGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.circle);
    return CircleGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      centerX: json['centerX'] as int,
      centerY: json['centerY'] as int,
      radius: json['radius'] as int,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'centerX': centerX,
    'centerY': centerY,
    'radius': radius,
  };
  @override
  CircleGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? centerX,
    int? centerY,
    int? radius,
  }) => CircleGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    centerX: centerX ?? this.centerX,
    centerY: centerY ?? this.centerY,
    radius: radius ?? this.radius,
  );
}

/// 椭圆图元。
final class EllipseGraphic extends MkuiGraphic {
  const EllipseGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.centerX,
    required this.centerY,
    required this.rx,
    required this.ry,
  });
  final int centerX;
  final int centerY;
  final int rx;
  final int ry;
  @override
  GraphicKind get kind => GraphicKind.ellipse;
  factory EllipseGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.ellipse);
    return EllipseGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      centerX: json['centerX'] as int,
      centerY: json['centerY'] as int,
      rx: json['rx'] as int,
      ry: json['ry'] as int,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'centerX': centerX,
    'centerY': centerY,
    'rx': rx,
    'ry': ry,
  };
  @override
  EllipseGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? centerX,
    int? centerY,
    int? rx,
    int? ry,
  }) => EllipseGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    centerX: centerX ?? this.centerX,
    centerY: centerY ?? this.centerY,
    rx: rx ?? this.rx,
    ry: ry ?? this.ry,
  );
}

/// 圆弧图元。
final class ArcGraphic extends MkuiGraphic {
  const ArcGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.centerX,
    required this.centerY,
    required this.rx,
    required this.ry,
    required this.startAngle,
    required this.endAngle,
  });
  final int centerX;
  final int centerY;
  final int rx;
  final int ry;
  final int startAngle;
  final int endAngle;
  @override
  GraphicKind get kind => GraphicKind.arc;
  factory ArcGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.arc);
    return ArcGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      centerX: json['centerX'] as int,
      centerY: json['centerY'] as int,
      rx: json['rx'] as int,
      ry: json['ry'] as int,
      startAngle: json['startAngle'] as int,
      endAngle: json['endAngle'] as int,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'centerX': centerX,
    'centerY': centerY,
    'rx': rx,
    'ry': ry,
    'startAngle': startAngle,
    'endAngle': endAngle,
  };
  @override
  ArcGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? centerX,
    int? centerY,
    int? rx,
    int? ry,
    int? startAngle,
    int? endAngle,
  }) => ArcGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    centerX: centerX ?? this.centerX,
    centerY: centerY ?? this.centerY,
    rx: rx ?? this.rx,
    ry: ry ?? this.ry,
    startAngle: startAngle ?? this.startAngle,
    endAngle: endAngle ?? this.endAngle,
  );
}

/// 浮点数图元。
final class FloatGraphic extends MkuiGraphic {
  const FloatGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.x,
    required this.y,
    required this.fontSize,
    required this.value,
  });
  final int x;
  final int y;
  final int fontSize;
  final double value;
  @override
  GraphicKind get kind => GraphicKind.float;
  factory FloatGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.float);
    return FloatGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      x: json['x'] as int,
      y: json['y'] as int,
      fontSize: json['fontSize'] as int,
      value: (json['value'] as num).toDouble(),
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'x': x,
    'y': y,
    'fontSize': fontSize,
    'value': value,
  };
  @override
  FloatGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? x,
    int? y,
    int? fontSize,
    double? value,
  }) => FloatGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    x: x ?? this.x,
    y: y ?? this.y,
    fontSize: fontSize ?? this.fontSize,
    value: value ?? this.value,
  );
}

/// 整数图元。
final class IntGraphic extends MkuiGraphic {
  const IntGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.x,
    required this.y,
    required this.fontSize,
    required this.value,
  });
  final int x;
  final int y;
  final int fontSize;
  final int value;
  @override
  GraphicKind get kind => GraphicKind.intValue;
  factory IntGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.intValue);
    return IntGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      x: json['x'] as int,
      y: json['y'] as int,
      fontSize: json['fontSize'] as int,
      value: json['value'] as int,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'x': x,
    'y': y,
    'fontSize': fontSize,
    'value': value,
  };
  @override
  IntGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? x,
    int? y,
    int? fontSize,
    int? value,
  }) => IntGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    x: x ?? this.x,
    y: y ?? this.y,
    fontSize: fontSize ?? this.fontSize,
    value: value ?? this.value,
  );
}

/// 文本图元。
final class TextGraphic extends MkuiGraphic {
  const TextGraphic({
    required super.id,
    required super.figureName,
    required super.displayName,
    super.varKey,
    required super.groupId,
    super.layer,
    super.color,
    super.lineWidth,
    super.dynamic,
    super.visible,
    super.locked,
    required this.x,
    required this.y,
    required this.fontSize,
    required this.text,
  });
  final int x;
  final int y;
  final int fontSize;
  final String text;
  @override
  GraphicKind get kind => GraphicKind.text;
  factory TextGraphic.fromJson(Map<String, Object?> json) {
    _checkKind(json, GraphicKind.text);
    return TextGraphic(
      id: json['id'] as String,
      figureName: json['figureName'] as String,
      displayName: json['displayName'] as String,
      varKey: json['varKey'] as String?,
      groupId: json['groupId'] as String,
      layer: json['layer'] as int,
      color: json['color'] as int,
      lineWidth: json['lineWidth'] as int,
      dynamic: json['dynamic'] as bool,
      visible: json['visible'] as bool,
      locked: json['locked'] as bool,
      x: json['x'] as int,
      y: json['y'] as int,
      fontSize: json['fontSize'] as int,
      text: json['text'] as String,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    ..._commonJson(),
    'x': x,
    'y': y,
    'fontSize': fontSize,
    'text': text,
  };
  @override
  TextGraphic copyWith({
    String? id,
    String? figureName,
    String? displayName,
    Object? varKey = _absent,
    String? groupId,
    int? layer,
    int? color,
    int? lineWidth,
    bool? dynamic,
    bool? visible,
    bool? locked,
    int? x,
    int? y,
    int? fontSize,
    String? text,
  }) => TextGraphic(
    id: id ?? this.id,
    figureName: figureName ?? this.figureName,
    displayName: displayName ?? this.displayName,
    varKey: identical(varKey, _absent) ? this.varKey : varKey as String?,
    groupId: groupId ?? this.groupId,
    layer: layer ?? this.layer,
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
    dynamic: dynamic ?? this.dynamic,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    x: x ?? this.x,
    y: y ?? this.y,
    fontSize: fontSize ?? this.fontSize,
    text: text ?? this.text,
  );
}

void _checkKind(Map<String, Object?> json, GraphicKind expected) {
  if (json['kind'] != expected.jsonValue) {
    throw FormatException('图元类型与构造器不符', json['kind']);
  }
}
