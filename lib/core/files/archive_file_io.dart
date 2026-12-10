import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

Future<Uint8List> readArchiveBytes(String filePath) async =>
    (await File(filePath).readAsBytes()).asUnmodifiableView();

/// 同目录写完并刷盘再替换，任何前置失败均保留目标文件。
Future<void> writeArchiveBytesAtomically(
  String filePath,
  Uint8List bytes,
) async {
  final snapshot = Uint8List.fromList(bytes);
  final temp = File(
    p.join(p.dirname(filePath), '.mokairos-${const Uuid().v4()}.tmp'),
  );
  await temp.create(exclusive: true);
  try {
    await temp.writeAsBytes(snapshot, flush: true);
    await temp.rename(filePath);
  } finally {
    if (await temp.exists()) await temp.delete();
  }
}
