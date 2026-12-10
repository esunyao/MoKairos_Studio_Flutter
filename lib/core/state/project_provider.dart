import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:path/path.dart' as p;

import '../files/file_gateway.dart' show versionWebProvider;
import '../storage/prefs_storage.dart';

final projectProvider = NotifierProvider<ProjectNotifier, ProjectState>(
  ProjectNotifier.new,
);

const _absent = Object();

/// 会话持有独立且只读的归档与最近清单，普通脏态切换共享同一份数据。
@immutable
final class ProjectState {
  ProjectState({
    bool hasOpenProject = false,
    String? filePath,
    String? virtualFileName,
    Uint8List? inMemoryArchiveBytes,
    bool isDirty = false,
    DateTime? lastSavedAt,
    int? lastArchiveBytes,
    int? lastMsgpackBytes,
    List<RecentProjectEntry> recentProjects = const [],
  }) : this._(
         hasOpenProject,
         filePath,
         virtualFileName,
         _freeze(inMemoryArchiveBytes),
         isDirty,
         lastSavedAt,
         lastArchiveBytes,
         lastMsgpackBytes,
         List.unmodifiable(recentProjects),
       );
  const ProjectState._(
    this.hasOpenProject,
    this.filePath,
    this.virtualFileName,
    this.inMemoryArchiveBytes,
    this.isDirty,
    this.lastSavedAt,
    this.lastArchiveBytes,
    this.lastMsgpackBytes,
    this.recentProjects,
  );
  final bool hasOpenProject;
  final String? filePath;
  final String? virtualFileName;
  final Uint8List? inMemoryArchiveBytes;
  final bool isDirty;
  final DateTime? lastSavedAt;
  final int? lastArchiveBytes;
  final int? lastMsgpackBytes;
  final List<RecentProjectEntry> recentProjects;

  static Uint8List? _freeze(Uint8List? bytes) =>
      bytes == null ? null : Uint8List.fromList(bytes).asUnmodifiableView();

  ProjectState copyWith({
    bool? hasOpenProject,
    Object? filePath = _absent,
    Object? virtualFileName = _absent,
    Object? inMemoryArchiveBytes = _absent,
    bool? isDirty,
    Object? lastSavedAt = _absent,
    Object? lastArchiveBytes = _absent,
    Object? lastMsgpackBytes = _absent,
    List<RecentProjectEntry>? recentProjects,
  }) => ProjectState._(
    hasOpenProject ?? this.hasOpenProject,
    identical(filePath, _absent) ? this.filePath : filePath as String?,
    identical(virtualFileName, _absent)
        ? this.virtualFileName
        : virtualFileName as String?,
    identical(inMemoryArchiveBytes, _absent)
        ? this.inMemoryArchiveBytes
        : _freeze(inMemoryArchiveBytes as Uint8List?),
    isDirty ?? this.isDirty,
    identical(lastSavedAt, _absent)
        ? this.lastSavedAt
        : lastSavedAt as DateTime?,
    identical(lastArchiveBytes, _absent)
        ? this.lastArchiveBytes
        : lastArchiveBytes as int?,
    identical(lastMsgpackBytes, _absent)
        ? this.lastMsgpackBytes
        : lastMsgpackBytes as int?,
    recentProjects == null
        ? this.recentProjects
        : List.unmodifiable(recentProjects),
  );
}

final class ProjectNotifier extends Notifier<ProjectState> {
  static const _recentKey = 'mokairos.recentProjects.v1';
  final _writes = PreferenceWriteQueue();
  Future<void>? _hydration;

  @override
  ProjectState build() => ProjectState();

  /// 浏览器只能记住文件名，用归档内的工程 ID 识别最近项。
  String recentProjectKey(RecentProjectEntry entry) =>
      ref.read(versionWebProvider)
      ? entry.projectId
      : p.canonicalize(entry.filePath);

