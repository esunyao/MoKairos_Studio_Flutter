import 'dart:convert';
import 'dart:math' as math;

import '../protocol/constants.dart';
import '../protocol/geometry.dart';
import '../protocol/models.dart';
import '../protocol/naming.dart';

/// 兼容导入的文档与跳过未知图元时产生的提示。
final class RmuiImportResult {
  RmuiImportResult(this.document, List<String> warnings)
    : warnings = List.unmodifiable(warnings);
  final MkuiDocument document;
  final List<String> warnings;
}

typedef _Json = Map<String, dynamic>;
final _kinds = {for (final k in GraphicKind.values) k.meta.rmuiType: k};
final _colors = {
  for (final c in rmProtocolColors) c.enumName: c.id,
  'red': 0,
  'blue': 0,
};

/// 导入 v1 单画面或 v2 多画面工程，保留 RM 左下角坐标。
RmuiImportResult importRmuiJson(
  String rawText, {
  String projectName = '导入的 RMUI 工程',
}) {
  final root = jsonDecode(rawText);
  if (root is! _Json) throw const FormatException('无效的 .rmui JSON 内容');
  final _Json data;
  var selected = 'default';
  if (root['version'] == 2) {
    final frames = root['data'];
    if (frames is! _Json) throw const FormatException('v2 缺少画面字典 data');
    data = frames;
    selected = root['selected'] is String ? root['selected'] : '';
    final defaultFrame = data['default'];
    if (data.containsKey('g') &&
        (data.length == 1 || (defaultFrame is Map && defaultFrame.isEmpty))) {
      data['default'] = data.remove('g');
      if (selected == 'g') selected = 'default';
    }
  } else {
    data = {'default': root};
  }
  if (data.isEmpty) data['default'] = <String, dynamic>{};
  final warnings = <String>[];
  final frames = <MkuiFrame>[];
  for (final entry in data.entries) {
    final objects = entry.value;
    if (objects is! _Json) throw FormatException('画面 ${entry.key} 缺少图元字典');
    final groups = <String, MkuiGroup>{};
    MkuiGroup group(String name) => groups.putIfAbsent(
      name,
      () => MkuiGroup(
        id: createStableId('grp'),
        name: name,
        visible: true,
        locked: false,
        collapsed: false,
      ),
    );
    final used = <String>{};
    final graphics = <MkuiGraphic>[];
    for (final raw in objects.values.whereType<_Json>()) {
      final name = (raw['group'] as String?)?.trim() ?? '';
      final groupId = group(name.isEmpty ? 'Ungroup' : name).id;
      final kind = _kinds[raw['type']];
      if (kind == null) {
        warnings.add('已跳过不支持的图元类型：${raw['type'] ?? 'unknown'}');
        continue;
      }
      graphics.add(_readGraphic(raw, kind, groupId, used));
    }
    if (groups.isEmpty) group('Default');
    frames.add(
      MkuiFrame(
        id: createStableId('frm'),
        name: entry.key,
        groups: groups.values.toList(),
        graphics: graphics,
      ),
    );
  }
  final now = DateTime.now().toUtc().toIso8601String();
  final document = MkuiDocument(
    schemaVersion: 1,
    projectId: createStableId('proj'),
    name: projectName,
    description: '由 .rmui 工程兼容导入',
    robotRole: RobotRole2027.infantry_3,
    activeFrameId: frames
        .firstWhere((f) => f.name == selected, orElse: () => frames.first)
        .id,
    frames: frames,
    createdAt: now,
    updatedAt: now,
  );
  return RmuiImportResult(document, warnings);
}

