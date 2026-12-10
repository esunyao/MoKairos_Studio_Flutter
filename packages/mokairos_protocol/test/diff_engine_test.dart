// 测试直接引用分配模块，公共导出由维护者集成。
// ignore_for_file: avoid_relative_lib_imports

import 'package:test/test.dart';

import '../lib/src/protocol/constants.dart';
import '../lib/src/protocol/models.dart';
import '../lib/src/versioning/diff_engine.dart';

TextGraphic _text(String id) => TextGraphic(
  id: id,
  figureName: id,
  displayName: id,
  groupId: 'group',
  x: 11,
  y: 21,
  fontSize: 16,
  text: '电池',
);

MkuiFrame _frame(String id, String name, List<MkuiGraphic> graphics) =>
    MkuiFrame(id: id, name: name, graphics: graphics);

MkuiDocument _doc(List<MkuiFrame> frames) => MkuiDocument(
  projectId: 'project',
  name: '遥测',
  robotRole: RobotRole2027.custom,
  activeFrameId: frames.firstOrNull?.id ?? '',
  createdAt: '',
  updatedAt: '',
  frames: frames,
);

void main() {
  test('首个快照包含全部画面，计数仅统计图元', () {
    final result = computeDocumentDiff(
      null,
      _doc([
        _frame('a', '电量', [_text('v')]),
        _frame('b', '链路', []),
      ]),
    );
    expect(result.frameDiffs.map((f) => (f.kind, f.afterName)), [
      ('added', '电量'),
      ('added', '链路'),
    ]);
    expect(result.graphicDiffs.single.graphicKind, GraphicKind.text);
    expect(
      (result.addedCount, result.removedCount, result.modifiedCount),
      (1, 0, 0),
    );
  });

  test('按 ID 比较画面和图元并沿用参考引擎的顺序与显示值', () {
    final voltage = _text('v');
    final before = _doc([
      _frame('a', '旧名', [voltage, _text('old')]),
      _frame('b', '删除', [_text('s')]),
    ]);
    final after = _doc([
      _frame('c', '新增', [_text('s')]),
      _frame('a', '电量', [
        _text('new'),
        voltage.copyWith(color: 2, dynamic: true, varKey: 'voltage', text: ''),
      ]),
    ]);
    final diff = computeDocumentDiff(before, after);
    expect(diff.frameDiffs.map((f) => (f.kind, f.beforeName, f.afterName)), [
      ('renamed', '旧名', '电量'),
      ('removed', '删除', null),
      ('added', null, '新增'),
    ]);
    expect(diff.graphicDiffs.map((g) => (g.kind, g.graphicId, g.frameName)), [
      ('modified', 'v', '电量'),
      ('removed', 'old', '电量'),
      ('added', 'new', '电量'),
      ('removed', 's', '删除'),
      ('added', 's', '新增'),
    ]);
    expect((diff.addedCount, diff.removedCount, diff.modifiedCount), (2, 2, 1));
    expect(
      {
        for (final c in diff.graphicDiffs.first.changes)
          c.field: (c.label, c.before, c.after),
      },
      {
        'varKey': ('变量键', '—', 'voltage'),
        'color': ('协议颜色', '红蓝主色', '绿色'),
        'dynamic': ('动态刷新', 'Static', 'Dynamic'),
        'text': ('文本内容', '电池', '—'),
      },
    );
  });

  test('编辑可见性、锁定、所属分组及排列顺序不产生属性差异', () {
    final a = _text('a');
    final b = _text('b');
    final frame = _frame('main', '电量', [a, b]);
    final diff = computeDocumentDiff(
      _doc([frame]),
      _doc([
        frame.copyWith(
          graphics: [
            b,
            a.copyWith(groupId: 'other', visible: false, locked: true),
          ],
        ),
      ]),
    );
    expect(diff.frameDiffs, isEmpty);
    expect(diff.graphicDiffs, isEmpty);
    expect((diff.addedCount, diff.removedCount, diff.modifiedCount), (0, 0, 0));
  });
}