  Future<void> hydrate() => _hydration ??= _loadRecent();
  Future<void> _loadRecent() async {
    final storage = ref.read(prefsStorageProvider);
    final raw = await readPreference(() => storage.getString(_recentKey));
    if (raw == null || !ref.mounted) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return;
    }
    if (decoded is! List) return;
    final keys = <String>{};
    final recent = <RecentProjectEntry>[];
    for (final item in decoded.whereType<Map<String, dynamic>>()) {
      try {
        final entry = RecentProjectEntry.fromJson(item);
        if (entry.filePath.isNotEmpty && keys.add(recentProjectKey(entry))) {
          recent.add(entry);
        }
      } catch (_) {
        // 单条旧记录损坏时继续恢复其余工程。
      }
      if (recent.length == 16) break;
    }
    state = state.copyWith(recentProjects: recent);
  }

  Future<void> _storeRecent(List<RecentProjectEntry> recent) {
    state = state.copyWith(recentProjects: recent);
    final encoded = jsonEncode(recent);
    final storage = ref.read(prefsStorageProvider);
    return _writes.enqueue(() => storage.setString(_recentKey, encoded));
  }

  Future<void> addRecentProject(RecentProjectEntry entry) async {
    await hydrate();
    if (!ref.mounted) return;
    await _storeRecent(
      [
        entry,
        ...state.recentProjects.where(
          (other) => recentProjectKey(other) != recentProjectKey(entry),
        ),
      ].take(16).toList(),
    );
  }

  Future<void> removeRecentProject(RecentProjectEntry entry) async {
    await hydrate();
    if (!ref.mounted) return;
    await _storeRecent(
      state.recentProjects
          .where((item) => recentProjectKey(item) != recentProjectKey(entry))
          .toList(),
    );
  }

  /// 草稿默认置脏；从磁盘或内存完整归档打开的工程默认置净。
  Future<void> markOpened({
    required MkuiDocument doc,
    String? filePath,
    String? virtualFileName,
    Uint8List? inMemoryArchiveBytes,
    bool? isDirty,
    int? archiveBytes,
    int? msgpackBytes,
    int commitCount = 0,
    String? headCommitId,
  }) async {
    final persisted = filePath != null || inMemoryArchiveBytes != null;
    final now = DateTime.now().toUtc();
    state = state.copyWith(
      hasOpenProject: true,
      filePath: filePath,
      virtualFileName:
          virtualFileName ??
          (filePath == null ? '${doc.name}.mkui' : p.basename(filePath)),
      inMemoryArchiveBytes: inMemoryArchiveBytes,
      isDirty: isDirty ?? !persisted,
      lastSavedAt: persisted ? now : null,
      lastArchiveBytes: archiveBytes ?? inMemoryArchiveBytes?.length,
      lastMsgpackBytes: msgpackBytes,
    );
    // Web 归档只登记虚拟文件名；草稿生成快照只调用 setInMemoryArchiveBytes。
    final recentPath = filePath ?? (persisted ? virtualFileName : null);
    if (recentPath == null || recentPath.isEmpty) return;
    await recordPersistedProject(doc, recentPath, commitCount, headCommitId);
  }

  /// 用实际写入的文档和历史刷新最近项，保留当前工作区的编辑状态。
  Future<void> recordPersistedProject(
    MkuiDocument doc,
    String path,
    int commitCount,
    String? headCommitId,
  ) => addRecentProject(
    RecentProjectEntry(
      projectId: doc.projectId,
      name: doc.name,
      filePath: path,
      robotRole: doc.robotRole,
      frameCount: doc.frames.length,
      graphicCount: doc.frames.fold(
        0,
        (count, frame) => count + frame.graphics.length,
      ),
      headCommitId: headCommitId,
      commitCount: commitCount,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    ),
  );
  Future<void> markSaved({
    required MkuiDocument doc,
    String? filePath,
    String? virtualFileName,
    Uint8List? inMemoryArchiveBytes,
    int? archiveBytes,
    int? msgpackBytes,
    int commitCount = 0,
    String? headCommitId,
  }) => markOpened(
    doc: doc,
    filePath: filePath,
    virtualFileName: virtualFileName,
    inMemoryArchiveBytes: inMemoryArchiveBytes,
    isDirty: false,
    archiveBytes: archiveBytes,
    msgpackBytes: msgpackBytes,
    commitCount: commitCount,
    headCommitId: headCommitId,
  );

  void setInMemoryArchiveBytes(Uint8List bytes) => state = state.copyWith(
    inMemoryArchiveBytes: bytes,
    lastArchiveBytes: bytes.length,
  );
  void markDirty() {
    if (!state.isDirty) state = state.copyWith(isDirty: true);
  }

  void markClean() {
    if (state.isDirty) state = state.copyWith(isDirty: false);
  }

  void closeProject() =>
      state = ProjectState(recentProjects: state.recentProjects);
}
