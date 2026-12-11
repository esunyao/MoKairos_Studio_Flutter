import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/core/files/file_gateway.dart';
import 'package:mokairos/core/services/mkui_engine_gateway.dart';
import 'package:mokairos/core/services/project_coordinator.dart';
import 'package:mokairos/core/state/codegen_provider.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/project_provider.dart';
import 'package:mokairos/core/unsaved_guard/unsaved_guard.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 在读源、写目标和浏览器下载的真实异步边界检查回执。
class _Files extends Fake implements MkFileGateway {
  String? destination = 'target.mkui';
  final archives = <String, Uint8List>{};
  Completer<void>? writeBarrier;
  Completer<PickedMkui?>? openPicker;
  int pickCount = 0;
  String? downloadName;
  bool fail = false;

  @override
  Future<Uint8List?> pickImageBytes() async => null;

  @override
  Future<PickedMkui?> pickOpenMkui() async {
    pickCount++;
    return openPicker?.future;
  }

  @override
  Future<String?> pickSaveMkuiPath(String suggestedName) async => destination;
  @override
  Future<Uint8List> readArchiveBytes(String filePath) async =>
      archives[filePath]!;
  @override
  Future<void> writeArchiveBytesAtomically(
    String filePath,
    Uint8List bytes,
  ) async {
    if (fail) throw StateError('目标写入失败');
    await writeBarrier?.future;
    archives[filePath] = bytes;
  }

  @override
  Future<void> downloadBytes({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) async {
    downloadName = fileName;
    archives[fileName] = bytes;
  }
}

class _Engine extends Fake implements MkuiEngineGateway {
  Uint8List? source;
  String? code;
  String? pendingHistory;
  late OpenedMkuiProject savedProject;

