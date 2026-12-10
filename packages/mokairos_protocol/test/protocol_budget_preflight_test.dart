// 按任务分工直接引用实现模块，公共导出由维护者管理。
// ignore_for_file: avoid_relative_lib_imports

import 'package:test/test.dart';

import '../lib/src/protocol/constants.dart';
import '../lib/src/protocol/models.dart';
import '../lib/src/protocol/naming.dart';
import '../lib/src/protocol/packet_budget.dart';
import '../lib/src/protocol/preflight.dart';

const _role = RobotRole2027.custom;
const _group = MkuiGroup(id: 'g', name: 'Status');
LineGraphic _line(int i) => LineGraphic(
  id: 'line$i',
  figureName: 'L$i',
  displayName: 'Line $i',
  groupId: 'g',
  lineWidth: 2,
  startX: 0,
  startY: 0,
  endX: 1920,
  endY: 1080,
);
TextGraphic _text(int i, [String text = 'OK']) => TextGraphic(
  id: 'text$i',
  figureName: 'T$i',
  displayName: 'Text $i',
  groupId: 'g',
  x: 100,
  y: 500,
  fontSize: 12,
  text: text,
);
MkuiFrame _frame(List<MkuiGraphic> graphics) => MkuiFrame(
  id: 'f',
  name: 'Status',
  groups: const [_group],
  graphics: graphics,
);
MkuiDocument _doc(List<MkuiFrame> frames) => MkuiDocument(
  projectId: 'p',
  name: 'Telemetry',
  robotRole: _role,
  activeFrameId: 'f',
  createdAt: '',
  updatedAt: '',
  frames: frames,
);

