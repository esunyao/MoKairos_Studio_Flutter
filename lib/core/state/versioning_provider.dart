/// Shell 在顶栏下按需挂载 const VersionDrawer()，提交数取 state.index.commits.length。
/// 协调器新建/关闭调用 resetHistory()，打开或保存成功调用 setVersionHistory(index)。
/// 首次保存从 notifier.pendingHistoryJson 取得待打包历史，保存失败保留草稿。
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:path/path.dart' as p;

import '../files/file_gateway.dart';
import '../services/mkui_engine_gateway.dart';
import '../services/project_coordinator.dart';
import 'app_prefs_provider.dart';
import 'codegen_provider.dart';
import 'document_provider.dart';
import 'project_provider.dart';

export '../files/file_gateway.dart' show versionWebProvider;

final versioningProvider =
    NotifierProvider<VersioningNotifier, VersioningState>(
      VersioningNotifier.new,
    );

@immutable
final class VersioningState {
  VersioningState({
    VersionIndex? index,
    Map<String, MkuiDocument> memorySnapshots = const {},
    this.selectedCompareCommitId,
    this.compareDocument,
    this.isBusy = false,
  }) : index = index ?? VersionIndex(),
       memorySnapshots = Map.unmodifiable(memorySnapshots);
  final VersionIndex index;
  final Map<String, MkuiDocument> memorySnapshots;
  final String? selectedCompareCommitId;
  final MkuiDocument? compareDocument;
  final bool isBusy;

  VersioningState copyWith({
    VersionIndex? index,
    Map<String, MkuiDocument>? memorySnapshots,
    String? selectedCompareCommitId,
    MkuiDocument? compareDocument,
    bool clearComparison = false,
    bool? isBusy,
  }) => VersioningState(
    index: index ?? this.index,
    memorySnapshots: memorySnapshots ?? this.memorySnapshots,
    selectedCompareCommitId: clearComparison
        ? null
        : selectedCompareCommitId ?? this.selectedCompareCommitId,
    compareDocument: clearComparison
        ? null
        : compareDocument ?? this.compareDocument,
    isBusy: isBusy ?? this.isBusy,
  );

  String? get pendingHistoryJson => memorySnapshots.isEmpty
      ? null
      : jsonEncode({'index': index, 'snapshots': memorySnapshots});
}

/// 版本操作互斥。工程切换后丢弃旧工程的异步回执。
final class VersioningNotifier extends Notifier<VersioningState> {
  int _generation = 0;
  @override
  VersioningState build() => VersioningState();

  String? get pendingHistoryJson => state.pendingHistoryJson;
  void resetHistory() => setVersionHistory(VersionIndex());
  void setVersionHistory(VersionIndex index) {
    _generation++;
    state = VersioningState(index: index);
  }

