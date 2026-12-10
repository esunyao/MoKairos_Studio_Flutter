import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';
import 'package:path/path.dart' as p;

import '../files/file_gateway.dart';
import '../state/app_prefs_provider.dart';
import '../state/codegen_provider.dart';
import '../state/document_provider.dart';
import '../state/editor_ui_provider.dart';
import '../state/project_provider.dart';
import '../state/shell_ui_provider.dart';
import '../state/simulator_provider.dart';
import '../state/versioning_provider.dart';
import 'mkui_engine_gateway.dart';

final projectCoordinatorProvider = Provider<ProjectCoordinator>(
  ProjectCoordinator.new,
);

/// 大厅、快捷键、原生关闭事件共用同一实例。成功回执才允许调用方导航。
class ProjectCoordinator {
  ProjectCoordinator(this._ref);
  final Ref _ref;
  bool _busy = false;
  bool get isBusy => _busy;

  MkFileGateway get _files => _ref.read(fileGatewayProvider);
  MkuiEngineGateway get _engine => _ref.read(engineGatewayProvider);
  bool get _web => _ref.read(versionWebProvider);
  MkuiDocument get _doc => _ref.read(documentProvider).doc;
  ProjectState get _project => _ref.read(projectProvider);

  /// 记录不可变文档的撤销栈状态与实际要序列化的代码。最近列表刷新不算内容编辑。
  ({
    DocumentState document,
    CodegenBundle code,
    bool open,
    String? path,
    Uint8List? bytes,
    VersionIndex history,
  })
  _revision() => (
    document: _ref.read(documentProvider),
    code: _ref.read(codegenProvider.notifier).toBundle(),
    open: _project.hasOpenProject,
    path: _project.filePath,
    bytes: _project.inMemoryArchiveBytes,
    history: _ref.read(versioningProvider).index,
  );

  Future<bool> _run(
    BuildContext context,
    String label,
    Future<bool> Function() action,
  ) async {
    if (!context.mounted || !_ref.mounted) return false;
    if (_busy || _ref.read(versioningProvider).isBusy) return false;
    _busy = true;
    try {
      return await action();
    } catch (error) {
      if (context.mounted) {
        MkToast.error(
          context,
          title: '$label失败',
          description: error.toString(),
        );
      }
      return false;
    } finally {
      _busy = false;
    }
  }

  bool get _dirty =>
      _project.hasOpenProject &&
      (_project.isDirty || _ref.read(codegenProvider).isDirty);

  /// 内部保存沿用外层锁，只有发起确认的操作可以继续。
  Future<bool> _confirm(
    BuildContext context,
    String label, {
    bool clearOnDiscard = false,
  }) async {
    final revision = _revision();
    final choice = await showMkUnsavedChangesDialog(
      context,
      title: '是否保存对「${_doc.name}」的更改？',
      description: _project.filePath ?? '当前工程尚有未保存的修改。',
      saveLabel: '保存并$label',
      discardLabel: '不保存直接$label',
    );
    if (!context.mounted || !_ref.mounted || revision != _revision()) {
      return false;
    }
    switch (choice) {
      case MkUnsavedChoice.cancel:
        return false;
      case MkUnsavedChoice.saveAndContinue:
        return await _save(context) && !_dirty;
      case MkUnsavedChoice.discard:
        if (clearOnDiscard) {
          _ref.read(projectProvider.notifier).closeProject();
          _ref.invalidate(documentProvider);
          _ref.read(codegenProvider.notifier).resetToDefault();
          _ref.read(versioningProvider.notifier).resetHistory();
          _resetViews();
        }
        return true;
    }
  }

  Future<bool> guardUnsavedAction(
    BuildContext context, {
    required String actionLabel,
    required FutureOr<void> Function() onContinue,
    bool clearProjectOnDiscard = false,
  }) => _run(context, actionLabel, () async {
    if ((_dirty &&
            !await _confirm(
              context,
              actionLabel,
              clearOnDiscard: clearProjectOnDiscard,
            )) ||
        !context.mounted) {
      return false;
    }
    await onContinue();
    return true;
  });

  void _resetViews() {
    _ref.invalidate(editorUiProvider);
    _ref
        .read(editorUiProvider.notifier)
        .setPreviewTeam(_ref.read(appPrefsProvider).defaultPreviewTeam);
    _ref.invalidate(simulatorProvider);
    _ref.read(shellUiProvider.notifier).setVersionDrawerOpen(false);
  }

  Future<bool> _replace(
    BuildContext context,
    String label,
    Future<_IncomingProject?> Function() prepare,
  ) => _run(context, label, () => _replaceWhileLocked(context, label, prepare));