MkuiGraphic _readGraphic(
  _Json raw,
  GraphicKind kind,
  String groupId,
  Set<String> used,
) {
  num number(String key, num fallback) {
    final value = raw[key];
    return value is num && value.isFinite ? value : fallback;
  }

  // 与 RMUI 编辑器一致，负半值向正无穷取整。
  int integer(String key, int fallback) {
    final value = number(key, fallback);
    if (value is int) return value;
    final lower = value.floor();
    return value - lower >= 0.5 ? lower + 1 : lower;
  }

  final label = (raw['name'] as String?)?.trim() ?? '';
  final name = label.isEmpty ? 'obj_${raw['id'] ?? used.length}' : label;
  final shortName = allocateFigureName(used, preferred: name);
  used.add(shortName);
  final color = (raw['color'] as String?)?.toLowerCase() ?? '';
  final x = integer('x', 100);
  final y = integer('y', 100);
  final fields = <String, dynamic>{
    'id': createStableId('g'),
    'groupId': groupId,
    'kind': kind.jsonValue,
    'displayName': name,
    'figureName': shortName,
    if (isValidCIdentifier(name)) 'varKey': name,
    'color': color.isEmpty ? 0 : _colors[color] ?? 8,
    'layer': integer('layer', 0),
    'lineWidth': integer('lineWidth', 2),
    'dynamic': kind == GraphicKind.float || kind == GraphicKind.intValue,
    'visible': true,
    'locked': false,
  };
  switch (kind) {
    case GraphicKind.line:
    case GraphicKind.rect:
      fields.addAll({
        'startX': x,
        'startY': y,
        'endX': kind == GraphicKind.line
            ? integer('x2', x + 80)
            : x + integer('width', 60),
        'endY': kind == GraphicKind.line
            ? integer('y2', y)
            : y + integer('height', 40),
      });
    case GraphicKind.circle:
      fields.addAll({
        'centerX': x,
        'centerY': y,
        'radius': math.max(1, integer('r', 40)),
      });
    case GraphicKind.ellipse:
    case GraphicKind.arc:
      final arc = kind == GraphicKind.arc;
      fields.addAll({
        'centerX': x,
        'centerY': y,
        'rx': math.max(1, integer('rx', arc ? 80 : 60)),
        'ry': math.max(1, integer('ry', arc ? 80 : 40)),
        if (arc) 'startAngle': integer('startAngle', 0),
        if (arc) 'endAngle': integer('endAngle', 90),
      });
    case GraphicKind.float:
    case GraphicKind.intValue:
    case GraphicKind.text:
      fields.addAll({
        'x': x,
        'y': y,
        'fontSize': integer('fontSize', 16),
        if (kind == GraphicKind.float) 'value': number('float', 0).toDouble(),
        if (kind == GraphicKind.intValue) 'value': integer('number', 0),
        if (kind == GraphicKind.text)
          'text': raw['text'] is String ? raw['text'] : 'TEXT',
      });
  }
  return normalizeGraphic(MkuiGraphic.fromJson(fields));
}

/// 按画面名称和从 1 起算的图元编号写出规范化 v2 JSON。
String exportToRmuiJson(MkuiDocument doc) {
  final data = <String, _Json>{};
  var selected = doc.frames.firstOrNull?.name ?? 'default';
  for (final frame in doc.frames) {
    if (data.containsKey(frame.name)) {
      throw FormatException('RMUI 画面名称重复：${frame.name}');
    }
    if (frame.id == doc.activeFrameId) selected = frame.name;
    final groups = {for (final group in frame.groups) group.id: group.name};
    final objects = <String, dynamic>{};
    for (final g in frame.graphics) {
      final id = objects.length + 1;
      final color = g.color;
      objects[id.toString()] = {
        'id': id,
        'name': g.displayName.isEmpty ? g.figureName : g.displayName,
        'layer': g.layer,
        'group': groups[g.groupId] ?? 'Ungroup',
        'color': color >= 0 && color < rmProtocolColors.length
            ? rmProtocolColors[color].enumName
            : 'white',
        'type': g.kind.meta.rmuiType,
        if (!(g is FloatGraphic || g is IntGraphic || g is TextGraphic) ||
            g.lineWidth != 2)
          'lineWidth': g.lineWidth,
        ...switch (g) {
          LineGraphic() => {
            'x': g.startX,
            'y': g.startY,
            'x2': g.endX,
            'y2': g.endY,
          },
          RectGraphic() => {
            'x': g.startX,
            'y': g.startY,
            'width': math.max(0, g.endX - g.startX),
            'height': math.max(0, g.endY - g.startY),
          },
          CircleGraphic() => {'x': g.centerX, 'y': g.centerY, 'r': g.radius},
          EllipseGraphic() => {
            'x': g.centerX,
            'y': g.centerY,
            'rx': g.rx,
            'ry': g.ry,
          },
          ArcGraphic() => {
            'x': g.centerX,
            'y': g.centerY,
            'rx': g.rx,
            'ry': g.ry,
            'startAngle': g.startAngle,
            'endAngle': g.endAngle,
          },
          FloatGraphic() => {
            'x': g.x,
            'y': g.y,
            'fontSize': g.fontSize,
            'float': g.value,
          },
          IntGraphic() => {
            'x': g.x,
            'y': g.y,
            'fontSize': g.fontSize,
            'number': g.value,
          },
          TextGraphic() => {
            'x': g.x,
            'y': g.y,
            'fontSize': g.fontSize,
            'text': g.text,
          },
        },
      };
    }
    data[frame.name] = objects;
  }
  return const JsonEncoder.withIndent('  ')
      .convert({'version': 2, 'data': data, 'selected': selected});
}
