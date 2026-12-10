import 'dart:math' as math;

import 'constants.dart';
import 'models.dart';

/// 每组最多取七个图形，最后一包使用能容纳余数的最小固定槽数。
({int subCmdId, int bytes}) shapePacketFormat(int count) => switch (count) {
  1 => (subCmdId: 0x0101, bytes: PacketTotalBytes.graphic1),
  2 => (subCmdId: 0x0102, bytes: PacketTotalBytes.graphic2),
  >= 3 && <= 5 => (subCmdId: 0x0103, bytes: PacketTotalBytes.graphic5),
  6 || 7 => (subCmdId: 0x0104, bytes: PacketTotalBytes.graphic7),
  _ => throw RangeError.range(count, 1, 7, 'count'),
};

/// 预算按图元首次出现的分组顺序统计；动态预算在每个全量切片内单独计费。
PacketBudgetReport calculatePacketBudget(
  MkuiFrame frame,
  RobotRole2027 robotRole,
) {
  final names = {for (final group in frame.groups) group.id: group.name};
  final groups = <String, List<MkuiGraphic>>{};
  for (final graphic in frame.graphics) {
    (groups[graphic.groupId] ??= []).add(graphic);
  }
  final slices = <GroupPacketSlice>[];
  var textCount = 0;
  var dynamicBytes = 0;
  for (final group in groups.entries) {
    final name = names[group.key] ?? '未分组';
    final shapes = <MkuiGraphic>[];
    for (final graphic in group.value) {
      if (graphic is! TextGraphic) {
        shapes.add(graphic);
        continue;
      }
      textCount++;
      if (graphic.dynamic) dynamicBytes += PacketTotalBytes.character;
      slices.add(
        GroupPacketSlice(
          groupId: group.key,
          groupName: name,
          subCmdId: 0x0110,
          itemCount: 1,
          packetBytes: PacketTotalBytes.character,
          dynamicCount: graphic.dynamic ? 1 : 0,
        ),
      );
    }
    for (var start = 0; start < shapes.length; start += 7) {
      final chunk = shapes.getRange(start, math.min(start + 7, shapes.length));
      final format = shapePacketFormat(chunk.length);
      final dynamicCount = chunk.where((g) => g.dynamic).length;
      if (dynamicCount > 0) {
        dynamicBytes += shapePacketFormat(dynamicCount).bytes;
      }
      slices.add(
        GroupPacketSlice(
          groupId: group.key,
          groupName: name,
          subCmdId: format.subCmdId,
          itemCount: chunk.length,
          packetBytes: format.bytes,
          dynamicCount: dynamicCount,
        ),
      );
    }
  }
  final fullBytes = slices.fold(0, (sum, s) => sum + s.packetBytes);
  final dynamicSlices = slices.where((s) => s.dynamicCount > 0).length;
  final activeBytes = dynamicBytes > 0 ? dynamicBytes : fullBytes;
  final activePackets = dynamicSlices > 0 ? dynamicSlices : slices.length;
  final limit = getRobotRoleMeta(robotRole).bandwidthLimitBytesPerSec;
  const maxHz = RmProtocolLimits.maxCommandHz;
  final byteHz = activeBytes == 0 ? maxHz : limit ~/ activeBytes;
  final packetHz = activePackets == 0
      ? maxHz
      : math.max(1, maxHz ~/ activePackets);
  return PacketBudgetReport(
    frameId: frame.id,
    frameName: frame.name,
    totalGraphics: frame.graphics.length,
    shapeCount: frame.graphics.length - textCount,
    textCount: textCount,
    dynamicCount: frame.graphics.where((g) => g.dynamic).length,
    graphicPacketCount: slices.length - textCount,
    charPacketCount: textCount,
    totalPacketCount: slices.length,
    fullRefreshBytes: fullBytes,
    dynamicRefreshBytes: dynamicBytes,
    bandwidthLimitBytesPerSec: limit,
    estimatedRefreshHz: math.min(byteHz, packetHz),
    bandwidthRatioAt10Hz: activeBytes * 10 / limit,
    slices: slices,
  );
}