  Future<bool> _replaceWhileLocked(
    BuildContext context,
    String label,
    Future<_IncomingProject?> Function() prepare,
  ) async {
    if ((_dirty && !await _confirm(context, label)) || !context.mounted) {
      return false;
    }
    final revision = _revision();
    final next = await prepare();
    if (next == null ||
        !context.mounted ||
        !_ref.mounted ||
        revision != _revision()) {
      return false;
    }
    final codegen = _ref.read(codegenProvider.notifier);
    final bundle = next.archive?.codegen;
    if (bundle == null) {
      codegen.resetToDefault();
    } else {
      final prepared = await codegen.prepareArchive(bundle);
      if (!context.mounted || !_ref.mounted || revision != _revision()) {
        return false;
      }
      codegen.applyArchive(prepared);
    }
    _ref.read(documentProvider.notifier).loadDocument(next.document);
    final index = next.archive?.history ?? VersionIndex();
    _ref.read(versioningProvider.notifier).setVersionHistory(index);
    _resetViews();
    await _ref
        .read(projectProvider.notifier)
        .markOpened(
          doc: next.document,
          filePath: next.filePath,
          virtualFileName: next.virtualName,
          inMemoryArchiveBytes: next.bytes,
          archiveBytes: next.archive?.archiveSizeBytes,
          commitCount: index.commits.length,
          headCommitId: index.headCommitId,
        );
    if (context.mounted) {
      if (next.warnings.isEmpty) {
        MkToast.success(context, title: '已$label「${next.document.name}」');
      } else {
        MkToast.warn(
          context,
          title: '已$label「${next.document.name}」',
          description: next.warnings.join('；'),
        );
      }
    }
    return true;
  }

  Future<bool> createNewProjectFromWizard(
    BuildContext context, {
    required StarterTemplateId templateId,
    required String name,
    required RobotRole2027 robotRole,
  }) => _replace(
    context,
    '新建工程',
    () async => _IncomingProject(
      createDocumentFromTemplate(
        templateId,
        projectName: name.trim(),
        robotRole: robotRole,
      ),
    ),
  );

  Future<bool> openProjectWithDialog(BuildContext context) =>
      _replace(context, '打开工程', _pickProject);

  Future<_IncomingProject?> _pickProject() async {
    final pick = await _files.pickOpenMkui();
    if (pick == null) return null;
    final bytes = pick.bytes;
    if (bytes == null) return _openPath(pick.filePath!);
    final json = await _engine.projectOpenMkuiBytes(
      mkuiBytes: bytes,
      virtualName: pick.fileName,
    );
    final opened = OpenedMkuiProject.fromJson(_object(json));
    return _IncomingProject(
      opened.document,
      archive: opened,
      bytes: bytes,
      virtualName: pick.fileName,
    );
  }

  Future<_IncomingProject> _openPath(String path) async {
    if (_web) throw UnsupportedError('请通过文件选择器打开浏览器工程');
    final opened = OpenedMkuiProject.fromJson(
      _object(await _engine.projectOpenMkui(filePath: path)),
    );
    return _IncomingProject(opened.document, archive: opened, filePath: path);
  }

  Future<bool> openProjectByPath(BuildContext context, String filePath) => _web
      ? openProjectWithDialog(context)
      : _replace(context, '打开工程', () => _openPath(filePath));

  /// Web 最近项须先核对归档，误选或取消时不触发旧工程的保存对话框。
  Future<bool> openRecentProject(
    BuildContext context,
    RecentProjectEntry entry,
  ) {
    if (!_web) return openProjectByPath(context, entry.filePath);
    return _run(context, '打开工程', () async {
      final revision = _revision();
      final next = await _pickProject();
      if (next == null ||
          !context.mounted ||
          !_ref.mounted ||
          revision != _revision()) {
        return false;
      }
      if (next.document.projectId != entry.projectId) {
        MkToast.warn(
          context,
          title: '所选文件属于其他工程',
          description: '请重新选择「${entry.name}」的 .mkui 文件。',
        );
        return false;
      }
      return _replaceWhileLocked(context, '打开工程', () async => next);
    });
  }

  Future<bool> importRmuiProject(BuildContext context) =>
      _replace(context, '导入工程', () async {
        final picked = await _files.pickOpenRmui();
        if (picked == null) return null;
        final result = importRmuiJson(
          picked.content,
          projectName: picked.sourceName,
        );
        return _IncomingProject(result.document, warnings: result.warnings);
      });

  Future<bool> saveCurrentProject(
    BuildContext context, {
    bool saveAs = false,
  }) => _run(context, '保存工程', () => _save(context, saveAs: saveAs));

