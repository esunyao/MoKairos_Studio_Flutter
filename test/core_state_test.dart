import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokairos/core/services/mkui_engine_gateway.dart';
import 'package:mokairos/core/state/app_prefs_provider.dart';
import 'package:mokairos/core/state/codegen_provider.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/editor_ui_provider.dart';
import 'package:mokairos/core/state/project_provider.dart';
import 'package:mokairos/core/state/simulator_provider.dart';
import 'package:mokairos/core/state/versioning_provider.dart';
import 'package:mokairos/core/storage/prefs_storage.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart' show MkGlassMode, MkGlassSettings;

class _MemoryPrefs implements MkPrefsStorage {
  final values = <String, Object>{};
  @override
  Future<String?> getString(String key) async => values[key] as String?;
  @override
  Future<double?> getDouble(String key) async => values[key] as double?;
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> setDouble(String key, double value) async {
    values[key] = value;
  }
}

class _Engine extends Fake implements MkuiEngineGateway {
  final profiles = <String, CodegenProfile>{};
  Completer<String>? delayedParse;
  @override
  Future<String> codegenLoadPresets() async => jsonEncode([
    {
      'id': 'generic-c',
      'name': 'Generic C',
      'description': 'C',
      'mode': 'api',
      'transportKind': 'payload',
      'profileToml': '',
      'profile': createDefaultProfile().toJson(),
    },
  ]);
  @override
  Future<String> codegenLoadBuiltinBaseLib() async => '{"base.h":"// base"}';
  @override
  Future<String> codegenParseProfile({required String profileToml}) async =>
      jsonEncode(profiles[profileToml]!.toJson());
  @override
  Future<String> codegenParseCodefile({
    required String path,
    required String content,
    required String prefix,
  }) async =>
      delayedParse?.future ??
      jsonEncode({
        'path': path,
        'blocks': [],
        'functions': [],
        'diagnostics': [],
      });
}

