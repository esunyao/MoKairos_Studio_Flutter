import 'dart:typed_data';

Future<Uint8List> readArchiveBytes(String filePath) async =>
    throw UnsupportedError('读取本地归档需要桌面文件系统');

Future<void> writeArchiveBytesAtomically(
  String filePath,
  Uint8List bytes,
) async => throw UnsupportedError('写入本地归档需要桌面文件系统');
