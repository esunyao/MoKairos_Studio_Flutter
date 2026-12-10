import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_bridge/mokairos_bridge.dart';

export 'package:mokairos_bridge/mokairos_bridge.dart' show BridgeBytesAndJson;

final engineGatewayProvider = Provider<MkuiEngineGateway>(
  (ref) => const FrbMkuiEngineGateway(),
);

/// 工程与版本服务共享的引擎边界，保留桌面路径与内存归档两套入口。
abstract interface class MkuiEngineGateway {
  Future<String> projectOpenMkui({required String filePath});

  Future<String> projectOpenMkuiBytes({
    required Uint8List mkuiBytes,
    required String virtualName,
  });

  Future<String> projectSaveMkui({
    required String filePath,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  });

  Future<BridgeBytesAndJson> projectSaveMkuiBytes({
    Uint8List? existingMkuiBytes,
    required String virtualName,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  });

  Future<String> projectReadTextFile({required String filePath});

  Future<void> projectWriteTextFile({
    required String filePath,
    required String content,
  });

  Future<String> versionCommit({
    required String filePath,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  });

  Future<BridgeBytesAndJson> versionCommitBytes({
    required Uint8List existingMkuiBytes,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  });

  Future<String> versionList({required String filePath});

  Future<String> versionListBytes({required Uint8List mkuiBytes});

  Future<String> versionLoadSnapshot({
    required String filePath,
    required String commitId,
  });

  Future<String> versionLoadSnapshotBytes({
    required Uint8List mkuiBytes,
    required String commitId,
  });

  Future<void> versionExportCommit({
    required String sourcePath,
    required String targetPath,
    required String commitId,
  });

  Future<Uint8List> versionExportCommitBytes({
    required Uint8List sourceMkuiBytes,
    required String commitId,
  });

  Future<String> codegenLoadPresets();

  Future<String> codegenLoadBuiltinBaseLib();

  Future<String> codegenParseProfile({required String profileToml});

  Future<String> codegenParseCodefile({
    required String path,
    required String content,
    required String prefix,
  });

  Future<String> protocolPreflight({required String documentJson});
}

/// 默认通过 FRB 访问同一套 Rust 引擎，保留原始返回值和异常。
final class FrbMkuiEngineGateway implements MkuiEngineGateway {
  const FrbMkuiEngineGateway();

  @override
  Future<String> projectOpenMkui({required String filePath}) =>
      MokairosBridge.projectOpenMkui(filePath: filePath);

  @override
  Future<String> projectOpenMkuiBytes({
    required Uint8List mkuiBytes,
    required String virtualName,
  }) => MokairosBridge.projectOpenMkuiBytes(
    mkuiBytes: mkuiBytes,
    virtualName: virtualName,
  );

  @override
  Future<String> projectSaveMkui({
    required String filePath,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  }) => MokairosBridge.projectSaveMkui(
    filePath: filePath,
    documentJson: documentJson,
    pendingHistoryJson: pendingHistoryJson,
    codegenJson: codegenJson,
  );

  @override
  Future<BridgeBytesAndJson> projectSaveMkuiBytes({
    Uint8List? existingMkuiBytes,
    required String virtualName,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  }) => MokairosBridge.projectSaveMkuiBytes(
    existingMkuiBytes: existingMkuiBytes,
    virtualName: virtualName,
    documentJson: documentJson,
    pendingHistoryJson: pendingHistoryJson,
    codegenJson: codegenJson,
  );

  @override
  Future<String> projectReadTextFile({required String filePath}) =>
      MokairosBridge.projectReadTextFile(filePath: filePath);

  @override
  Future<void> projectWriteTextFile({
    required String filePath,
    required String content,
  }) =>
      MokairosBridge.projectWriteTextFile(filePath: filePath, content: content);

  @override
  Future<String> versionCommit({
    required String filePath,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  }) => MokairosBridge.versionCommit(
    filePath: filePath,
    documentJson: documentJson,
    message: message,
    versionTag: versionTag,
    author: author,
  );

  @override
  Future<BridgeBytesAndJson> versionCommitBytes({
    required Uint8List existingMkuiBytes,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  }) => MokairosBridge.versionCommitBytes(
    existingMkuiBytes: existingMkuiBytes,
    documentJson: documentJson,
    message: message,
    versionTag: versionTag,
    author: author,
  );

  @override
  Future<String> versionList({required String filePath}) =>
      MokairosBridge.versionList(filePath: filePath);

  @override
  Future<String> versionListBytes({required Uint8List mkuiBytes}) =>
      MokairosBridge.versionListBytes(mkuiBytes: mkuiBytes);

  @override
  Future<String> versionLoadSnapshot({
    required String filePath,
    required String commitId,
  }) => MokairosBridge.versionLoadSnapshot(
    filePath: filePath,
    commitId: commitId,
  );

  @override
  Future<String> versionLoadSnapshotBytes({
    required Uint8List mkuiBytes,
    required String commitId,
  }) => MokairosBridge.versionLoadSnapshotBytes(
    mkuiBytes: mkuiBytes,
    commitId: commitId,
  );

  @override
  Future<void> versionExportCommit({
    required String sourcePath,
    required String targetPath,
    required String commitId,
  }) => MokairosBridge.versionExportCommit(
    sourcePath: sourcePath,
    targetPath: targetPath,
    commitId: commitId,
  );

  @override
  Future<Uint8List> versionExportCommitBytes({
    required Uint8List sourceMkuiBytes,
    required String commitId,
  }) => MokairosBridge.versionExportCommitBytes(
    sourceMkuiBytes: sourceMkuiBytes,
    commitId: commitId,
  );

  @override
  Future<String> codegenLoadPresets() => MokairosBridge.codegenLoadPresets();

  @override
  Future<String> codegenLoadBuiltinBaseLib() =>
      MokairosBridge.codegenLoadBuiltinBaseLib();

  @override
  Future<String> codegenParseProfile({required String profileToml}) =>
      MokairosBridge.codegenParseProfile(profileToml: profileToml);

  @override
  Future<String> codegenParseCodefile({
    required String path,
    required String content,
    required String prefix,
  }) => MokairosBridge.codegenParseCodefile(
    path: path,
    content: content,
    prefix: prefix,
  );

  @override
  Future<String> protocolPreflight({required String documentJson}) =>
      MokairosBridge.protocolPreflight(documentJson: documentJson);
}
