import 'dart:convert';
import 'dart:math';

import 'constants.dart';

/// 返回文本实际占用的 UTF-8 字节数。
int getUtf8ByteLength(String value) => utf8.encode(value).length;

final _invisibleOrNonAscii = RegExp(r'[^!-~]');
final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
final _varKey = RegExp(r'^[A-Za-z_][A-Za-z0-9_.]*$');

/// 编辑器短名只接受一至三个可见 ASCII 字符。
bool isValidFigureName(String name) =>
    name.isNotEmpty &&
    name.length <= RmProtocolLimits.maxFigureNameBytes &&
    !_invisibleOrNonAscii.hasMatch(name);

bool isValidCIdentifier(String name) => _identifier.hasMatch(name);
bool isValidVarKey(String name) => _varKey.hasMatch(name);

/// 在当前画面内分配短名。候选耗尽时显式失败，避免覆盖已有图元。
String allocateFigureName(Iterable<String> existingNames, {String? preferred}) {
  final used = existingNames is Set<String>
      ? existingNames
      : existingNames.toSet();
  final ascii = (preferred ?? '').replaceAll(_invisibleOrNonAscii, '');
  final candidate = ascii.substring(
    0,
    min(ascii.length, RmProtocolLimits.maxFigureNameBytes),
  );
  if (candidate.isNotEmpty && !used.contains(candidate)) return candidate;

  String numbered(String prefix, int index) =>
      prefix + index.toString().padLeft(2, '0');
  for (var i = 1; i <= 99; i++) {
    final name = numbered('g', i);
    if (!used.contains(name)) return name;
  }
  for (final prefix
      in 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) {
    for (var i = 0; i < 100; i++) {
      final name = numbered(prefix, i);
      if (!used.contains(name)) return name;
    }
  }
  for (var i = 0; i < 36 * 36 * 36; i++) {
    final name = i.toRadixString(36).padLeft(3, '0');
    if (!used.contains(name)) return name;
  }
  throw StateError('图元短名候选已耗尽');
}

final _random = Random.secure();

/// 文档持久化的内部 ID，沿用前缀、下划线与八位十六进制后缀格式。
String createStableId([String prefix = 'id']) {
  String word() => _random.nextInt(65536).toRadixString(16).padLeft(4, '0');
  return '${prefix}_${word()}${word()}';
}
