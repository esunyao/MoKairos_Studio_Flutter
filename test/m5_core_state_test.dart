import 'dart:typed_data';

// file_selector 的平台替身让桌面和 Web 测试都能直接返回内存文件。
// ignore: depend_on_referenced_packages
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokairos/core/files/file_gateway.dart';
import 'package:mokairos/core/services/mkui_engine_gateway.dart';
import 'package:mokairos/core/state/document_diagnostics_provider.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/editor_ui_provider.dart';
import 'package:mokairos/core/state/project_provider.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

class _ImageSelector extends FileSelectorPlatform {
  XFile? selection;
  List<XTypeGroup>? filters;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    filters = acceptedTypeGroups;
    return selection;
  }
}

class _Engine extends Fake implements MkuiEngineGateway {}

void main() {
  late ProviderContainer container;
  late DocumentNotifier document;
  DocumentState state() => container.read(documentProvider);
  DocumentDiagnostics diagnostics() =>
      container.read(documentDiagnosticsProvider);

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    document = container.read(documentProvider.notifier);
  });

  test('联合包围盒整体居中，忽略无效选区并整步撤销与重做', () {
    final a = document.addGraphic(
      GraphicKind.rect,
      rmX: 100,
      rmY: 200,
      endRmX: 200,
      endRmY: 260,
    );
    final b = document.addGraphic(
      GraphicKind.line,
      rmX: 400,
      rmY: 340,
      endRmX: 360,
      endRmY: 300,
    );
    final other = document.addGraphic(GraphicKind.text);
    final before = state();
    document.alignGraphicsToCanvasCenter(['missing']);
    expect(state(), same(before));
    document.alignGraphicsToCanvasCenter([a.id, b.id, b.id]);
    final after = state();
    expect(after.past.length, before.past.length + 1);
    expect(after.activeFrame!.graphics, [
      translateGraphicRm(a, 710, 270),
      translateGraphicRm(b, 710, 270),
      other,
    ]);
    document.alignGraphicsToCanvasCenter([a.id, b.id]);
    expect(state(), same(after));
    document.undo();
    expect(state().doc, before.doc);
    document.redo();
    expect(state().doc, after.doc);
  });

  test('粘贴读取已删除原件的快照，保留分组并避免同批及目标短名冲突', () {
    final group = document.addGroup('HUD');
    final a = document.addGraphic(GraphicKind.rect, groupId: group);
    document.addGraphic(GraphicKind.text);
    final ui = container.read(editorUiProvider.notifier);
    ui.setClipboard([a, a]);
    document.deleteGraphics([a.id]);
    final before = state();
    expect(document.pasteGraphics([]), isEmpty);
    expect(state(), same(before));
    final copies = document.pasteGraphics(
      container.read(editorUiProvider).clipboard,
    );
    final graphics = state().activeFrame!.graphics;
    expect(graphics, [...before.activeFrame!.graphics, ...copies]);
    expect(graphics.map((g) => g.id).toSet().length, 3);
    expect(graphics.map((g) => g.figureName).toSet().length, 3);
    for (final g in copies) {
      expect(g.id, isNot(a.id));
      expect(isValidFigureName(g.figureName), isTrue);
      expect(g.groupId, group);
      expect(
        getGraphicRmBoundingBox(g),
        getGraphicRmBoundingBox(translateGraphicRm(a, 24, -24)),
      );
    }
    expect(state().past.length, before.past.length + 1);
    document.undo();
    expect(state().doc, before.doc);
    document.redo();
    expect(state().activeFrame!.graphics, graphics);
  });

  test('跨画面粘贴回退首组，缺少分组时在同一撤销步骤内补组', () {
    final a = document.addGraphic(GraphicKind.intValue);
    final source = state().activeFrame!;
    document.addFrame('Target');
    final target = state().activeFrame!;
    expect(document.pasteGraphics([a]).single.groupId, target.groups.first.id);
    expect(state().doc.frames.first, source);
    document.loadDocument(
      state().doc.copyWith(frames: [target.copyWith(groups: [])]),
    );
    final before = state().doc;
    final copy = document.pasteGraphics([a]).single;
    expect(copy.groupId, state().activeFrame!.groups.single.id);
    document.undo();
    expect(state().doc, before);
  });

  test('图层过滤与只读底图快照只随编辑会话变化', () {
    final ui = container.read(editorUiProvider.notifier);
    EditorUiState view() => container.read(editorUiProvider);
    final before = state();
    final layers = {4};
    ui.setVisibleLayers(layers);
    layers.add(7);
    expect(view().visibleLayers, {4});
    expect(view().isolatedLayer, 4);
    ui.setVisibleLayers(layers);
    expect(view().isolatedLayer, isNull);
    ui.setVisibleLayers({});
    expect(view().visibleLayers, isEmpty);
    expect(view().isolatedLayer, isNull);
    expect(() => ui.setVisibleLayers({10}), throwsRangeError);
    expect(view().visibleLayers, isEmpty);
    final bytes = Uint8List.fromList([1, 2, 3]);
    ui.setCustomBackgroundBytes(bytes);
    bytes[0] = 9;
    final snapshot = view().customBackgroundBytes!;
    expect(snapshot, [1, 2, 3]);
    expect(() => snapshot[0] = 9, throwsUnsupportedError);
    ui.toggleBackground();
    expect(view().customBackgroundBytes, same(snapshot));
    final another = ProviderContainer();
    addTearDown(another.dispose);
    expect(another.read(editorUiProvider).customBackgroundBytes, isNull);
    ui.setCustomBackgroundBytes(null);
    expect(view().customBackgroundBytes, isNull);
    expect(state(), same(before));
    expect(container.read(projectProvider).isDirty, isFalse);
  });

  test('诊断跟随活动画面、工程角色与撤销；遗漏活动 ID 时回退首画面', () {
    final line = document.addGraphic(GraphicKind.line);
    final invalid = state().activeFrame!.copyWith(
      graphics: [line.copyWith(lineWidth: 1, color: 10)],
    );
    document.loadDocument(
      state().doc.copyWith(activeFrameId: 'missing', frames: [invalid]),
    );
    final result = diagnostics();
    expect(result.activeFrame, invalid);
    expect(
      result.budget,
      calculatePacketBudget(invalid, state().doc.robotRole),
    );
    expect(result.issues, preflightFrame(invalid, state().doc.robotRole));
    expect(result.errorCount, 1);
    expect(result.warningCount, 1);
    expect(result.issues.clear, throwsUnsupportedError);
    container.read(editorUiProvider.notifier).setVisibleLayers({});
    expect(diagnostics(), same(result));
    document.updateMeta(robotRole: RobotRole2027.sentry_7);
    expect(diagnostics().budget.bandwidthLimitBytesPerSec, 5120);
    final secondId = document.addFrame('Empty');
    expect(diagnostics().activeFrame.id, secondId);
    expect(diagnostics().budget.totalGraphics, 0);
    expect(diagnostics().issues, isEmpty);
    document.undo();
    expect(diagnostics().activeFrame, invalid);
    expect(diagnostics().budget.totalGraphics, 1);
  });

  test('底图选择器传递四种文件后缀，取消返回空，选择后返回原始字节', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final original = FileSelectorPlatform.instance;
    final selector = _ImageSelector();
    FileSelectorPlatform.instance = selector;
    addTearDown(() => FileSelectorPlatform.instance = original);
    final gateway = FileSelectorGateway(_Engine());
    expect(await gateway.pickImageBytes(), isNull);
    expect(selector.filters!.single.extensions, ['png', 'jpg', 'jpeg', 'webp']);
    selector.selection = XFile.fromData(
      Uint8List.fromList([0, 127, 255]),
      name: '测试.webp',
    );
    expect(await gateway.pickImageBytes(), [0, 127, 255]);
  });
}
