import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'constants.dart';
import 'models.dart';
import 'packet_budget.dart';

/// 生成低位优先的 CRC 查找表。
List<int> _crcTable(int polynomial) => List.generate(256, (byte) {
  var value = byte;
  for (var i = 0; i < 8; i++) {
    value = (value >> 1) ^ (value.isOdd ? polynomial : 0);
  }
  return value;
}, growable: false);

final _crc8Table = _crcTable(0x8c);
final _crc16Table = _crcTable(0x8408);

/// 帧头前四个字节的校验值。
int calcCrc8(Uint8List bytes) {
  var crc = 0xff;
  for (final byte in bytes) {
    crc = _crc8Table[crc ^ byte];
  }
  return crc;
}

/// 从帧头至载荷末字节的校验值。
int calcCrc16(Uint8List bytes) {
  var crc = 0xffff;
  for (final byte in bytes) {
    crc = (crc >> 8) ^ _crc16Table[(crc ^ byte) & 0xff];
  }
  return crc;
}

/// 有限数先缩放，再按半值向正无穷取整；无穷与 NaN 与 Rust 一致编码为零。
int scaleFloatToInt32(double value) {
  if (!value.isFinite) return 0;
  return (value * RmProtocolLimits.floatScaleFactor + 0.5)
      .clamp(RmProtocolLimits.int32Min, RmProtocolLimits.int32Max)
      .floor();
}

enum GraphicOperateType { noop, add, modify, delete }

int _packCoordinates(int low, int x, int y) =>
    (low & 0x3ff) | ((x & 0x7ff) << 10) | ((y & 0x7ff) << 21);

/// 编码短名和三个小端 32 位字。数值图元的第三个字直接保存有符号值。
Uint8List encodeInteractionFigure(
  MkuiGraphic graphic,
  GraphicOperateType operate,
) {
  final bytes = Uint8List(15);
  final name = utf8.encode(graphic.figureName);
  bytes.setRange(0, math.min(3, name.length), name);
  final data = ByteData.sublistView(bytes);
  int a = 0, b = 0, x, y, last;
  switch (graphic) {
    case LineGraphic(:final startX, :final startY, :final endX, :final endY) ||
        RectGraphic(:final startX, :final startY, :final endX, :final endY):
      x = startX;
      y = startY;
      last = _packCoordinates(0, endX, endY);
    case CircleGraphic():
      x = graphic.centerX;
      y = graphic.centerY;
      last = graphic.radius & 0x3ff;
    case EllipseGraphic():
      x = graphic.centerX;
      y = graphic.centerY;
      last = _packCoordinates(0, graphic.rx, graphic.ry);
    case ArcGraphic():
      x = graphic.centerX;
      y = graphic.centerY;
      a = graphic.startAngle;
      b = graphic.endAngle;
      last = _packCoordinates(0, graphic.rx, graphic.ry);
    case FloatGraphic():
      x = graphic.x;
      y = graphic.y;
      a = graphic.fontSize;
      last = scaleFloatToInt32(graphic.value);
    case IntGraphic():
      x = graphic.x;
      y = graphic.y;
      a = graphic.fontSize;
      last = graphic.value.clamp(
        RmProtocolLimits.int32Min,
        RmProtocolLimits.int32Max,
      );
    case TextGraphic():
      x = graphic.x;
      y = graphic.y;
      a = graphic.fontSize;
      b = math.min(
        RmProtocolLimits.maxTextUtf8Bytes,
        utf8.encode(graphic.text).length,
      );
      last = 0;
  }
  final flags =
      operate.index |
      (graphic.kind.protocolCode << 3) |
      ((graphic.layer & 0xf) << 6) |
      ((graphic.color & 0xf) << 10) |
      ((a & 0x1ff) << 14) |
      ((b & 0x1ff) << 23);
  data.setUint32(3, flags, Endian.little);
  data.setUint32(7, _packCoordinates(graphic.lineWidth, x, y), Endian.little);
  data.setUint32(11, last, Endian.little);
  return bytes;
}

/// 离线模拟器的帧记录及只读字节。
final class EncodedProtocolPacket {
  EncodedProtocolPacket._({
    required this.id,
    required this.timestamp,
    required this.direction,
    required this.subCmdId,
    required this.senderId,
    required this.receiverId,
    required this.itemCount,
    required this.summary,
    required this.rawBytes,
  });

  final String id, timestamp, direction, summary;
  final int subCmdId, senderId, receiverId, itemCount;
  final Uint8List rawBytes;
  int get cmdId => 0x0301;
  int get totalBytes => rawBytes.length;
  late final bool crcValid = verifyRefereeFrame(rawBytes);
}