  Future<bool> _save(BuildContext context, {bool saveAs = false}) async {
    if (!_project.hasOpenProject) {
      MkToast.warn(context, title: '请先打开工程');
      return false;
    }
    final before = _revision();
    final doc = before.document.doc;
    final name = _fileName(doc, 'mkui');
    final originalPath = before.path;
    final target = _web
        ? null
        : (!saveAs && originalPath != null
              ? originalPath
              : await _files.pickSaveMkuiPath(name));
    if (!_web && target == null) return false;
    bool current() => context.mounted && _ref.mounted && before == _revision();
    if (!current()) return false;
    final versions = _ref.read(versioningProvider);
    final documentJson = jsonEncode(doc);
    final codegenJson = jsonEncode(before.code);
    final pending = versions.pendingHistoryJson;
    Uint8List? archive;
    final String receiptJson;
    if (_web || originalPath == null || !p.equals(originalPath, target!)) {
      // 从源工程构建完整归档，避免继承目标工程内的历史和资产。
      final source = originalPath == null
          ? before.bytes
          : await _files.readArchiveBytes(originalPath);
      if (!current()) return false;
      final result = await _engine.projectSaveMkuiBytes(
        existingMkuiBytes: source,
        virtualName: target ?? name,
        documentJson: documentJson,
        codegenJson: codegenJson,
        pendingHistoryJson: pending,
      );
      if (!current()) return false;
      receiptJson = result.json;
      if (_web) {
        archive = result.bytes;
        await _files.downloadBytes(fileName: name, bytes: archive);
      } else {
        await _files.writeArchiveBytesAtomically(target!, result.bytes);
      }
    } else {
      receiptJson = await _engine.projectSaveMkui(
        filePath: target,
        documentJson: documentJson,
        codegenJson: codegenJson,
        pendingHistoryJson: pending,
      );
    }
    if (!current()) {
      if (context.mounted) MkToast.warn(context, title: '已输出先前版本，当前修改仍待保存');
      return false;
    }
    final receipt = SavedMkuiReceipt.fromJson(_object(receiptJson));
    _ref.read(codegenProvider.notifier).markSaved();
    if (versions.memorySnapshots.isNotEmpty) {
      _ref.read(versioningProvider.notifier).setVersionHistory(versions.index);
    }
    await _ref
        .read(projectProvider.notifier)
        .markSaved(
          doc: doc,
          filePath: target,
          virtualFileName: target == null ? name : p.basename(target),
          inMemoryArchiveBytes: archive,
          archiveBytes: receipt.archiveSizeBytes,
          msgpackBytes: receipt.msgpackBytes,
          commitCount: receipt.manifest.commitCount,
          headCommitId: receipt.manifest.headCommitId,
        );
    if (!_ref.mounted ||
        !context.mounted ||
        _dirty ||
        !identical(before.document, _ref.read(documentProvider))) {
      return false;
    }
    MkToast.success(context, title: '已保存 .mkui 归档');
    return true;
  }

  Future<bool> exportCurrentAsRmui(BuildContext context) =>
      _export(context, 'rmui');
  Future<bool> exportCurrentAsJson(BuildContext context) =>
      _export(context, 'json');

  Future<bool> _export(BuildContext context, String extension) =>
      _run(context, '导出 .$extension', () async {
        if (!_project.hasOpenProject) {
          MkToast.warn(context, title: '请先打开工程');
          return false;
        }
        final doc = _doc;
        final saved = await _files.saveTextFile(
          suggestedName: _fileName(doc, extension),
          content: extension == 'rmui'
              ? exportToRmuiJson(doc)
              : const JsonEncoder.withIndent('  ').convert(doc),
          acceptedTypeGroups: [
            XTypeGroup(label: extension.toUpperCase(), extensions: [extension]),
          ],
        );
        if (saved && context.mounted) {
          MkToast.success(context, title: '已导出 .$extension');
        }
        return saved;
      });

  String _fileName(MkuiDocument doc, String extension) {
    final base = doc.name.trim().replaceAll(
      RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
      '_',
    );
    return '${base.isEmpty ? "工程" : base}.$extension';
  }

  Map<String, dynamic> _object(String json) =>
      jsonDecode(json) as Map<String, dynamic>;
}

class _IncomingProject {
  const _IncomingProject(
    this.document, {
    this.archive,
    this.filePath,
    this.virtualName,
    this.bytes,
    this.warnings = const [],
  });
  final MkuiDocument document;
  final OpenedMkuiProject? archive;
  final String? filePath;
  final String? virtualName;
  final Uint8List? bytes;
  final List<String> warnings;
}