void main() {
  for (final (count, sizes) in <(int, List<int>)>[
    (0, []),
    (1, [30]),
    (2, [45]),
    (3, [90]),
    (4, [90]),
    (5, [90]),
    (6, [120]),
    (7, [120]),
    (8, [120, 30]),
    (9, [120, 45]),
    (15, [120, 120, 30]),
  ]) {
    test('同组 $count 个静态图形的包型、补位和刷新上限', () {
      final budget = calculatePacketBudget(
        _frame(List.generate(count, _line)),
        _role,
      );
      final total = sizes.fold(0, (sum, bytes) => sum + bytes);
      expect(budget.slices.map((s) => s.packetBytes), sizes);
      expect(budget.graphicPacketCount, sizes.length);
      expect(budget.shapeCount, count);
      expect(budget.fullRefreshBytes, total);
      expect(budget.dynamicRefreshBytes, 0);
      expect(
        budget.estimatedRefreshHz,
        sizes.isEmpty ? 30 : 30 ~/ sizes.length,
      );
      expect(budget.bandwidthRatioAt10Hz, total * 10 / 3720);
    });
  }
  test('动态预算在全量切片内计费，文字单列，不跨分组合包', () {
    final frame = _frame([
      for (var i = 0; i < 9; i++) _line(i).copyWith(dynamic: i == 0 || i == 7),
      _text(0),
      _text(1).copyWith(dynamic: true),
      _line(9).copyWith(groupId: 'missing'),
    ]);
    final b = calculatePacketBudget(frame, _role);
    expect(b.slices.map((s) => s.subCmdId), [
      0x0110,
      0x0110,
      0x0104,
      0x0102,
      0x0101,
    ]);
    expect(b.slices.map((s) => s.itemCount), [1, 1, 7, 2, 1]);
    expect(b.slices.map((s) => s.dynamicCount), [0, 1, 1, 1, 0]);
    expect(b.slices.last.groupName, '未分组');
    expect(b.totalGraphics, 12);
    expect(b.charPacketCount, 2);
    expect(b.totalPacketCount, 5);
    expect(b.dynamicCount, 3);
    expect(b.fullRefreshBytes, 315);
    expect(b.dynamicRefreshBytes, 120);
    expect(b.estimatedRefreshHz, 10);
    expect(b.bandwidthRatioAt10Hz, 1200 / 3720);
  });

  test('超大静态画面按角色字节额度限制刷新率', () {
    final frame = _frame(List.generate(70, _text));
    expect(calculatePacketBudget(frame, _role).estimatedRefreshHz, 0);
    final sentry = calculatePacketBudget(frame, RobotRole2027.sentry_7);
    expect(sentry.estimatedRefreshHz, 1);
    expect(sentry.bandwidthLimitBytesPerSec, 5120);
    expect(sentry.bandwidthRatioAt10Hz, 42000 / 5120);
  });

  test('2027 红蓝角色地址、保留地址与无选手端角色', () {
    const redIds = {
      RobotRole2027.heavy_1: 1,
      RobotRole2027.infantry_3: 3,
      RobotRole2027.infantry_4: 4,
      RobotRole2027.infantry_5: 5,
      RobotRole2027.aerial_6: 6,
      RobotRole2027.sentry_7: 7,
      _role: 3,
    };
    expect(robotRoles2027.map((r) => r.role), unorderedEquals(redIds.keys));
    for (final role in RobotRole2027.values) {
      for (final team in TeamSide.values) {
        final ids = deriveRobotAndClientIds(role, team);
        final robot = redIds[role]! + (team == TeamSide.blue ? 100 : 0);
        expect(ids.robotId, robot);
        expect(
          ids.clientId,
          role == RobotRole2027.sentry_7 ? null : 0x100 + robot,
        );
        expect(
          ids.bandwidthLimit,
          role == RobotRole2027.sentry_7 ? 5120 : 3720,
        );
      }
    }
  });

  test('UTF-8 30 与 31 字节，预检保留图元定位', () {
    final edge = '电' * 10;
    expect(getUtf8ByteLength(edge), 30);
    final report = preflightDocument(
      _doc([
        _frame([_text(0, edge), _text(1, '${edge}A')]),
      ]),
    );
    final issue = report.issues.single;
    expect(
      (report.passed, report.errorCount, report.warningCount),
      (false, 1, 0),
    );
    expect(
      (issue.code, issue.frameId, issue.graphicId),
      ('TEXT_UTF8_OVERFLOW', 'f', 'text1'),
    );
  });

  test('短名首选、去重及编号空间切换', () {
    expect(allocateFigureName({}, preferred: '电A_BC'), 'A_B');
    expect(allocateFigureName({'A_B', 'g01'}, preferred: 'A_B'), 'g02');
    expect(
      allocateFigureName({
        for (var i = 1; i <= 99; i++) 'g${i.toString().padLeft(2, '0')}',
      }),
      'a00',
    );
    for (final invalid in ['', 'A000', '电', 'a\u0000']) {
      expect(isValidFigureName(invalid), isFalse);
    }
  });

  test('三字节汉字、空格与非 NUL 控制字符只触发编辑器警告', () {
    for (final name in ['甲', ' ', '\t', 'a\x01', '\x7f']) {
      final report = preflightDocument(
        _doc([
          _frame([_line(0).copyWith(figureName: name)]),
        ]),
      );
      expect(
        (report.passed, report.errorCount, report.warningCount),
        (true, 0, 1),
      );
      expect(report.issues.single.code, 'FIGURE_NAME_NOT_VISIBLE_ASCII');
      expect(report.issues.single.severity, PreflightSeverity.warn);
    }
  });

  test('空名、含 NUL 和超过三个 UTF-8 字节仅触发协议错误', () {
    for (final name in ['', '\u0000', 'a\u0000b', '甲A', '😀']) {
      final report = preflightDocument(
        _doc([
          _frame([_line(0).copyWith(figureName: name)]),
        ]),
      );
      expect(
        (report.passed, report.errorCount, report.warningCount),
        (false, 1, 0),
      );
      expect(report.issues.single.code, 'INVALID_FIGURE_NAME');
    }
  });

  test('协议接受的中文短名仍参与组间查重，警告不占用权威诊断编号', () {
    final frame =
        _frame([
          _line(0).copyWith(figureName: '甲'),
          _line(1).copyWith(figureName: '甲', groupId: 'b'),
        ]).copyWith(
          groups: const [
            _group,
            MkuiGroup(id: 'b', name: 'Beta'),
          ],
        );
    final report = preflightDocument(_doc([frame]));
    expect(
      (report.passed, report.errorCount, report.warningCount),
      (false, 1, 2),
    );
    final duplicate = report.issues.singleWhere(
      (i) => i.severity == PreflightSeverity.error,
    );
    expect(
      (duplicate.code, duplicate.id, duplicate.graphicId),
      ('DUPLICATE_FIGURE_NAME', 'rc_1', 'line1'),
    );
  });

  test('协议错误、编辑器提示、归属与跨画面去重范围', () {
    final bad =
        _frame([
          _line(0),
          _line(1).copyWith(
            figureName: 'L0',
            color: 9,
            layer: 10,
            lineWidth: 0,
            groupId: 'missing',
            varKey: '9bad',
            endX: 1921,
          ),
          _line(2).copyWith(figureName: 'abcd', lineWidth: 1),
        ]).copyWith(
          name: ' ',
          groups: const [
            _group,
            MkuiGroup(id: '1', name: ' '),
            MkuiGroup(id: '2', name: 'x-y'),
          ],
        );
    final report = preflightDocument(
      _doc([
        bad,
        _frame([_line(0)]).copyWith(id: 'second'),
      ]),
    );
    expect(
      report.issues
          .where((i) => i.severity == PreflightSeverity.error)
          .map((i) => i.code),
      unorderedEquals([
        'FRAME_NAME_EMPTY',
        'DUPLICATE_FIGURE_NAME',
        'COLOR_OUT_OF_RANGE',
        'LAYER_OUT_OF_RANGE',
        'LINE_WIDTH_OUT_OF_RANGE',
        'INVALID_FIGURE_NAME',
        'GROUP_NAME_EMPTY',
      ]),
    );
    expect(
      report.issues
          .where((i) => i.severity == PreflightSeverity.warn)
          .map((i) => i.code),
      unorderedEquals([
        'ORPHAN_GROUP',
        'INVALID_VAR_KEY',
        'OUT_OF_VIEWPORT',
        'THIN_LINE_WIDTH',
        'GROUP_NOT_C_IDENT',
      ]),
    );
    expect(report.issues.every((i) => i.frameId == 'f'), isTrue);
    expect(
      report.issues.map((i) => i.id).toSet(),
      hasLength(report.issues.length),
    );
    expect(
      (report.passed, report.errorCount, report.warningCount),
      (false, 7, 5),
    );
  });

  test('图层、颜色和线宽上下限，视口边缘及仅含警告的文档', () {
    final valid = _line(0)
        .copyWith(layer: 9, color: 8, lineWidth: 1023, varKey: 'power.voltage');
    expect(preflightFrame(_frame([valid]), _role), isEmpty);
    final invalid = valid.copyWith(layer: -1, color: -1, lineWidth: 1024);
    expect(
      preflightFrame(_frame([invalid]), _role).map((i) => i.code),
      unorderedEquals([
        'LAYER_OUT_OF_RANGE',
        'COLOR_OUT_OF_RANGE',
        'LINE_WIDTH_OUT_OF_RANGE',
      ]),
    );
    final warning = preflightDocument(
      _doc([
        _frame([valid.copyWith(lineWidth: 1)]),
      ]),
    );
    expect(
      (warning.passed, warning.errorCount, warning.warningCount),
      (true, 0, 1),
    );
  });

  test('字符包数量与 10Hz 带宽压力分开判定', () {
    List<String> codes(int count, RobotRole2027 role) => preflightFrame(
      _frame(List.generate(count, _text)),
      role,
    ).map((i) => i.code).toList();
    expect(codes(5, _role), isEmpty);
    expect(codes(6, _role), ['BANDWIDTH_PRESSURE']);
    expect(codes(7, _role), ['HIGH_CHAR_PACKET_COUNT', 'BANDWIDTH_PRESSURE']);
    expect(codes(7, RobotRole2027.sentry_7), ['HIGH_CHAR_PACKET_COUNT']);
  });
}
