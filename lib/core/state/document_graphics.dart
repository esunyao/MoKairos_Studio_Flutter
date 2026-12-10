part of 'document_provider.dart';

/// 统一初始化八种图元，交由协议层约束坐标、尺寸和数值精度。
MkuiGraphic _createGraphic(
  GraphicKind kind,
  String name,
  String groupId,
  int x,
  int y,
  int? endX,
  int? endY,
) {
  final geometry = switch (kind) {
    GraphicKind.line || GraphicKind.rect => {
      'startX': x,
      'startY': y,
      'endX': endX ?? x + (kind == GraphicKind.line ? 140 : 160),
      'endY': endY ?? (kind == GraphicKind.line ? y : y + 100),
    },
    GraphicKind.circle => {'centerX': x, 'centerY': y, 'radius': 65},
    GraphicKind.ellipse => {'centerX': x, 'centerY': y, 'rx': 95, 'ry': 55},
    GraphicKind.arc => {
      'centerX': x,
      'centerY': y,
      'rx': 120,
      'ry': 120,
      'startAngle': 30,
      'endAngle': 150,
    },
    GraphicKind.float => {'x': x, 'y': y, 'fontSize': 22, 'value': 24.5},
    GraphicKind.intValue => {'x': x, 'y': y, 'fontSize': 22, 'value': 100},
    GraphicKind.text => {'x': x, 'y': y, 'fontSize': 22, 'text': 'STATUS: OK'},
  };
  return normalizeGraphic(
    MkuiGraphic.fromJson({
      'kind': kind.jsonValue,
      'id': createStableId('g'),
      'figureName': name,
      'displayName': '${kind.meta.label}_$name',
      'groupId': groupId,
      'visible': true,
      'locked': false,
      'dynamic': kind == GraphicKind.float || kind == GraphicKind.intValue,
      'layer': 2,
      'color': 6,
      'lineWidth': kind == GraphicKind.arc ? 5 : 2,
      ...geometry,
    }),
  );
}
