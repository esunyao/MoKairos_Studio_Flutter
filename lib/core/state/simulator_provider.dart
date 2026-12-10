import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

enum SimulatorMode { localMock, fromRobot, toReferee }

const maxPacketLogs = 500;

@immutable
class TelemetryOverride {
  const TelemetryOverride({
    this.value,
    this.text,
    this.startAngle,
    this.endAngle,
    this.endX,
    this.endY,
    this.color,
    this.visible,
  });
  final num? value;
  final String? text;
  final int? startAngle;
  final int? endAngle;
  final int? endX;
  final int? endY;
  final int? color;
  final bool? visible;
  TelemetryOverride copyWith({
    num? value,
    bool clearValue = false,
    String? text,
    bool clearText = false,
    int? startAngle,
    bool clearStartAngle = false,
    int? endAngle,
    bool clearEndAngle = false,
    int? endX,
    bool clearEndX = false,
    int? endY,
    bool clearEndY = false,
    int? color,
    bool clearColor = false,
    bool? visible,
    bool clearVisible = false,
  }) => TelemetryOverride(
    value: clearValue ? null : value ?? this.value,
    text: clearText ? null : text ?? this.text,
    startAngle: clearStartAngle ? null : startAngle ?? this.startAngle,
    endAngle: clearEndAngle ? null : endAngle ?? this.endAngle,
    endX: clearEndX ? null : endX ?? this.endX,
    endY: clearEndY ? null : endY ?? this.endY,
    color: clearColor ? null : color ?? this.color,
    visible: clearVisible ? null : visible ?? this.visible,
  );
}

@immutable
class SimulatorState {
  SimulatorState({
    this.mode = SimulatorMode.localMock,
    this.running = true,
    this.refreshHz = 10,
    this.baudRate = 115200,
    this.serialPort = 'COM4 (模拟占位)',
    Map<String, TelemetryOverride> overrides = const {},
    List<EncodedProtocolPacket> packetLogs = const [],
  }) : overrides = Map.unmodifiable(overrides),
       packetLogs = List.unmodifiable(packetLogs);
  final SimulatorMode mode;
  final bool running;
  final int refreshHz;
  final int baudRate;
  final String serialPort;
  final Map<String, TelemetryOverride> overrides;
  final List<EncodedProtocolPacket> packetLogs;
  SimulatorState copyWith({
    SimulatorMode? mode,
    bool? running,
    int? refreshHz,
    int? baudRate,
    String? serialPort,
    Map<String, TelemetryOverride>? overrides,
    List<EncodedProtocolPacket>? packetLogs,
  }) => SimulatorState(
    mode: mode ?? this.mode,
    running: running ?? this.running,
    refreshHz: refreshHz ?? this.refreshHz,
    baudRate: baudRate ?? this.baudRate,
    serialPort: serialPort ?? this.serialPort,
    overrides: overrides ?? this.overrides,
    packetLogs: packetLogs ?? this.packetLogs,
  );
}

final simulatorProvider = NotifierProvider<SimulatorNotifier, SimulatorState>(
  SimulatorNotifier.new,
);

/// 日志按最新在前排列，整批追加也遵守容量限制。
class SimulatorNotifier extends Notifier<SimulatorState> {
  @override
  SimulatorState build() => SimulatorState();
  void setMode(SimulatorMode mode) => state = state.copyWith(mode: mode);
  void setRunning(bool running) => state = state.copyWith(running: running);
  void setRefreshHz(int hz) {
    RangeError.checkValueInInterval(
      hz,
      1,
      RmProtocolLimits.maxCommandHz,
      'refreshHz',
    );
    state = state.copyWith(refreshHz: hz);
  }

  void setSerialConfig(String port, int baudRate) {
    if (baudRate <= 0) throw RangeError.value(baudRate, 'baudRate');
    state = state.copyWith(serialPort: port, baudRate: baudRate);
  }

  void setGraphicOverride(String id, TelemetryOverride patch) {
    final previous = state.overrides[id] ?? TelemetryOverride();
    state = state.copyWith(
      overrides: {
        ...state.overrides,
        id: previous.copyWith(
          value: patch.value,
          text: patch.text,
          startAngle: patch.startAngle,
          endAngle: patch.endAngle,
          endX: patch.endX,
          endY: patch.endY,
          color: patch.color,
          visible: patch.visible,
        ),
      },
    );
  }

  void resetOverrides() => state = state.copyWith(overrides: {});
  void appendPacketLogs(List<EncodedProtocolPacket> packets) {
    state = state.copyWith(
      packetLogs: packets.reversed
          .followedBy(state.packetLogs)
          .take(maxPacketLogs)
          .toList(),
    );
  }

  void clearPacketLogs() => state = state.copyWith(packetLogs: []);
}