void main() {
  late ProviderContainer c;
  late _MemoryPrefs prefs;
  late _Engine engine;
  ProviderContainer openContainer({bool web = false}) {
    final result = ProviderContainer(
      overrides: [
        versionWebProvider.overrideWithValue(web),
        prefsStorageProvider.overrideWithValue(prefs),
        engineGatewayProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(result.dispose);
    return result;
  }

  setUp(() {
    prefs = _MemoryPrefs();
    engine = _Engine();
    c = openContainer();
  });

  test('偏好写入后可由新会话恢复', () async {
    final n = c.read(appPrefsProvider.notifier);
    await n.toggleThemeMode();
    await n.setAuthorName('M4');
    await n.setDefaultPreviewTeam(TeamSide.blue);
    await n.updateGlassSettings(
      const MkGlassSettings(
        mode: MkGlassMode.standard,
        blurScale: 1.25,
        refractionScale: 0.75,
        tintOpacityScale: 1.4,
      ),
    );
    final another = openContainer();
    await another.read(appPrefsProvider.notifier).hydrate();
    final s = another.read(appPrefsProvider);
    expect(s.authorName, 'M4');
    expect(s.defaultPreviewTeam, TeamSide.blue);
    expect(s.themeMode.name, 'light');
    expect(s.glassSettings.mode, MkGlassMode.standard);
    expect(s.glassSettings.blurScale, 1.25);
    expect(s.glassSettings.refractionScale, 0.75);
    expect(s.glassSettings.tintOpacityScale, 1.4);
  });
  test('最近工程按路径去重并持久保留最后 16 项', () async {
    final n = c.read(projectProvider.notifier);
    RecentProjectEntry entry(int i, String name) => RecentProjectEntry(
      projectId: 'p$i',
      name: name,
      filePath: 'projects/$i.mkui',
      robotRole: RobotRole2027.custom,
      frameCount: 1,
      graphicCount: 0,
      commitCount: 0,
      updatedAt: '2026-12-11T00:00:00Z',
    );
    for (var i = 0; i < 18; i++) {
      await n.addRecentProject(entry(i, 'p$i'));
    }
    await n.addRecentProject(entry(4, '重命名'));
    final another = openContainer();
    await another.read(projectProvider.notifier).hydrate();
    final recent = another.read(projectProvider).recentProjects;
    expect(recent.length, 16);
    expect(recent.first.name, '重命名');
    expect(recent.map((e) => e.projectId), [
      'p4',
      for (var i = 17; i >= 2; i--)
        if (i != 4) 'p$i',
    ]);
  });
  test('Web 同名工程按 ID 添加、恢复和独立移除', () async {
    final initial = openContainer(web: true).read(projectProvider.notifier);
    const first = RecentProjectEntry(
      projectId: 'A',
      name: '雷达 A',
      filePath: 'hud.mkui',
      robotRole: RobotRole2027.custom,
      frameCount: 1,
      graphicCount: 0,
      commitCount: 0,
      updatedAt: '2026-12-11T00:00:00Z',
    );
    final second = first.copyWith(projectId: 'B', name: '雷达 B');
    await initial.addRecentProject(first);
    await initial.addRecentProject(second);
    await initial.addRecentProject(first.copyWith(commitCount: 1));
    final restored = openContainer(web: true);
    final recent = restored.read(projectProvider.notifier);
    await recent.hydrate();
    final entries = restored.read(projectProvider).recentProjects;
    expect(entries.map((e) => e.projectId), ['A', 'B']);
    expect(entries.first.commitCount, 1);
    await recent.removeRecentProject(second);
    final last = openContainer(web: true);
    await last.read(projectProvider.notifier).hydrate();
    expect(last.read(projectProvider).recentProjects.single.projectId, 'A');
  });
  test('撤销与重做最多 80 步，回滚可撤销，分支编辑清空重做', () {
    final n = c.read(documentProvider.notifier);
    final original = createDocumentFromTemplate(StarterTemplateId.blank);
    n.loadDocument(original);
    expect(c.read(projectProvider).isDirty, isFalse);
    for (var i = 0; i < 85; i++) {
      n.updateMeta(name: 'v$i');
    }
    expect(c.read(projectProvider).isDirty, isTrue);
    expect(c.read(documentProvider).past.length, maxHistorySteps);
    for (var i = 0; i < 81; i++) {
      n.undo();
    }
    expect(c.read(documentProvider).doc.name, 'v4');
    expect(c.read(documentProvider).future.length, 80);
    for (var i = 0; i < 81; i++) {
      n.redo();
    }
    final latest = c.read(documentProvider).doc;
    expect(latest.name, 'v84');
    n.replaceDocumentFromVersion(original);
    expect(c.read(documentProvider).doc, original);
    n.undo();
    expect(c.read(documentProvider).doc, latest);
    expect(c.read(documentProvider).canRedo, isTrue);
    n.updateMeta(description: 'branch');
    expect(c.read(documentProvider).canRedo, isFalse);
    n.loadDocument(original);
    expect(c.read(documentProvider).canUndo, isFalse);
  });
  test('画面、分组、八类图元与稳定引用', () {
    final n = c.read(documentProvider.notifier);
    MkuiFrame frame() => c.read(documentProvider).activeFrame!;
    final first = frame().id, second = n.addFrame('second');
    final group = n.addGroup('custom');
    n.renameGroup(group, '仪表');
    n.toggleGroupProp(group, GroupProperty.locked);
    expect(frame().groups.last.name, '仪表');
    expect(frame().groups.last.locked, isTrue);
    for (final kind in GraphicKind.values) {
      n.addGraphic(kind, groupId: group);
    }
    final original = frame();
    n.duplicateFrame(second, 'cloned');
    expect(frame().graphics.map((g) => g.kind), GraphicKind.values);
    expect(frame().groups.last.id, isNot(group));
    expect(
      frame().graphics.every((g) => g.groupId == frame().groups.last.id),
      isTrue,
    );
    expect(frame().graphics.first.id, isNot(original.graphics.first.id));
    n.deleteFrame(frame().id);
    n.setActiveFrame(second);
    n.renameFrame(second, '工作画面');
    expect(frame().name, '工作画面');
    n.deleteGroup(group);
    expect(
      frame().graphics.every((g) => g.groupId == frame().groups.single.id),
      isTrue,
    );
    n.deleteFrame(second);
    n.deleteFrame(first);
    expect(frame().id, first);
  });
  test('批量更新、复制、移动、对齐遵守协议且可整步撤销', () {
    final n = c.read(documentProvider.notifier);
    final g = n.addGraphic(
      GraphicKind.rect,
      rmX: 10,
      rmY: 20,
      endRmX: 110,
      endRmY: 80,
    );
    final copy = n.duplicateGraphics([g.id]).single;
    final ids = [g.id, copy.id];
    expect(isValidFigureName(copy.figureName), isTrue);
    expect(copy.figureName, isNot(g.figureName));
    n.updateGraphicsBatch(ids, (g) => g.copyWith(color: 4));
    n.moveGraphicsDelta(ids, 20, 1);
    final before = c.read(documentProvider).doc;
    n.alignGraphics(ids, AlignOperation.left);
    final graphics = c.read(documentProvider).activeFrame!.graphics;
    expect(graphics.map((g) => getGraphicRmBoundingBox(g).minX).toSet(), {30});
    expect(graphics.every((g) => g.color == 4), isTrue);
    n.undo();
    expect(c.read(documentProvider).doc, before);
    expect(
      () => n.updateGraphic(
        copy.id,
        (old) => old.copyWith(figureName: g.figureName),
      ),
      throwsArgumentError,
    );
    expect(c.read(documentProvider).doc, before);
    n.deleteGraphics(ids);
    expect(c.read(documentProvider).activeFrame!.graphics, isEmpty);
    final label = n.addGraphic(GraphicKind.text);
    expect(
      () => n.updateGraphic(
        label.id,
        (g) => (g as TextGraphic).copyWith(text: '测' * 11),
      ),
      throwsArgumentError,
    );
  });
  test('图层隔离、选择与视口独立于文档历史', () {
    final n = c.read(editorUiProvider.notifier);
    n.isolateLayer(3);
    expect(c.read(editorUiProvider).visibleLayers, {3});
    n.isolateLayer(6);
    expect(c.read(editorUiProvider).isolatedLayer, 6);
    n.isolateLayer(6);
    expect(c.read(editorUiProvider).visibleLayers.length, 10);
    n.toggleLayerVisible(4);
    expect(c.read(editorUiProvider).visibleLayers, isNot(contains(4)));
    n.setSelectedIds(['a', 'b', 'a']);
    n.toggleSelection('a');
    n.setPreviewTeam(TeamSide.blue);
    n.setCursorRm((x: 10, y: 20));
    n.setViewport(1.2, 0, 32);
    n.setCursorRm(null);
    final s = c.read(editorUiProvider);
    expect(s.selectedIds, {'b'});
    expect(s.previewTeam, TeamSide.blue);
    expect(s.cursorRm, isNull);
    expect(s.scale, 1.2);
    expect(c.read(projectProvider).isDirty, isFalse);
  });
  test('模拟器保留最新 500 条报文，分次遥测覆写可合并', () {
    final n = c.read(simulatorProvider.notifier);
    EncodedProtocolPacket packet(int i) => buildRefereeUiPacket(
      subCmdId: 0x101,
      senderId: 1,
      receiverId: 0x101,
      seq: i,
      content: Uint8List(15),
      itemCount: 1,
      summary: '#$i',
    );
    n.appendPacketLogs(List.generate(504, packet));
    n.appendPacketLogs([packet(504), packet(505)]);
    final logs = c.read(simulatorProvider).packetLogs;
    expect(logs.length, 500);
    expect(logs.first.summary, '#505');
    expect(logs.last.summary, '#6');
    n.setGraphicOverride('a', TelemetryOverride(value: 5));
    n.setGraphicOverride('a', TelemetryOverride(visible: false));
    expect(c.read(simulatorProvider).overrides['a']!.value, 5);
    expect(c.read(simulatorProvider).overrides['a']!.visible, isFalse);
    n.clearPacketLogs();
    expect(c.read(simulatorProvider).packetLogs, isEmpty);
    expect(logs.length, 500);
  });
  test('代码包经过 Profile、Flow、Codefile 和模板覆写后无损往返', () async {
    final n = c.read(codegenProvider.notifier);
    await n.bootstrapMetadata();
    expect(c.read(codegenProvider).builtinPresets.single.id, 'generic-c');
    expect(c.read(codegenProvider).builtinBaseTemplates, contains('base.h'));
    n.ensureFlowExists('screen');
    n.updateFlowGraph(
      'screen',
      const FlowGraph(
        nodes: [FlowNode(id: 'n', kind: 'constant')],
      ),
    );
    n.updateProfile((p) => p.copyWith(prefix: 'custom_ui'));
    await n.updateCodeFile('panel.c', 'int panel;');
    n.deleteCodeFile('nodes.c');
    n.overrideBaseTemplate('base.h', '#define TEST 1');
    final bundle = n.toBundle();
    final profile = c.read(codegenProvider).profile;
    expect(c.read(codegenProvider).isDirty, isTrue);
    n.markSaved();
    expect(c.read(codegenProvider).isDirty, isFalse);
    engine.profiles[bundle.profileToml] = profile;
    n.resetToDefault();
    await n.loadFromArchive(bundle);
    expect(n.toBundle(), bundle);
    final s = c.read(codegenProvider);
    expect(s.profile.toJson(), profile.toJson());
    expect(s.parsedFiles.keys, ['panel.c']);
    expect(s.isDirty, isFalse);
    n.deleteFlowGraph('main');
    expect(c.read(codegenProvider).activeFlowId, 'screen');
    n.resetBaseTemplate('base.h');
    expect(n.toBundle().libOverrides, isEmpty);
    final empty = CodegenBundle(
      profileToml: '',
      libOverrides: {'base.h': '// only'},
    );
    await n.loadFromArchive(empty);
    expect(n.toBundle(), empty);
  });
  test('准备归档不发布状态，切换、重复应用和中途编辑均使旧结果失效', () async {
    final n = c.read(codegenProvider.notifier);
    final original = c.read(codegenProvider);
    final first = await n.prepareArchive(
      CodegenBundle(profileToml: '', codeFiles: {'a.c': 'int a;'}),
    );
    final second = await n.prepareArchive(
      CodegenBundle(profileToml: '', codeFiles: {'b.c': 'int b;'}),
    );
    expect(c.read(codegenProvider), same(original));
    expect(() => n.applyArchive(first), throwsStateError);
    n.applyArchive(second);
    expect(n.toBundle().codeFiles.keys, ['b.c']);
    expect(() => n.applyArchive(second), throwsStateError);
    final pending = await n.prepareArchive(null);
    await n.updateCodeFile('local.c', 'int local;');
    expect(() => n.applyArchive(pending), throwsStateError);
    expect(n.toBundle().codeFiles, contains('local.c'));
  });

  test('保存 Flow 与嵌套参数后，外部修改不能改变已发布的配置', () {
    final n = c.read(codegenProvider.notifier);
    final params = <String, dynamic>{
      'values': [10, 20],
    };
    final nodes = [FlowNode(id: 'battery', kind: 'constant', params: params)];
    n.updateFlowGraph('meter', FlowGraph(nodes: nodes));
    final snapshot = c.read(codegenProvider);
    final originalToml = snapshot.profileToml;
    nodes.clear();
    (params['values'] as List).clear();
    final graph = snapshot.profile.flows['meter']!;
    expect(graph.nodes.single.params, {
      'values': [10, 20],
    });
    expect(graph.nodes.clear, throwsUnsupportedError);
    expect(serializeProfileToToml(snapshot.profile), originalToml);
  });

  test('归档解析失败保留原工程与编辑脏态', () async {
    final n = c.read(codegenProvider.notifier);
    await n.updateCodeFile('keep.c', 'int keep;');
    final original = c.read(codegenProvider);
    await expectLater(
      n.loadFromArchive(CodegenBundle(profileToml: 'invalid')),
      throwsA(anything),
    );
    expect(c.read(codegenProvider), same(original));
    expect(c.read(codegenProvider).isDirty, isTrue);
  });

  test('工程重置后晚到的文件解析结果不进入新会话', () async {
    final n = c.read(codegenProvider.notifier);
    engine.delayedParse = Completer<String>();
    final parse = n.updateCodeFile('old.c', 'int old;');
    n.resetToDefault();
    engine.delayedParse!.complete(
      '{"path":"old.c","blocks":[],"functions":[],"diagnostics":[]}',
    );
    await parse;
    expect(c.read(codegenProvider).parsedFiles, isEmpty);
    expect(c.read(codegenProvider).isDirty, isFalse);
  });
}
