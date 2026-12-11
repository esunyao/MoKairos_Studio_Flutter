import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File;
import 'dart:typed_data';

import 'package:flutter/services.dart' show LogicalKeyboardKey, TextInputAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/core/files/file_gateway.dart';
import 'package:mokairos/core/services/mkui_engine_gateway.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/project_provider.dart';
import 'package:mokairos/core/state/shell_ui_provider.dart';
import 'package:mokairos/core/state/versioning_provider.dart';
import 'package:mokairos/core/storage/prefs_storage.dart';
import 'package:mokairos/features/version_control/version_drawer.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 桥接替身按输入归档区分历史，错误地复用旧字节会丢失前序提交。
class _Engine extends Fake implements MkuiEngineGateway {
  var seq = 0;
  final archives = <int, VersionIndex>{0: VersionIndex()};
  final snapshots = <String, String>{};
  final calls = <String>[];
  VersionIndex disk = VersionIndex();
  Completer<void>? gate;
  bool fail = false;

  VersionIndex append(
    VersionIndex previous,
    String json,
    String message,
    String? tag,
    String? author,
  ) {
    final doc = MkuiDocument.fromJson(jsonDecode(json) as Map<String, dynamic>);
    final id = 'c_${++seq}';
    snapshots[id] = json;
    final entry = VersionCommitEntry(
      commitId: id,
      parentId: previous.headCommitId,
      author: author!,
      message: message,
      versionTag: tag,
      sha256: 'abcdef0123456789',
      createdAt: '2026-12-11T00:00:00Z',
      frameCount: doc.frames.length,
      graphicCount: doc.frames.expand((f) => f.graphics).length,
      textCount: 0,
    );
    return VersionIndex(
      headCommitId: id,
      commits: [...previous.commits, entry],
    );
  }

  @override
  Future<BridgeBytesAndJson> projectSaveMkuiBytes({
    Uint8List? existingMkuiBytes,
    required String virtualName,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  }) async {
    calls.add('base');
    return BridgeBytesAndJson(bytes: Uint8List.fromList([0]), json: '{}');
  }

  @override
  Future<BridgeBytesAndJson> versionCommitBytes({
    required Uint8List existingMkuiBytes,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  }) async {
    calls.add('bytes.commit');
    await gate?.future;
    if (fail) throw StateError('测试写入失败');
    final index = append(
      archives[existingMkuiBytes.single]!,
      documentJson,
      message,
      versionTag,
      author,
    );
    archives[seq] = index;
    return BridgeBytesAndJson(
      bytes: Uint8List.fromList([seq]),
      json: jsonEncode(index),
    );
  }

  @override
  Future<String> versionListBytes({required Uint8List mkuiBytes}) async {
    calls.add('bytes.list');
    return jsonEncode(archives[mkuiBytes.single]);
  }

  @override
  Future<String> versionLoadSnapshotBytes({
    required Uint8List mkuiBytes,
    required String commitId,
  }) async {
    calls.add('bytes.load');
    expect(
      archives[mkuiBytes.single]!.commits.map((e) => e.commitId),
      contains(commitId),
    );
    return snapshots[commitId]!;
  }

  @override
  Future<Uint8List> versionExportCommitBytes({
    required Uint8List sourceMkuiBytes,
    required String commitId,
  }) async {
    calls.add('bytes.export:$commitId');
    return Uint8List.fromList(utf8.encode(snapshots[commitId]!));
  }

  @override
  Future<String> versionList({required String filePath}) async {
    calls.add('path.list:$filePath');
    return jsonEncode(disk);
  }

  @override
  Future<String> versionCommit({
    required String filePath,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  }) async {
    calls.add('path.commit:$filePath');
    disk = append(disk, documentJson, message, versionTag, author);
    return jsonEncode(disk);
  }

  @override
  Future<String> versionLoadSnapshot({
    required String filePath,
    required String commitId,
  }) async {
    calls.add('path.load:$commitId');
    return snapshots[commitId]!;
  }

  @override
  Future<void> versionExportCommit({
    required String sourcePath,
    required String targetPath,
    required String commitId,
  }) async {
    calls.add('path.export:$sourcePath:$targetPath:$commitId');
  }
}