int _packetSerial = 0;

/// 以小端写入交互头、载荷与校验；序号为循环的单字节值。
EncodedProtocolPacket buildRefereeUiPacket({
  required int subCmdId,
  required int senderId,
  required int receiverId,
  required int seq,
  required Uint8List content,
  required int itemCount,
  required String summary,
  String direction = 'TX',
}) {
  final length = 6 + content.length;
  RangeError.checkValueInInterval(length, 6, 0xffff, 'dataLength');
  final bytes = Uint8List(9 + length);
  final data = ByteData.sublistView(bytes);
  bytes[0] = 0xa5;
  data.setUint16(1, length, Endian.little);
  bytes[3] = seq & 0xff;
  bytes[4] = calcCrc8(Uint8List.sublistView(bytes, 0, 4));
  data.setUint16(5, 0x0301, Endian.little);
  data.setUint16(7, subCmdId, Endian.little);
  data.setUint16(9, senderId, Endian.little);
  data.setUint16(11, receiverId, Endian.little);
  bytes.setRange(13, 13 + content.length, content);
  final tail = bytes.length - 2;
  data.setUint16(
    tail,
    calcCrc16(Uint8List.sublistView(bytes, 0, tail)),
    Endian.little,
  );
  final now = DateTime.now();
  return EncodedProtocolPacket._(
    id: 'pkt_${now.microsecondsSinceEpoch}_${_packetSerial++}',
    timestamp: now.toIso8601String().substring(11, 23),
    direction: direction,
    subCmdId: subCmdId,
    senderId: senderId,
    receiverId: receiverId,
    itemCount: itemCount,
    summary: summary,
    rawBytes: bytes.asUnmodifiableView(),
  );
}

/// 校验裁判系统帧的起始字节、长度、帧头 CRC8 与整帧 CRC16。
bool verifyRefereeFrame(Uint8List frame) {
  if (frame.length < 9 || frame.first != 0xa5) return false;
  final data = ByteData.sublistView(frame);
  final tail = frame.length - 2;
  return frame.length == data.getUint16(1, Endian.little) + 9 &&
      frame[4] == calcCrc8(Uint8List.sublistView(frame, 0, 4)) &&
      data.getUint16(tail, Endian.little) ==
          calcCrc16(Uint8List.sublistView(frame, 0, tail));
}

/// 按画面分组顺序封帧，孤儿分组追加在末尾。动态模式先筛选再分包。
List<EncodedProtocolPacket> encodeFramePackets({
  required MkuiFrame frame,
  required int senderId,
  required int receiverId,
  required GraphicOperateType operate,
  bool onlyDynamic = false,
  int startSeq = 0,
  String direction = 'TX',
}) {
  final groups = {for (final g in frame.groups) g.id: <MkuiGraphic>[]};
  for (final g in frame.graphics) {
    if (!onlyDynamic || g.dynamic) (groups[g.groupId] ??= []).add(g);
  }
  final packets = <EncodedProtocolPacket>[];
  void append(int subCmdId, Uint8List content, int count, String summary) {
    packets.add(
      buildRefereeUiPacket(
        subCmdId: subCmdId,
        senderId: senderId,
        receiverId: receiverId,
        seq: startSeq + packets.length,
        content: content,
        itemCount: count,
        direction: direction,
        summary: summary,
      ),
    );
  }

  for (final items in groups.values) {
    final shapes = <MkuiGraphic>[];
    for (final g in items) {
      if (g is! TextGraphic) {
        shapes.add(g);
        continue;
      }
      final content = Uint8List(45)
        ..setRange(0, 15, encodeInteractionFigure(g, operate));
      final text = utf8.encode(g.text);
      content.setRange(15, 15 + math.min(30, text.length), text);
      append(
        0x0110,
        content,
        1,
        '字符 [${g.figureName}] "${g.text.substring(0, math.min(12, g.text.length))}"',
      );
    }
    for (var i = 0; i < shapes.length; i += 7) {
      final chunk = shapes.sublist(i, math.min(i + 7, shapes.length));
      final format = shapePacketFormat(chunk.length);
      final content = Uint8List(format.bytes - 15);
      for (var slot = 0; slot < chunk.length; slot++) {
        content.setRange(
          slot * 15,
          (slot + 1) * 15,
          encodeInteractionFigure(chunk[slot], operate),
        );
      }
      append(
        format.subCmdId,
        content,
        chunk.length,
        '${chunk.length} 个图形 (${chunk.map((g) => g.figureName).join(', ')})',
      );
    }
  }
  return packets;
}

String formatHexBytes(Uint8List bytes) => bytes
    .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
    .join(' ');
