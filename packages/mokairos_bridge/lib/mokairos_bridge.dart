/// MoKairos 工程、历史、协议预检和代码生成的跨平台入口。
library;

import 'dart:typed_data';

import 'package:flutter_rust_bridge/flutter_rust_bridge.dart' as frb;

import 'src/generated/api.dart' as api;
import 'src/generated/api.dart'
    show BridgeBytesAndJson, BridgeCmakeText, BridgeHealthInfo;
import 'src/initialize_web.dart'
    if (dart.library.io) 'src/initialize_io.dart'
    as platform;

export 'src/generated/api.dart'
    show BridgeBytesAndJson, BridgeCmakeText, BridgeHealthInfo;

/// 各业务方法会等待同一个初始化 Future。引擎业务错误以 Future 错误传递。
abstract final class MokairosBridge {
  static Future<void>? _initializing;

  /// 首次调用装载本机动态库或 pkg/ 下的 WASM；并发调用共享结果，失败后可重试。
  static Future<void> ensureInitialized() => _initializing ??= _initialize();

  static Future<void> _initialize() async {
    try {
      await platform.initialize();
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  /// 读取引擎版本、归档格式版本和运行目标。
  static Future<BridgeHealthInfo> bridgeHealthCheck() async {
    await ensureInitialized();
    return api.bridgeHealthCheck();
  }

  /// 保存桌面工程，返回保存回执 JSON。
  static Future<String> projectSaveMkui({
    required String filePath,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  }) async {
    await ensureInitialized();
    return api.projectSaveMkui(
      filePath: filePath,
      documentJson: documentJson,
      pendingHistoryJson: pendingHistoryJson,
      codegenJson: codegenJson,
    );
  }

  /// 在内存保存工程；bytes 为完整归档，json 为保存回执。
  static Future<BridgeBytesAndJson> projectSaveMkuiBytes({
    Uint8List? existingMkuiBytes,
    required String virtualName,
    required String documentJson,
    String? pendingHistoryJson,
    String? codegenJson,
  }) async {
    await ensureInitialized();
    return api.projectSaveMkuiBytes(
      existingMkuiBytes: existingMkuiBytes,
      virtualName: virtualName,
      documentJson: documentJson,
      pendingHistoryJson: pendingHistoryJson,
      codegenJson: codegenJson,
    );
  }

  /// 打开桌面归档并返回工程 JSON。
  static Future<String> projectOpenMkui({required String filePath}) async {
    await ensureInitialized();
    return api.projectOpenMkui(filePath: filePath);
  }

  /// 从字节流读取工程 JSON。
  static Future<String> projectOpenMkuiBytes({
    required Uint8List mkuiBytes,
    required String virtualName,
  }) async {
    await ensureInitialized();
    return api.projectOpenMkuiBytes(
      mkuiBytes: mkuiBytes,
      virtualName: virtualName,
    );
  }

  /// 从桌面归档读取 manifest JSON。
  static Future<String> projectReadManifest({required String filePath}) async {
    await ensureInitialized();
    return api.projectReadManifest(filePath: filePath);
  }

  /// 从字节流读取 manifest JSON。
  static Future<String> projectReadManifestBytes({
    required Uint8List mkuiBytes,
  }) async {
    await ensureInitialized();
    return api.projectReadManifestBytes(mkuiBytes: mkuiBytes);
  }

  /// 读取桌面 UTF-8 文件。
  static Future<String> projectReadTextFile({required String filePath}) async {
    await ensureInitialized();
    return api.projectReadTextFile(filePath: filePath);
  }

  /// 写入桌面 UTF-8 文本。
  static Future<void> projectWriteTextFile({
    required String filePath,
    required String content,
  }) async {
    await ensureInitialized();
    api.projectWriteTextFile(filePath: filePath, content: content);
  }

  /// 向桌面工程提交快照并返回版本索引 JSON。
  static Future<String> versionCommit({
    required String filePath,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  }) async {
    await ensureInitialized();
    return api.versionCommit(
      filePath: filePath,
      documentJson: documentJson,
      message: message,
      versionTag: versionTag,
      author: author,
    );
  }

  /// 在内存中提交快照；bytes 为更新后归档，json 为版本索引。
  static Future<BridgeBytesAndJson> versionCommitBytes({
    required Uint8List existingMkuiBytes,
    required String documentJson,
    required String message,
    String? versionTag,
    String? author,
  }) async {
    await ensureInitialized();
    return api.versionCommitBytes(
      existingMkuiBytes: existingMkuiBytes,
      documentJson: documentJson,
      message: message,
      versionTag: versionTag,
      author: author,
    );
  }

  /// 读取桌面工程的版本索引 JSON。
  static Future<String> versionList({required String filePath}) async {
    await ensureInitialized();
    return api.versionList(filePath: filePath);
  }

  /// 读取内存归档的版本索引 JSON。
  static Future<String> versionListBytes({required Uint8List mkuiBytes}) async {
    await ensureInitialized();
    return api.versionListBytes(mkuiBytes: mkuiBytes);
  }

  /// 读取桌面工程的指定快照 JSON。
  static Future<String> versionLoadSnapshot({
    required String filePath,
    required String commitId,
  }) async {
    await ensureInitialized();
    return api.versionLoadSnapshot(filePath: filePath, commitId: commitId);
  }

  /// 读取内存归档的指定快照 JSON。
  static Future<String> versionLoadSnapshotBytes({
    required Uint8List mkuiBytes,
    required String commitId,
  }) async {
    await ensureInitialized();
    return api.versionLoadSnapshotBytes(
      mkuiBytes: mkuiBytes,
      commitId: commitId,
    );
  }

  /// 将桌面工程的指定快照导出为独立工程。
  static Future<void> versionExportCommit({
    required String sourcePath,
    required String targetPath,
    required String commitId,
  }) async {
    await ensureInitialized();
    api.versionExportCommit(
      sourcePath: sourcePath,
      targetPath: targetPath,
      commitId: commitId,
    );
  }

  /// 将指定快照导出为独立工程字节流。
  static Future<Uint8List> versionExportCommitBytes({
    required Uint8List sourceMkuiBytes,
    required String commitId,
  }) async {
    await ensureInitialized();
    return api.versionExportCommitBytes(
      sourceMkuiBytes: sourceMkuiBytes,
      commitId: commitId,
    );
  }

  /// 对文档运行协议预检并返回报告 JSON。
  static Future<String> protocolPreflight({
    required String documentJson,
  }) async {
    await ensureInitialized();
    return api.protocolPreflight(documentJson: documentJson);
  }

  /// 读取内置生成预设清单 JSON。
  static Future<String> codegenLoadPresets() async {
    await ensureInitialized();
    return api.codegenLoadPresets();
  }

  /// 读取内置基底模板 JSON。
  static Future<String> codegenLoadBuiltinBaseLib() async {
    await ensureInitialized();
    return api.codegenLoadBuiltinBaseLib();
  }

  /// 解析 TOML 配置并返回配置 JSON。
  static Future<String> codegenParseProfile({
    required String profileToml,
  }) async {
    await ensureInitialized();
    return api.codegenParseProfile(profileToml: profileToml);
  }

  /// 校验配置、文档和代码文件，返回诊断清单 JSON。
  static Future<String> codegenValidateProfile({
    required String profileToml,
    required String documentJson,
    required String codeFilesJson,
  }) async {
    await ensureInitialized();
    return api.codegenValidateProfile(
      profileToml: profileToml,
      documentJson: documentJson,
      codeFilesJson: codeFilesJson,
    );
  }

  /// 在内存渲染代码预览并返回文件和诊断 JSON。
  static Future<String> codegenPreview({
    required String documentJson,
    required String codegenJson,
    String? mkuiName,
  }) async {
    await ensureInitialized();
    return api.codegenPreview(
      documentJson: documentJson,
      codegenJson: codegenJson,
      mkuiName: mkuiName,
    );
  }

  /// 解析给定源码文本的函数目录；path 为逻辑文件名。
  static Future<String> codegenParseCodefile({
    required String path,
    required String content,
    required String prefix,
  }) async {
    await ensureInitialized();
    return api.codegenParseCodefile(
      path: path,
      content: content,
      prefix: prefix,
    );
  }

  /// 从给定源码文本更新函数块，返回编辑结果 JSON。
  static Future<String> codegenUpsertCodeNode({
    required String path,
    required String content,
    required String prefix,
    required String specJson,
  }) async {
    await ensureInitialized();
    return api.codegenUpsertCodeNode(
      path: path,
      content: content,
      prefix: prefix,
      specJson: specJson,
    );
  }

  /// 将 CMake 模块写入桌面目录并返回接入信息 JSON。
  static Future<String> codegenExportCmake({
    required String targetDir,
    required String mkuiFileName,
    required String prefix,
    String? version,
    String? baseUrl,
  }) async {
    await ensureInitialized();
    return api.codegenExportCmake(
      targetDir: targetDir,
      mkuiFileName: mkuiFileName,
      prefix: prefix,
      version: version,
      baseUrl: baseUrl,
    );
  }

  /// 在内存生成 CMake 模块和接入片段。
  static Future<BridgeCmakeText> codegenRenderCmakeBundle({
    required String mkuiFileName,
    required String prefix,
    String? version,
    String? baseUrl,
  }) async {
    await ensureInitialized();
    return api.codegenRenderCmakeBundle(
      mkuiFileName: mkuiFileName,
      prefix: prefix,
      version: version,
      baseUrl: baseUrl,
    );
  }

  /// 向桌面目录导出源码并返回文件清单和诊断 JSON。
  static Future<String> codegenExportSources({
    required String documentJson,
    required String codegenJson,
    required String targetDir,
    required bool includeCustomScaffold,
    String? mkuiName,
  }) async {
    await ensureInitialized();
    return api.codegenExportSources(
      documentJson: documentJson,
      codegenJson: codegenJson,
      targetDir: targetDir,
      includeCustomScaffold: includeCustomScaffold,
      mkuiName: mkuiName,
    );
  }

  /// 打包生成源码；json 含 writtenFiles 条目路径和 diagnostics。
  static Future<BridgeBytesAndJson> codegenExportSourcesZipBytes({
    required String documentJson,
    required String codegenJson,
    required bool includeCustomScaffold,
    String? mkuiName,
  }) async {
    await ensureInitialized();
    return api.codegenExportSourcesZipBytes(
      documentJson: documentJson,
      codegenJson: codegenJson,
      includeCustomScaffold: includeCustomScaffold,
      mkuiName: mkuiName,
    );
  }
}

/// M0 依赖冒烟：用 FRB 的平台适配列表往返一个不能用 double 精确表示的整数。
Future<BigInt> probeBridgeInt64() async {
  final words = frb.Int64List(1);
  words[0] = (BigInt.one << 53) + BigInt.one;
  return words[0];
}
