@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mokairos/core/files/file_gateway.dart';
import 'package:mokairos/core/services/mkui_engine_gateway.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

Map<String, dynamic> _object(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

/// 两次提交沿用同一图元 ID，确保差异来自实际回读的历史内容。
(MkuiDocument, MkuiDocument) _versions() {
  final first = createDocumentFromTemplate(StarterTemplateId.batteryGauge);
  final frame = first.frames.single;
  final label = frame.graphics.first as TextGraphic;
  final modified = frame.copyWith(
    graphics: [
      label.copyWith(text: '剩余电量'),
      ...frame.graphics.skip(1),
    ],
  );
  return (first, first.copyWith(frames: [modified]));
}

void _verifySnapshots(
  String first,
  String second,
  MkuiDocument v1,
  MkuiDocument v2,
) {
  final before = MkuiDocument.fromJson(_object(first));
  final after = MkuiDocument.fromJson(_object(second));
  expect(before, v1);
  expect(after, v2);
  final diff = computeDocumentDiff(before, after);
  expect([diff.addedCount, diff.modifiedCount, diff.removedCount], [0, 1, 0]);
  expect(diff.graphicDiffs.single.changes.single.field, 'text');
}

void main() {
  const engine = FrbMkuiEngineGateway();
  test('路径归档提交两版，回读图元差异并独立导出 v1', () async {
    final root = await Directory('build/m4-validation').create(recursive: true);
    final directory = await root.createTemp('project-version-');
    addTearDown(() => directory.delete(recursive: true));
    final source = '${directory.path}/遥测.mkui';
    final target = '${directory.path}/独立快照.mkui';
    final (v1, v2) = _versions();
    await engine.projectSaveMkui(
      filePath: source,
      documentJson: jsonEncode(v1),
    );
    Future<String> commit(MkuiDocument doc, String tag) async {
      final json = await engine.versionCommit(
        filePath: source,
        documentJson: jsonEncode(doc),
        message: tag,
        versionTag: tag,
      );
      return VersionIndex.fromJson(_object(json)).headCommitId!;
    }

    final first = await commit(v1, 'v1');
    final second = await commit(v2, 'v2');
    final index = VersionIndex.fromJson(
      _object(await engine.versionList(filePath: source)),
    );
    expect(index.commits.map((c) => c.commitId), [first, second]);
    _verifySnapshots(
      await engine.versionLoadSnapshot(filePath: source, commitId: first),
      await engine.versionLoadSnapshot(filePath: source, commitId: second),
      v1,
      v2,
    );
    await engine.versionExportCommit(
      sourcePath: source,
      targetPath: target,
      commitId: first,
    );
    final opened = OpenedMkuiProject.fromJson(
      _object(await engine.projectOpenMkui(filePath: target)),
    );
    expect(opened.document, v1);
    // 另存为覆盖已有目标时仍保留源工程的全部条目和历史。
    const files = FileSelectorGateway(engine);
    final original = await files.readArchiveBytes(source);
    await files.writeArchiveBytesAtomically(target, original);
    expect(await files.readArchiveBytes(target), original);
    expect(
      await engine.versionList(filePath: target),
      await engine.versionList(filePath: source),
    );
  });

  test('内存归档提交两版，独立导出旧快照并重新打开', () async {
    const name = '遥测.mkui';
    final (v1, v2) = _versions();
    final base = await engine.projectSaveMkuiBytes(
      virtualName: name,
      documentJson: jsonEncode(v1),
    );
    final first = await engine.versionCommitBytes(
      existingMkuiBytes: base.bytes,
      documentJson: jsonEncode(v1),
      message: '初版',
      versionTag: 'v1',
    );
    final second = await engine.versionCommitBytes(
      existingMkuiBytes: first.bytes,
      documentJson: jsonEncode(v2),
      message: '修改图元',
      versionTag: 'v2',
    );
    final firstId = VersionIndex.fromJson(_object(first.json)).headCommitId!;
    final secondId = VersionIndex.fromJson(_object(second.json)).headCommitId!;
    final index = VersionIndex.fromJson(
      _object(await engine.versionListBytes(mkuiBytes: second.bytes)),
    );
    expect(index.commits.map((c) => c.commitId), [firstId, secondId]);
    _verifySnapshots(
      await engine.versionLoadSnapshotBytes(
        mkuiBytes: second.bytes,
        commitId: firstId,
      ),
      await engine.versionLoadSnapshotBytes(
        mkuiBytes: second.bytes,
        commitId: secondId,
      ),
      v1,
      v2,
    );
    final exported = await engine.versionExportCommitBytes(
      sourceMkuiBytes: second.bytes,
      commitId: firstId,
    );
    final opened = OpenedMkuiProject.fromJson(
      _object(
        await engine.projectOpenMkuiBytes(
          mkuiBytes: exported,
          virtualName: name,
        ),
      ),
    );
    expect(opened.document, v1);
  });
}