  Future<T> _run<T>(Future<T> Function(void Function() check) action) async {
    if (state.isBusy) throw StateError('版本操作正在执行');
    if (ref.read(projectCoordinatorProvider).isBusy) {
      throw StateError('工程读写正在执行');
    }
    final project = ref.read(projectProvider);
    if (!project.hasOpenProject) throw StateError('请先打开工程');
    final generation = _generation;
    final projectId = ref.read(documentProvider).doc.projectId;
    void check() {
      if (!ref.mounted ||
          generation != _generation ||
          !ref.read(projectProvider).hasOpenProject ||
          projectId != ref.read(documentProvider).doc.projectId ||
          project.filePath != ref.read(projectProvider).filePath) {
        throw StateError('工程已切换');
      }
    }

    state = state.copyWith(isBusy: true);
    try {
      return await action(check);
    } finally {
      if (ref.mounted && generation == _generation) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  VersionIndex _index(String json) =>
      VersionIndex.fromJson(jsonDecode(json) as Map<String, dynamic>);
  Future<void> refreshFromArchive() => _run((check) async {
    final project = ref.read(projectProvider);
    final engine = ref.read(engineGatewayProvider);
    final String json;
    if (ref.read(versionWebProvider)) {
      if (project.inMemoryArchiveBytes == null) return;
      json = await engine.versionListBytes(
        mkuiBytes: project.inMemoryArchiveBytes!,
      );
    } else if (project.filePath != null) {
      json = await engine.versionList(filePath: project.filePath!);
    } else {
      return;
    }
    check();
    final index = _index(json);
    state = state.copyWith(
      index: index,
      clearComparison: !index.commits.any(
        (e) => e.commitId == state.selectedCompareCommitId,
      ),
    );
  });

  Future<void> commitSnapshot({String message = '', String? versionTag}) =>
      _run((check) => _commit(check, message, versionTag));

  Future<void> _commit(
    void Function() check,
    String message,
    String? versionTag,
  ) async {
    final project = ref.read(projectProvider);
    final doc = ref.read(documentProvider).doc;
    final engine = ref.read(engineGatewayProvider);
    final author = ref.read(appPrefsProvider).authorName;
    final json = jsonEncode(doc);
    final web = ref.read(versionWebProvider);
    if (!web && project.filePath != null) {
      final result = await engine.versionCommit(
        filePath: project.filePath!,
        documentJson: json,
        message: message,
        versionTag: versionTag,
        author: author,
      );
      check();
      final index = _index(result);
      state = state.copyWith(index: index);
      await ref
          .read(projectProvider.notifier)
          .recordPersistedProject(
            doc,
            project.filePath!,
            index.commits.length,
            index.headCommitId,
          );
      return;
    }

    // 草稿也使用 Rust 权威 MessagePack 摘要，仅暂存文档与索引。
    // Web 持续使用同一归档，保留既有 history/ 和 codegen/。
    final original = project.inMemoryArchiveBytes;
    var bytes = web ? original : null;
    if (bytes == null) {
      final base = await engine.projectSaveMkuiBytes(
        virtualName: project.virtualFileName ?? '${doc.name}.mkui',
        documentJson: json,
        codegenJson: web
            ? jsonEncode(ref.read(codegenProvider.notifier).toBundle())
            : null,
      );
      check();
      bytes = base.bytes;
    }
    final result = await engine.versionCommitBytes(
      existingMkuiBytes: bytes,
      documentJson: json,
      message: message,
      versionTag: versionTag,
      author: author,
    );
    check();
    final index = _index(result.json);
    if (web) {
      if (!identical(
        original,
        ref.read(projectProvider).inMemoryArchiveBytes,
      )) {
        throw StateError('归档已更新，请重新提交');
      }
      ref.read(projectProvider.notifier).setInMemoryArchiveBytes(result.bytes);
      state = state.copyWith(index: index);
    } else {
      var entry = index.commits.last.copyWith(
        parentId: state.index.headCommitId,
      );
      while (state.memorySnapshots.containsKey(entry.commitId)) {
        entry = entry.copyWith(commitId: createStableId('c'));
      }
      state = state.copyWith(
        index: VersionIndex(
          headCommitId: entry.commitId,
          commits: [...state.index.commits, entry],
        ),
        memorySnapshots: {...state.memorySnapshots, entry.commitId: doc},
      );
    }
    ref.read(projectProvider.notifier).markDirty();
  }

  Future<void> selectCompareCommit(String? commitId) => _run((check) async {
    if (commitId == null) {
      state = state.copyWith(clearComparison: true);
      return;
    }
    final project = ref.read(projectProvider);
    final engine = ref.read(engineGatewayProvider);
    final MkuiDocument doc;
    if (ref.read(versionWebProvider)) {
      doc = _document(
        await engine.versionLoadSnapshotBytes(
          mkuiBytes: project.inMemoryArchiveBytes!,
          commitId: commitId,
        ),
      );
    } else if (project.filePath != null) {
      doc = _document(
        await engine.versionLoadSnapshot(
          filePath: project.filePath!,
          commitId: commitId,
        ),
      );
    } else {
      doc = state.memorySnapshots[commitId] ?? (throw StateError('未找到草稿快照'));
    }
    check();
    state = state.copyWith(
      selectedCompareCommitId: commitId,
      compareDocument: doc,
    );
  });

  MkuiDocument _document(String json) =>
      MkuiDocument.fromJson(jsonDecode(json) as Map<String, dynamic>);

  /// 保护提交成功且工作区仍为该文档时才替换，保留普通撤销历史。
  Future<void> rollback({bool protect = true}) => _run((check) async {
    final target = state.compareDocument ?? (throw StateError('请先选择快照'));
    final current = ref.read(documentProvider).doc;
    if (protect) {
      await _commit(
        check,
        '回滚前自动保护备份（目标 ${state.selectedCompareCommitId}）',
        null,
      );
      check();
      if (!identical(current, ref.read(documentProvider).doc)) {
        throw StateError('保护期间文档已修改，请重新回滚');
      }
    }
    ref.read(documentProvider.notifier).replaceDocumentFromVersion(target);
  });

  Future<bool> exportSnapshotAsMkui(String commitId) => _run((check) async {
    final project = ref.read(projectProvider);
    final engine = ref.read(engineGatewayProvider);
    final files = ref.read(fileGatewayProvider);
    final base = p.basenameWithoutExtension(
      project.virtualFileName ?? '工程.mkui',
    );
    final name = '${base}_$commitId.mkui'.replaceAll(
      RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
      '_',
    );
    if (ref.read(versionWebProvider)) {
      final bytes = await engine.versionExportCommitBytes(
        sourceMkuiBytes: project.inMemoryArchiveBytes!,
        commitId: commitId,
      );
      check();
      await files.downloadBytes(fileName: name, bytes: bytes);
    } else {
      final source = project.filePath ?? (throw StateError('请先保存 .mkui'));
      final destination = await files.pickSaveMkuiPath(name);
      if (destination == null) return false;
      check();
      if (p.equals(source, destination)) throw StateError('请选择不同于当前工程的导出路径');
      await engine.versionExportCommit(
        sourcePath: source,
        targetPath: destination,
        commitId: commitId,
      );
    }
    return true;
  });
}