  @override
  Future<String> projectOpenMkuiBytes({
    required Uint8List mkuiBytes,
    required String virtualName,
  }) async => jsonEncode(savedProject);
  @override
  Future<BridgeBytesAndJson> projectSaveMkuiBytes({
    Uint8List? existingMkuiBytes,
    required String virtualName,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  }) async {
    source = existingMkuiBytes;
    code = codegenJson;
    pendingHistory = pendingHistoryJson;
    final doc = MkuiDocument.fromJson(
      jsonDecode(documentJson) as Map<String, dynamic>,
    );
    final receipt = SavedMkuiReceipt(
      filePath: virtualName,
      archiveSizeBytes: 3,
      msgpackBytes: 2,
      manifest: MkuiManifest(
        format: 'mkui',
        appVersion: '1',
        projectId: doc.projectId,
        name: doc.name,
        robotRole: doc.robotRole,
        canvas: const CanvasSpec(
          width: 1920,
          height: 1080,
          origin: 'bottom-left',
        ),
        activeFrameId: doc.activeFrameId,
        commitCount: 0,
        stats: ManifestStats(
          frameCount: doc.frames.length,
          graphicCount: 0,
          textCount: 0,
        ),
        createdAt: doc.createdAt,
        updatedAt: doc.updatedAt,
      ),
    );
    savedProject = OpenedMkuiProject(
      filePath: virtualName,
      manifest: receipt.manifest,
      document: doc,
      history: VersionIndex(),
      archiveSizeBytes: 3,
    );
    return BridgeBytesAndJson(
      bytes: Uint8List.fromList([...(source ?? []), 42]),
      json: jsonEncode(receipt),
    );
  }
}

class _Harness {
  final files = _Files();
  final engine = _Engine();
  late final BuildContext context;
  late final ProviderContainer container;
  ProjectCoordinator get coordinator =>
      container.read(projectCoordinatorProvider);
  Future<void> mount(WidgetTester tester, {bool web = false}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fileGatewayProvider.overrideWithValue(files),
          engineGatewayProvider.overrideWithValue(engine),
          versionWebProvider.overrideWithValue(web),
        ],
        child: MaterialApp(
          theme: MkTheme.light(),
          builder: (_, child) => LiquidGlassScope(
            settings: const MkGlassSettings(mode: MkGlassMode.off),
            child: LiquidGlassHost(child: MkToastHost(child: child!)),
          ),
          home: Builder(
            builder: (ctx) => const SizedBox(key: ValueKey('guard-home')),
          ),
        ),
      ),
    );
    context = tester.element(find.byKey(const ValueKey('guard-home')));
    container = ProviderScope.containerOf(context, listen: false);
  }

  Future<void> open({String? path, Uint8List? bytes}) async {
    final doc = container.read(documentProvider).doc;
    await container
        .read(projectProvider.notifier)
        .markOpened(doc: doc, filePath: path, inMemoryArchiveBytes: bytes);
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('Web 最近工程在保存提示前校验 ID，取消和误选保留脏态，匹配才切换', (tester) async {
    final h = _Harness();
    await h.mount(tester, web: true);
    await h.open(bytes: Uint8List.fromList([1]));
    final incoming = createDocumentFromTemplate(
      StarterTemplateId.batteryGauge,
      projectName: '所选文档',
    );
    final entry = RecentProjectEntry(
      projectId: incoming.projectId,
      name: incoming.name,
      filePath: 'picked.mkui',
      robotRole: incoming.robotRole,
      frameCount: 1,
      graphicCount: 0,
      commitCount: 0,
      updatedAt: '2026-12-11T00:00:00Z',
    );
    await h.container.read(projectProvider.notifier).addRecentProject(entry);
    h.container.read(documentProvider.notifier).updateMeta(name: '未保存的工程');
    final old = h.container.read(documentProvider);
    final previous = h.container.read(projectProvider);
    expect(previous.isDirty, isTrue);
    expect(await h.coordinator.openRecentProject(h.context, entry), isFalse);
    expect(h.files.pickCount, 1);
    await h.engine.projectSaveMkuiBytes(
      virtualName: 'picked.mkui',
      documentJson: jsonEncode(old.doc),
    );
    h.files.openPicker = Completer<PickedMkui?>()
      ..complete(
        PickedMkui(fileName: 'picked.mkui', bytes: Uint8List.fromList([2])),
      );
    final wrong = h.coordinator.openRecentProject(h.context, entry);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(MkUnsavedChangesDialog), findsNothing);
    expect(find.text('所选文件属于其他工程'), findsOneWidget);
    expect(await wrong, isFalse);
    expect(h.container.read(documentProvider), same(old));
    expect(h.container.read(projectProvider), same(previous));
    expect(h.files.downloadName, isNull);
    await h.engine.projectSaveMkuiBytes(
      virtualName: 'picked.mkui',
      documentJson: jsonEncode(incoming),
    );
    final matched = h.coordinator.openRecentProject(h.context, entry);
    await h.choose(tester, '不保存直接打开工程');
    expect(await matched, isTrue);
    expect(h.files.pickCount, 3);
    expect(h.container.read(documentProvider).doc, incoming);
    final project = h.container.read(projectProvider);
    expect(project.virtualFileName, 'picked.mkui');
    expect(project.filePath, isNull);
    expect(project.inMemoryArchiveBytes, [2]);
    expect(project.recentProjects.first.filePath, 'picked.mkui');
  });

  testWidgets('正在选择另一工程时编辑旧文档，迟到的打开结果被丢弃', (tester) async {
    final h = _Harness();
    await h.mount(tester, web: true);
    await h.open(bytes: Uint8List.fromList([1]));
    await h.engine.projectSaveMkuiBytes(
      virtualName: 'other.mkui',
      documentJson: jsonEncode(
        createDocumentFromTemplate(StarterTemplateId.linkStatus),
      ),
    );
    h.files.openPicker = Completer<PickedMkui?>();
    final result = h.coordinator.openProjectByPath(h.context, 'other.mkui');
    h.container.read(documentProvider.notifier).updateMeta(name: '继续编辑旧工程');
    h.files.openPicker!.complete(
      PickedMkui(fileName: 'other.mkui', bytes: Uint8List.fromList([2])),
    );
    expect(await result, isFalse);
    expect(h.container.read(documentProvider).doc.name, '继续编辑旧工程');
    expect(h.container.read(projectProvider).inMemoryArchiveBytes, [1]);
    expect(hasUnsavedChanges(h.container), isTrue);
  });
  testWidgets('未打开时直通；文档干净但代码修改时关闭仍需确认', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    expect(await confirmWindowCloseWithGuard(h.context), isTrue);
    await h.open(bytes: Uint8List.fromList([1]));
    expect(hasUnsavedChanges(h.container), isFalse);
    h.container
        .read(codegenProvider.notifier)
        .overrideBaseTemplate('x.j2', '测试');
    expect(hasUnsavedChanges(h.container), isTrue);
    final first = confirmWindowCloseWithGuard(h.context);
    expect(await confirmWindowCloseWithGuard(h.context), isFalse);
    await h.choose(tester, '取消');
    expect(await first, isFalse);
    expect(hasUnsavedChanges(h.container), isTrue);
    final second = confirmWindowCloseWithGuard(h.context);
    await h.choose(tester, '不保存直接退出');
    expect(await second, isTrue);
  });

  for (final outcome in ['保存成功', '保存取消', '写入失败']) {
    testWidgets('$outcome 决定是否继续导航', (tester) async {
      final h = _Harness();
      await h.mount(tester);
      await h.open();
      if (outcome == '保存取消') h.files.destination = null;
      if (outcome == '写入失败') h.files.fail = true;
      var continued = 0;
      final result = navigateToLaunchpadWithGuard(
        h.context,
        onContinue: () {
          continued++;
        },
      );
      await h.choose(tester, '保存并返回大厅');
      final saved = outcome == '保存成功';
      expect(await result, saved);
      expect(continued, saved ? 1 : 0);
      expect(hasUnsavedChanges(h.container), !saved);
      expect(h.container.read(projectProvider).hasOpenProject, isTrue);
    });
  }

  testWidgets('放弃后取消打开仍保留旧工程；放弃返回大厅才关闭工程', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    await h.open();
    final previous = h.container.read(documentProvider);
    final opened = h.coordinator.openProjectWithDialog(h.context);
    await h.choose(tester, '不保存直接打开工程');
    expect(await opened, isFalse);
    expect(h.container.read(documentProvider), same(previous));
    expect(hasUnsavedChanges(h.container), isTrue);
    final leave = navigateToLaunchpadWithGuard(h.context, onContinue: () {});
    await h.choose(tester, '不保存直接返回大厅');
    expect(await leave, isTrue);
    expect(h.container.read(projectProvider).hasOpenProject, isFalse);
  });

  testWidgets('保存途中再编辑会阻止离开，且不会重复发起写入', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    await h.open();
    h.files.writeBarrier = Completer<void>();
    final close = confirmWindowCloseWithGuard(h.context);
    await h.choose(tester, '保存并退出');
    expect(await h.coordinator.saveCurrentProject(h.context), isFalse);
    h.container.read(documentProvider.notifier).updateMeta(name: '写入期间的修订');
    h.files.writeBarrier!.complete();
    await tester.pumpAndSettle();
    expect(await close, isFalse);
    expect(hasUnsavedChanges(h.container), isTrue);
    expect(h.container.read(documentProvider).doc.name, '写入期间的修订');
  });

  testWidgets('另存以源归档打底，覆盖目标已有内容，提交当前代码', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    final source = Uint8List.fromList([1, 2]);
    h.files.archives['source.mkui'] = source;
    h.files.archives['target.mkui'] = Uint8List.fromList([99]);
    await h.open(path: 'source.mkui');
    await h.container
        .read(codegenProvider.notifier)
        .updateCodeFile('custom.c', 'int value;', syncAst: false);
    expect(
      await h.coordinator.saveCurrentProject(h.context, saveAs: true),
      isTrue,
    );
    expect(h.engine.source, same(source));
    expect(h.files.archives['target.mkui'], [1, 2, 42]);
    expect(h.files.archives['source.mkui'], [1, 2]);
    expect(jsonDecode(h.engine.code!)['codeFiles']['custom.c'], 'int value;');
    expect(h.container.read(projectProvider).filePath, 'target.mkui');
  });

  testWidgets('Web 从当前内存归档保存并下载，保存成功才置净', (tester) async {
    final h = _Harness();
    await h.mount(tester, web: true);
    await h.open(bytes: Uint8List.fromList([7, 8]));
    h.container.read(documentProvider.notifier).updateMeta(name: '遥测');
    expect(await h.coordinator.saveCurrentProject(h.context), isTrue);
    expect(h.files.downloadName, '遥测.mkui');
    expect(h.container.read(projectProvider).inMemoryArchiveBytes, [7, 8, 42]);
    expect(hasUnsavedChanges(h.container), isFalse);
  });
}
