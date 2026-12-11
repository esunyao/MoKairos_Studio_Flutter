import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../services/mkui_engine_gateway.dart';
import 'archive_file_stub.dart'
    if (dart.library.io) 'archive_file_io.dart'
    as archive;

export 'package:file_selector/file_selector.dart' show XTypeGroup;

/// 测试可在桌面驱动 Web 字节流，正式环境由编译目标决定。
final versionWebProvider = Provider<bool>((ref) => kIsWeb);

final fileGatewayProvider = Provider<MkFileGateway>(
  (ref) => FileSelectorGateway(ref.watch(engineGatewayProvider)),
);

/// 浏览器选择的归档只读持有自己的缓冲区。
@immutable
final class PickedMkui {
  PickedMkui({required this.fileName, this.filePath, Uint8List? bytes})
    : bytes = bytes == null
          ? null
          : Uint8List.fromList(bytes).asUnmodifiableView();

  final String fileName;
  final String? filePath;
  final Uint8List? bytes;
}

@immutable
final class PickedRmui {
  const PickedRmui({required this.sourceName, required this.content});
  final String sourceName;
  final String content;
}

/// 文件选择器取消时返回 null，文本保存取消时返回 false。
abstract interface class MkFileGateway {
  Future<Uint8List?> pickImageBytes();
  Future<Uint8List> readArchiveBytes(String filePath);
  Future<void> writeArchiveBytesAtomically(String filePath, Uint8List bytes);
  Future<PickedMkui?> pickOpenMkui();
  Future<String?> pickSaveMkuiPath(String suggestedName);
  Future<void> downloadBytes({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  });
  Future<PickedRmui?> pickOpenRmui();
  Future<bool> saveTextFile({
    required String suggestedName,
    required String content,
    required List<XTypeGroup> acceptedTypeGroups,
  });
}

final class FileSelectorGateway implements MkFileGateway {
  const FileSelectorGateway(this.engineGateway);
  final MkuiEngineGateway engineGateway;

  @override
  Future<Uint8List> readArchiveBytes(String filePath) =>
      archive.readArchiveBytes(filePath);
  @override
  Future<void> writeArchiveBytesAtomically(String filePath, Uint8List bytes) =>
      archive.writeArchiveBytesAtomically(filePath, bytes);

  static const _mkui = XTypeGroup(label: 'MoKairos 工程', extensions: ['mkui']);
  static const _rmui = XTypeGroup(label: '兼容工程', extensions: ['rmui', 'json']);

  /// 所有平台都从被选文件读取内容，参考图不需要本地路径。
  @override
  Future<Uint8List?> pickImageBytes() async {
    const images = XTypeGroup(
      label: '参考底图',
      extensions: ['png', 'jpg', 'jpeg', 'webp'],
    );
    final file = await openFile(acceptedTypeGroups: [images]);
    return file?.readAsBytes();
  }

  @override
  Future<PickedMkui?> pickOpenMkui() async {
    final file = await openFile(acceptedTypeGroups: [_mkui]);
    if (file == null) return null;
    return PickedMkui(
      fileName: file.name,
      filePath: kIsWeb ? null : file.path,
      bytes: kIsWeb ? await file.readAsBytes() : null,
    );
  }

  @override
  Future<String?> pickSaveMkuiPath(String suggestedName) async {
    if (kIsWeb) return null;
    final location = await getSaveLocation(
      suggestedName: suggestedName,
      acceptedTypeGroups: [_mkui],
    );
    return location?.path;
  }

  @override
  Future<void> downloadBytes({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) async {
    if (!kIsWeb) throw UnsupportedError('浏览器下载仅适用于 Web');
    await XFile.fromData(
      bytes,
      name: fileName,
      mimeType: mimeType ?? 'application/octet-stream',
    ).saveTo('');
  }

  @override
  Future<PickedRmui?> pickOpenRmui() async {
    final file = await openFile(acceptedTypeGroups: [_rmui]);
    if (file == null) return null;
    return PickedRmui(
      sourceName: p.basenameWithoutExtension(file.name),
      content: await file.readAsString(encoding: utf8),
    );
  }

  @override
  Future<bool> saveTextFile({
    required String suggestedName,
    required String content,
    required List<XTypeGroup> acceptedTypeGroups,
  }) async {
    if (kIsWeb) {
      await downloadBytes(
        fileName: suggestedName,
        bytes: utf8.encode(content),
        mimeType: 'application/json',
      );
    } else {
      final location = await getSaveLocation(
        suggestedName: suggestedName,
        acceptedTypeGroups: acceptedTypeGroups,
      );
      if (location == null) return false;
      await engineGateway.projectWriteTextFile(
        filePath: location.path,
        content: content,
      );
    }
    return true;
  }
}
