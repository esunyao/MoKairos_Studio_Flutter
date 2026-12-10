import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

// 直接核验模块契约，测试入口独立于包的公共导出。
// ignore: avoid_relative_lib_imports
import '../lib/src/protocol/constants.dart';
// ignore: avoid_relative_lib_imports
import '../lib/src/protocol/models.dart';

Map<String, dynamic> _wire(Map<String, dynamic> value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;

const _text = TextGraphic(
  id: 't',
  groupId: 'g',
  figureName: 'TXT',
  displayName: '链路',
  dynamic: true,
  varKey: 'link.status',
  x: 20,
  y: 30,
  fontSize: 18,
  text: '在线',
);
final _frame = MkuiFrame(
  id: 'f',
  name: '面板',
  groups: [const MkuiGroup(id: 'g', name: '状态')],
  graphics: [_text],
);
final _doc = MkuiDocument(
  projectId: 'p',
  name: '遥测',
  robotRole: RobotRole2027.custom,
  activeFrameId: 'f',
  frames: [_frame],
  createdAt: '2026-12-10',
  updatedAt: '2026-12-10',
);
const _manifest = MkuiManifest(
  format: 'mkui',
  schemaVersion: 1,
  appVersion: '1',
  projectId: 'p',
  name: '遥测',
  robotRole: RobotRole2027.custom,
  canvas: CanvasSpec(width: 1920, height: 1080, origin: 'bottom-left'),
  activeFrameId: 'f',
  commitCount: 0,
  stats: ManifestStats(frameCount: 1, graphicCount: 1, textCount: 1),
  createdAt: '2026-12-10',
  updatedAt: '2026-12-10',
);

void main() {
  test('共享 Rust 图元样例逐字段往返并覆盖全部八种类型', () {
    const path =
        'rust/crates/mokairos-codegen/tests/fixtures/protocol-vectors.json';
    final fixture = [
      File(path),
      File('../../$path'),
    ].firstWhere((f) => f.existsSync());
    final vectors =
        jsonDecode(fixture.readAsStringSync())['figureVectors'] as List;
    final kinds = <GraphicKind>{};
    for (final vector in vectors) {
      final raw = vector['graphic'] as Map<String, dynamic>;
      final g = MkuiGraphic.fromJson(raw);
      kinds.add(g.kind);
      expect(g.toJson(), raw, reason: vector['name'] as String);
      final copy = g.copyWith();
      expect(copy, g);
      expect(copy.hashCode, g.hashCode);
      expect(g.copyWith(dynamic: !g.dynamic).dynamic, !g.dynamic);
    }
    expect(kinds, GraphicKind.values.toSet());
  });

  test('所有角色的 wire 值、客户端地址与预算可独立读取', () {
    expect(
      robotRoles2027.map((meta) => meta.role),
      unorderedEquals(RobotRole2027.values),
    );
    expect(RobotRole2027.infantry_3.jsonValue, 'infantry_3');
    for (final role in RobotRole2027.values) {
      expect(RobotRole2027.fromJson(role.jsonValue), role);
      final doc = _doc.copyWith(robotRole: role);
      expect(doc.toJson()['robotRole'], role.jsonValue);
      expect(MkuiDocument.fromJson(_wire(doc.toJson())), doc);
      for (final team in TeamSide.values) {
        final ids = deriveRobotAndClientIds(role, team);
        expect(ids.robotId, isNot(isIn([2, 102])));
        expect(
          ids.clientId,
          role == RobotRole2027.sentry_7 ? null : 0x100 + ids.robotId,
        );
        expect(
          ids.bandwidthLimit,
          role == RobotRole2027.sentry_7 ? 5120 : 3720,
        );
      }
    }
  });

  test('固定色板、图元编号与整帧长度符合契约', () {
    expect(rmProtocolColors, hasLength(9));
    expect(getProtocolColorHex(0, TeamSide.blue), '#00A8FF');
    expect(getProtocolColorHex(0, TeamSide.red), '#FF3B30');
    expect(getProtocolColorHex(-1, TeamSide.red), '#FFFFFF');
    expect(
      GraphicKind.values.map((kind) => kind.protocolCode),
      List.generate(8, (i) => i),
    );
    expect(GraphicKind.intValue.jsonValue, 'int');
    expect(
      [
        PacketTotalBytes.deleteLayer,
        PacketTotalBytes.graphic1,
        PacketTotalBytes.graphic2,
        PacketTotalBytes.graphic5,
        PacketTotalBytes.graphic7,
        PacketTotalBytes.character,
      ],
      [17, 30, 45, 90, 120, 60],
    );
  });

  test('图元复制可清除变量键，并保留其余字段和具体子类型', () {
    expect(_text.copyWith().varKey, 'link.status');
    final cleared = _text.copyWith(varKey: null, text: '离线');
    expect(cleared.toJson().containsKey('varKey'), isFalse);
    expect(cleared.text, '离线');
    expect(cleared.dynamic, isTrue);
    expect(cleared, _text.copyWith(text: '离线', varKey: null));
    expect(cleared, isNot(_text));
    expect(
      () => MkuiGraphic.fromJson({..._text.toJson(), 'kind': 'unknown'}),
      throwsFormatException,
    );
    expect(() => LineGraphic.fromJson(_text.toJson()), throwsFormatException);
  });

  test('文档快照隔离输入列表与返回的 JSON，画面顺序参与比较', () {
    final input = [_frame, _frame.copyWith(id: 'f2')];
    final doc = _doc.copyWith(frames: input);
    input.clear();
    expect(doc.frames, hasLength(2));
    expect(() => doc.frames.clear(), throwsUnsupportedError);
    (doc.toJson()['frames'] as List).clear();
    expect(doc.frames, hasLength(2));
    final restored = MkuiDocument.fromJson(_wire(doc.toJson()));
    expect({doc}.contains(restored), isTrue);
    expect(doc.copyWith(frames: doc.frames.reversed.toList()), isNot(doc));
  });

  test('归档清单、版本与打开回执保留各自的空值约定', () {
    const commit = VersionCommitEntry(
      commitId: 'v1',
      message: '保存',
      author: '作者',
      createdAt: 'now',
      sha256: 'digest',
      frameCount: 1,
      graphicCount: 1,
      textCount: 1,
    );
    final history = VersionIndex(headCommitId: 'v1', commits: [commit]);
    final opened = OpenedMkuiProject(
      filePath: '遥测.mkui',
      manifest: _manifest,
      document: _doc,
      history: history,
      archiveSizeBytes: 512,
    );
    expect(commit.toJson(), containsPair('parentId', null));
    expect(commit.toJson(), containsPair('versionTag', null));
    expect(_manifest.toJson(), containsPair('headCommitId', null));
    expect(history.copyWith(headCommitId: null).headCommitId, isNull);
    expect(opened.toJson().containsKey('codegen'), isFalse);
    final bundle = CodegenBundle.fromJson({'profileToml': 'schema = 1'});
    expect(bundle.toJson(), {
      'profileToml': 'schema = 1',
      'codeFiles': {},
      'libOverrides': {},
    });
    final bundled = opened.copyWith(codegen: bundle);
    expect(OpenedMkuiProject.fromJson(_wire(bundled.toJson())), bundled);
    expect(bundled.copyWith(codegen: null), opened);
    final receipt = SavedMkuiReceipt(
      filePath: opened.filePath,
      manifest: _manifest,
      archiveSizeBytes: 512,
      msgpackBytes: 200,
    );
    expect(SavedMkuiReceipt.fromJson(_wire(receipt.toJson())), receipt);
    const recent = RecentProjectEntry(
      projectId: 'p',
      name: '遥测',
      filePath: '遥测.mkui',
      robotRole: RobotRole2027.custom,
      frameCount: 1,
      graphicCount: 1,
      commitCount: 0,
      updatedAt: 'now',
    );
    expect(RecentProjectEntry.fromJson(_wire(recent.toJson())), recent);
  });

  test('代码映射隔离输入，键顺序不影响相等性和哈希', () {
    final files = {'b.h': 'b', 'a.h': 'a'};
    final bundle = CodegenBundle(profileToml: '', codeFiles: files);
    files.clear();
    final copy = bundle.copyWith(codeFiles: {'a.h': 'a', 'b.h': 'b'});
    expect(copy, bundle);
    expect(copy.hashCode, bundle.hashCode);
    expect(() => bundle.codeFiles.clear(), throwsUnsupportedError);
  });

  test('Rust 预检报告保留可空定位与严重程度', () {
    final raw = {
      'passed': false,
      'errorCount': 1,
      'warningCount': 0,
      'issues': [
        {
          'id': 'i',
          'severity': 'error',
          'code': 'ORPHAN_GROUP',
          'message': '分组缺失',
          'detail': null,
          'frameId': 'f',
          'graphicId': 't',
        },
      ],
    };
    final report = PreflightReport.fromJson(raw);
    expect(report.issues.single.severity, PreflightSeverity.error);
    expect(report.toJson(), raw);
    expect(report.copyWith(), report);
    expect(
      report.issues.single.copyWith(graphicId: null).toJson(),
      containsPair('graphicId', null),
    );
  });

  test('遥测带宽预算保留整数字节计数、刷新率和小数占比', () {
    final raw = {
      'frameId': 'f',
      'frameName': '面板',
      'totalGraphics': 1,
      'shapeCount': 0,
      'textCount': 1,
      'dynamicCount': 1,
      'graphicPacketCount': 0,
      'charPacketCount': 1,
      'totalPacketCount': 1,
      'fullRefreshBytes': 60,
      'dynamicRefreshBytes': 60,
      'bandwidthLimitBytesPerSec': 3720,
      'estimatedRefreshHz': 30,
      'bandwidthRatioAt10Hz': 0.16,
      'slices': [
        {
          'groupId': 'g',
          'groupName': '状态',
          'subCmdId': 272,
          'itemCount': 1,
          'packetBytes': 60,
          'dynamicCount': 1,
        },
      ],
    };
    final report = PacketBudgetReport.fromJson(raw);
    expect(report.toJson(), raw);
    expect(report.slices.single.subCmdId, 0x0110);
    expect(report.copyWith(), report);
  });

  test('Diff 保持字段展示值、顺序与可选名称', () {
    final raw = {
      'frameDiffs': [
        {'kind': 'added', 'frameId': 'f', 'afterName': '面板'},
      ],
      'graphicDiffs': [
        {
          'kind': 'modified',
          'frameId': 'f',
          'frameName': '面板',
          'graphicId': 't',
          'displayName': '链路',
          'figureName': 'TXT',
          'graphicKind': 'text',
          'changes': [
            {'field': 'text', 'label': '文本内容', 'before': '在线', 'after': '离线'},
          ],
        },
      ],
      'addedCount': 0,
      'removedCount': 0,
      'modifiedCount': 1,
    };
    final diff = DocumentDiff.fromJson(raw);
    expect(diff.toJson(), raw);
    expect(diff.graphicDiffs.single.graphicKind, GraphicKind.text);
    expect(
      diff.frameDiffs.single
          .copyWith(afterName: null)
          .toJson()
          .containsKey('afterName'),
      isFalse,
    );
    expect(DocumentDiff.fromJson(_wire(diff.toJson())).hashCode, diff.hashCode);
    expect(
      () => diff.graphicDiffs.single.changes.clear(),
      throwsUnsupportedError,
    );
  });
}
