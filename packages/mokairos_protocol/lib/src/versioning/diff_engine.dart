import '../protocol/constants.dart';
import '../protocol/models.dart';

const _labels = {
  'figureName': '协议短名',
  'displayName': '显示名',
  'varKey': '变量键',
  'layer': '图层',
  'color': '协议颜色',
  'lineWidth': '线宽',
  'dynamic': '动态刷新',
  'startX': '起点 X',
  'startY': '起点 Y',
  'endX': '终点 X',
  'endY': '终点 Y',
  'centerX': '圆心 X',
  'centerY': '圆心 Y',
  'radius': '半径',
  'rx': 'X 半轴',
  'ry': 'Y 半轴',
  'startAngle': '起始角',
  'endAngle': '终止角',
  'x': 'X 坐标',
  'y': 'Y 坐标',
  'fontSize': '字号',
  'value': '数值',
  'text': '文本内容',
};
const _ignored = {'id', 'groupId', 'visible', 'locked'};

String _display(String field, Object? value) {
  if (value == null || value == '') return '—';
  if (field == 'color' &&
      value is int &&
      value >= 0 &&
      value < rmProtocolColors.length) {
    return rmProtocolColors[value].label;
  }
  if (field == 'dynamic') return value == true ? 'Dynamic' : 'Static';
  if (value is double &&
      value.isFinite &&
      value == value.truncateToDouble() &&
      value.abs() < 1e21) {
    return value == 0 ? '0' : value.toStringAsFixed(0);
  }
  return value.toString();
}

List<GraphicFieldChange> _changes(MkuiGraphic before, MkuiGraphic after) {
  final old = before.toJson();
  final next = after.toJson();
  return [
    for (final key in {...old.keys, ...next.keys})
      if (!_ignored.contains(key) && old[key] != next[key])
        GraphicFieldChange(
          field: key,
          label: _labels[key] ?? key,
          before: _display(key, old[key]),
          after: _display(key, next[key]),
        ),
  ];
}

/// 按画面 ID、画面内图元 ID 比对快照。计数仅统计图元。
DocumentDiff computeDocumentDiff(
  MkuiDocument? baseDoc,
  MkuiDocument targetDoc,
) {
  final frames = <FrameDiffItem>[];
  final graphics = <GraphicDiffItem>[];
  void record(
    String kind,
    MkuiFrame frame,
    MkuiGraphic graphic, [
    List<GraphicFieldChange> changes = const [],
  ]) {
    graphics.add(
      GraphicDiffItem(
        kind: kind,
        frameId: frame.id,
        frameName: frame.name,
        graphicId: graphic.id,
        displayName: graphic.displayName,
        figureName: graphic.figureName,
        graphicKind: graphic.kind,
        changes: changes,
      ),
    );
  }

  final oldFrames = {for (final f in baseDoc?.frames ?? <MkuiFrame>[]) f.id: f};
  final newFrames = {for (final f in targetDoc.frames) f.id: f};
  for (final old in oldFrames.values) {
    final next = newFrames[old.id];
    if (next == null) {
      frames.add(
        FrameDiffItem(kind: 'removed', frameId: old.id, beforeName: old.name),
      );
      for (final g in old.graphics) {
        record('removed', old, g);
      }
      continue;
    }
    if (old.name != next.name) {
      frames.add(
        FrameDiffItem(
          kind: 'renamed',
          frameId: old.id,
          beforeName: old.name,
          afterName: next.name,
        ),
      );
    }
    final oldIds = {for (final g in old.graphics) g.id};
    final byId = {for (final g in next.graphics) g.id: g};
    for (final g in old.graphics) {
      final match = byId[g.id];
      if (match == null) {
        record('removed', next, g);
      } else {
        final changes = _changes(g, match);
        if (changes.isNotEmpty) record('modified', next, match, changes);
      }
    }
    for (final g in next.graphics) {
      if (!oldIds.contains(g.id)) record('added', next, g);
    }
  }
  for (final frame in targetDoc.frames) {
    if (oldFrames.containsKey(frame.id)) continue;
    frames.add(
      FrameDiffItem(kind: 'added', frameId: frame.id, afterName: frame.name),
    );
    for (final g in frame.graphics) {
      record('added', frame, g);
    }
  }
  int count(String kind) => graphics.where((g) => g.kind == kind).length;
  return DocumentDiff(
    frameDiffs: frames,
    graphicDiffs: graphics,
    addedCount: count('added'),
    removedCount: count('removed'),
    modifiedCount: count('modified'),
  );
}