class _Files extends Fake implements MkFileGateway {
  String? destination;
  String? downloadedName;
  Uint8List? downloadedBytes;
  @override
  Future<Uint8List?> pickImageBytes() async => null;
  @override
  Future<String?> pickSaveMkuiPath(String suggestedName) async => destination;
  @override
  Future<void> downloadBytes({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) async {
    downloadedName = fileName;
    downloadedBytes = bytes;
  }
}

class _Prefs extends Fake implements MkPrefsStorage {
  @override
  Future<String?> getString(String key) async => null;
  @override
  Future<void> setString(String key, String value) async {}
}

void main() {
  test('桌面真实归档保护回滚后重新列出 HEAD，并核对工作区、撤销和导出', () async {
    const engine = FrbMkuiEngineGateway();
    final files = _Files();
    final container = ProviderContainer(
      overrides: [
        fileGatewayProvider.overrideWithValue(files),
        prefsStorageProvider.overrideWithValue(_Prefs()),
      ],
    );
    addTearDown(container.dispose);
    final root = await Directory('build/m4-validation').create(recursive: true);
    final folder = await root.createTemp('desktop-rollback-');
    addTearDown(() => folder.delete(recursive: true));
    final source = File('${folder.path}/原工程.mkui').absolute.path;
    final doc = createDocumentFromTemplate(StarterTemplateId.batteryGauge);
    final editor = container.read(documentProvider.notifier);
    editor.loadDocument(doc);
    await engine.projectSaveMkui(
      filePath: source,
      documentJson: jsonEncode(doc),
    );
    await container
        .read(projectProvider.notifier)
        .markOpened(doc: doc, filePath: source);
    final versions = container.read(versioningProvider.notifier);
    await versions.commitSnapshot(message: '已保存基线', versionTag: 'v1');
    final first = container.read(versioningProvider).index.headCommitId!;
    final onDisk = VersionIndex.fromJson(
      jsonDecode(await engine.versionList(filePath: source))
          as Map<String, dynamic>,
    );
    final project = container.read(projectProvider);
    expect(project.isDirty, isFalse);
    final card = project.recentProjects.single;
    expect(card.filePath, source);
    expect(card.commitCount, 1);
    expect(card.commitCount, onDisk.commits.length);
    expect(card.headCommitId, onDisk.headCommitId);
    editor.addGraphic(GraphicKind.circle);
    final modified = container.read(documentProvider).doc;
    await versions.selectCompareCommit(first);
    await versions.rollback();
    expect(container.read(documentProvider).doc, doc);
    expect(container.read(projectProvider).isDirty, isTrue);
    await versions.refreshFromArchive();
    final state = container.read(versioningProvider);
    expect(state.selectedCompareCommitId, first);
    expect(state.compareDocument, doc);
    expect(state.index.commits.map((entry) => entry.commitId), [
      first,
      state.index.headCommitId,
    ]);
    final backup = state.index.commits.last;
    expect(backup.parentId, first);
    expect(backup.message, contains('保护备份'));
    final json = await engine.versionLoadSnapshot(
      filePath: source,
      commitId: backup.commitId,
    );
    expect(
      MkuiDocument.fromJson(jsonDecode(json) as Map<String, dynamic>),
      modified,
    );
    editor.undo();
    expect(container.read(documentProvider).doc, modified);
    files.destination = '${folder.path}/基线.mkui';
    expect(await versions.exportSnapshotAsMkui(first), isTrue);
    final exported = OpenedMkuiProject.fromJson(
      jsonDecode(await engine.projectOpenMkui(filePath: files.destination!))
          as Map<String, dynamic>,
    );
    expect(exported.document, doc);
    expect(exported.history.commits.single.commitId, first);
  }, testOn: 'windows');

  test('真实引擎将两个草稿快照首次打包，重新打开后保留索引、摘要及快照内容', () async {
    const engine = FrbMkuiEngineGateway();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final original = createDocumentFromTemplate(StarterTemplateId.batteryGauge);
    final document = container.read(documentProvider.notifier);
    document.loadDocument(original);
    await container.read(projectProvider.notifier).markOpened(doc: original);
    final versions = container.read(versioningProvider.notifier);
    await versions.commitSnapshot(message: '原始草稿', versionTag: 'v1');
    document.updateMeta(name: '修改后的草稿');
    final updated = container.read(documentProvider).doc;
    await versions.commitSnapshot(message: '修改草稿', versionTag: 'v2');
    final history = container.read(versioningProvider).index;
    final saved = await engine.projectSaveMkuiBytes(
      virtualName: '首次保存.mkui',
      documentJson: jsonEncode(updated),
      pendingHistoryJson: versions.pendingHistoryJson,
    );
    final reopened = VersionIndex.fromJson(
      jsonDecode(await engine.versionListBytes(mkuiBytes: saved.bytes))
          as Map<String, dynamic>,
    );
    expect(reopened, history);
    expect(reopened.commits.last.parentId, reopened.commits.first.commitId);
    for (final (entry, expected) in [
      (reopened.commits.first, original),
      (reopened.commits.last, updated),
    ]) {
      expect(entry.sha256, matches(RegExp(r'^[a-f0-9]{64}$')));
      final snapshot = await engine.versionLoadSnapshotBytes(
        mkuiBytes: saved.bytes,
        commitId: entry.commitId,
      );
      expect(
        MkuiDocument.fromJson(jsonDecode(snapshot) as Map<String, dynamic>),
        expected,
      );
    }
    versions.setVersionHistory(reopened);
    expect(versions.pendingHistoryJson, isNull);
  }, testOn: 'windows');

  late ProviderContainer container;
  late MkuiDocument base;
  late _Engine engine;
  late _Files files;

  Future<void> start({bool web = false, String? path}) async {
    engine = _Engine();
    files = _Files();
    container = ProviderContainer(
      overrides: [
        engineGatewayProvider.overrideWithValue(engine),
        fileGatewayProvider.overrideWithValue(files),
        versionWebProvider.overrideWithValue(web),
        prefsStorageProvider.overrideWithValue(_Prefs()),
      ],
    );
    addTearDown(container.dispose);
    base = createDocumentFromTemplate(
      StarterTemplateId.batteryGauge,
      projectName: '仪表',
    );
    container.read(documentProvider.notifier).loadDocument(base);
    await container
        .read(projectProvider.notifier)
        .markOpened(doc: base, filePath: path);
    container.read(shellUiProvider.notifier).setVersionDrawerOpen(true);
  }

  Future<void> mount(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1024, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: MkTheme.light(),
          home: LiquidGlassScope(
            settings: const MkGlassSettings(mode: MkGlassMode.off),
            child: MkToastHost(
              child: Scaffold(
                body: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(
                      LogicalKeyboardKey.keyZ,
                      control: true,
                    ): container
                        .read(documentProvider.notifier)
                        .undo,
                  },
                  child: Consumer(
                    builder: (_, ref, _) =>
                        ref.watch(shellUiProvider).versionDrawerOpen
                        ? const VersionDrawer()
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('草稿回车提交、实时增改删明细、保护回滚及 Ctrl+Z', (tester) async {
    await start();
    await mount(tester);
    expect(find.text('草稿暂存'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'v1.2');
    await tester.enterText(find.byType(TextField).last, '仪表基线');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('1 提交'), findsOneWidget);
    await tap(tester, '仪表基线');
    expect(find.text('画面与图元完全一致'), findsOneWidget);
    final edit = container.read(documentProvider.notifier);
    final frame = base.frames.first;
    edit.renameFrame(frame.id, '仪表页');
    edit.updateGraphic(
      frame.graphics.first.id,
      (g) => (g as TextGraphic).copyWith(text: '余量'),
    );
    edit.deleteGraphics([frame.graphics.last.id]);
    final added = edit.addGraphic(GraphicKind.circle);
    final modified = container.read(documentProvider).doc;
    await tester.pump();
    for (final label in [
      '+1',
      '~1',
      '-1',
      '文本内容: 电量 (%) → 余量',
      '画面改名 · ${frame.name} → 仪表页',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(
      find.textContaining('新增 · 仪表页 / ${added.displayName}'),
      findsOneWidget,
    );
    expect(find.textContaining('删除 · 仪表页 / 电量百分比'), findsOneWidget);
    expect(find.textContaining('修改 · 仪表页 / 电量标签'), findsOneWidget);
    expect(
      tester
          .widget<MkButton>(find.widgetWithText(MkButton, '导出 .mkui'))
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    await tap(tester, '回滚到此版本');
    final versions = container.read(versioningProvider);
    expect(versions.index.commits, hasLength(2));
    expect(
      versions.index.commits.last.parentId,
      versions.index.commits.first.commitId,
    );
    expect(versions.memorySnapshots[versions.index.headCommitId], modified);
    expect(
      jsonDecode(
        versions.pendingHistoryJson!,
      )['snapshots'][versions.index.headCommitId],
      modified.toJson(),
    );
    expect(container.read(documentProvider).doc, base);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(container.read(documentProvider).doc, modified);
    await tester.tapAt(const Offset(20, 300));
    await tester.pumpAndSettle();
    expect(find.byType(VersionDrawer), findsNothing);
  });

  for (final web in [false, true]) {
    testWidgets(web ? 'Web 归档续写与下载所选版本' : '桌面归档选路、取消及另存所选版本', (tester) async {
      const source = '仪表.mkui';
      await start(web: web, path: web ? null : source);
      final versions = container.read(versioningProvider.notifier);
      await versions.commitSnapshot(message: '第一版');
      final first = container.read(versioningProvider).index.headCommitId!;
      container.read(documentProvider.notifier).updateMeta(name: '新标题');
      await versions.commitSnapshot(message: '第二版');
      await mount(tester);
      expect(find.text('2 提交'), findsOneWidget);
      expect(find.text('Web 内存归档'), web ? findsOneWidget : findsNothing);
      await tap(tester, '第一版');
      expect(container.read(versioningProvider).compareDocument, base);
      if (!web) {
        await tap(tester, '导出 .mkui');
        expect(engine.calls.where((s) => s.startsWith('path.export')), isEmpty);
        files.destination = '另存.mkui';
      }
      await tap(tester, '导出 .mkui');
      if (web) {
        expect(engine.calls, [
          'base',
          'bytes.commit',
          'bytes.commit',
          'bytes.list',
          'bytes.load',
          'bytes.export:$first',
        ]);
        expect(files.downloadedName, endsWith('_$first.mkui'));
        expect(jsonDecode(utf8.decode(files.downloadedBytes!)), base.toJson());
        expect(container.read(versioningProvider).memorySnapshots, isEmpty);
      } else {
        expect(engine.calls, [
          'path.commit:$source',
          'path.commit:$source',
          'path.list:$source',
          'path.load:$first',
          'path.export:$source:另存.mkui:$first',
        ]);
      }
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tap(tester, '回滚到此版本');
      expect(container.read(documentProvider).doc, base);
      expect(container.read(versioningProvider).index.commits, hasLength(2));
    });
  }

  test('保护写入失败保留工作区，重入拒绝，切换工程丢弃旧回执', () async {
    await start(web: true);
    final versions = container.read(versioningProvider.notifier);
    await versions.commitSnapshot(message: '基线');
    await versions.selectCompareCommit(
      container.read(versioningProvider).index.headCommitId,
    );
    container.read(documentProvider.notifier).updateMeta(name: '编辑中');
    final current = container.read(documentProvider).doc;
    final bytes = container.read(projectProvider).inMemoryArchiveBytes;
    engine.fail = true;
    await expectLater(versions.rollback(), throwsStateError);
    expect(container.read(documentProvider).doc, current);
    expect(container.read(projectProvider).inMemoryArchiveBytes, same(bytes));
    expect(container.read(versioningProvider).isBusy, isFalse);
    engine.fail = false;
    engine.gate = Completer<void>();
    final write = versions.commitSnapshot(message: '进行中');
    await expectLater(versions.commitSnapshot(message: '重复'), throwsStateError);
    versions.resetHistory();
    engine.gate!.complete();
    await expectLater(write, throwsStateError);
    expect(container.read(versioningProvider).index.commits, isEmpty);
    expect(container.read(projectProvider).inMemoryArchiveBytes, same(bytes));
  });
}
