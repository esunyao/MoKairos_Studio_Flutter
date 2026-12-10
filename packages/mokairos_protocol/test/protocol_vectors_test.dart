// 按任务分工直接引用实现模块，公共导出由维护者管理。
// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:test/test.dart';

import '../lib/src/protocol/crc_and_frame.dart';
import '../lib/src/protocol/models.dart';

Uint8List _hex(String hex) => Uint8List.fromList([
  for (final byte in hex.split(' ')) int.parse(byte, radix: 16),
]);

void main() async {
  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:mokairos_protocol/mokairos_protocol.dart'),
  );
  final file = File.fromUri(
    library!.resolve(
      '../../../rust/crates/mokairos-codegen/tests/fixtures/protocol-vectors.json',
    ),
  );
  final fixture = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  List<Map<String, dynamic>> vectors(String group) =>
      (fixture[group] as List).cast<Map<String, dynamic>>();
  for (final (key, crc) in [
    ('crc8Vectors', calcCrc8),
    ('crc16Vectors', calcCrc16),
  ]) {
    for (final (index, v) in vectors(key).indexed) {
      test('$key #$index', () {
        expect(crc(_hex(v['inputHex'])), v['expected']);
      });
    }
  }
  for (final v in vectors('figureVectors')) {
    test('figure ${v['name']}', () {
      final graphic = MkuiGraphic.fromJson(v['graphic']);
      final operate = GraphicOperateType.values[v['operate'] as int];
      expect(encodeInteractionFigure(graphic, operate), _hex(v['expectedHex']));
    });
  }
  for (final v in vectors('groupPacketVectors')) {
    test('group ${v['name']}', () {
      final packets = encodeFramePackets(
        frame: MkuiFrame.fromJson(v['frame']),
        senderId: v['senderId'],
        receiverId: v['receiverId'],
        startSeq: v['startSeq'],
        operate: GraphicOperateType.values[v['operate'] as int],
      );
      final expected = (v['expectedFramesHex'] as List).cast<String>().map(
        _hex,
      );
      expect(packets, hasLength(expected.length));
      for (final (index, bytes) in expected.indexed) {
        expect(packets[index].rawBytes, bytes, reason: 'packet $index');
      }
      expect(packets.every((p) => p.crcValid), isTrue);
    });
  }
  for (final v in vectors('fullFrameVectors')) {
    test('frame ${v['name']}', () {
      final graphic = MkuiGraphic.fromJson(v['graphic']);
      final frame = MkuiFrame(id: 'f', name: 'Telemetry', graphics: [graphic]);
      final packet = encodeFramePackets(
        frame: frame,
        senderId: v['senderId'],
        receiverId: v['receiverId'],
        startSeq: v['seq'],
        operate: GraphicOperateType.values[v['operate'] as int],
      ).single;
      expect(packet.rawBytes, _hex(v['expectedHex']));
      expect(packet.crcValid, isTrue);
    });
  }

  test('拒绝截断、起始字节、长度、头校验和载荷损坏', () {
    final original = _hex(vectors('fullFrameVectors').first['expectedHex']);
    for (final index in [0, 1, 4, 13, original.length - 1]) {
      final broken = Uint8List.fromList(original);
      broken[index] ^= 1;
      // 独立检验帧头，重算尾校验防止仅由 CRC16 检出。
      if (index <= 4) {
        final tail = broken.length - 2;
        ByteData.sublistView(broken).setUint16(
          tail,
          calcCrc16(Uint8List.sublistView(broken, 0, tail)),
          Endian.little,
        );
      }
      expect(verifyRefereeFrame(broken), isFalse, reason: 'byte $index');
    }
    expect(verifyRefereeFrame(Uint8List(0)), isFalse);
    expect(
      verifyRefereeFrame(
        Uint8List.sublistView(original, 0, original.length - 1),
      ),
      isFalse,
    );
    expect(formatHexBytes(Uint8List.fromList([0, 10, 255])), '00 0A FF');
  });

  test('浮点半值、极大有限值及非有限输入', () {
    expect(scaleFloatToInt32(-0.0015), -1);
    expect(scaleFloatToInt32(-0.00051), -1);
    expect(scaleFloatToInt32(-0.0005), 0);
    expect(scaleFloatToInt32(0.0005), 1);
    expect(scaleFloatToInt32(-double.maxFinite), -2147483648);
    expect(scaleFloatToInt32(double.maxFinite), 2147483647);
    for (final value in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(scaleFloatToInt32(value), 0);
    }
  });

  test('动态过滤、已知分组排序、孤儿组追加及序号回绕', () {
    final line = MkuiGraphic.fromJson(
      vectors('figureVectors').first['graphic'],
    );
    final text = MkuiGraphic.fromJson(
      vectors('fullFrameVectors').first['graphic'],
    );
    final frame = MkuiFrame(
      id: 'f',
      name: 'Status',
      groups: const [
        MkuiGroup(id: 'a', name: 'A'),
        MkuiGroup(id: 'b', name: 'B'),
      ],
      graphics: [
        line.copyWith(groupId: 'missing', figureName: 'm', dynamic: true),
        line.copyWith(groupId: 'b', figureName: 'b', dynamic: true),
        line.copyWith(groupId: 'a', figureName: 's', dynamic: false),
        text.copyWith(groupId: 'a', figureName: 't', dynamic: true),
      ],
    );
    final packets = encodeFramePackets(
      frame: frame,
      senderId: 103,
      receiverId: 359,
      operate: GraphicOperateType.modify,
      onlyDynamic: true,
      startSeq: 255,
      direction: 'RX',
    );
    expect(packets.map((p) => p.rawBytes[3]), [255, 0, 1]);
    expect(packets.map((p) => p.rawBytes[13]), 'tbm'.codeUnits);
    expect(packets.map((p) => p.totalBytes), [60, 30, 30]);
    expect(packets.every((p) => p.direction == 'RX' && p.crcValid), isTrue);
  });
}
