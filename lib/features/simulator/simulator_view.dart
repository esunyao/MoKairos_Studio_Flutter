import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/canvas/protocol_canvas_viewport.dart';
import '../../core/state/document_diagnostics_provider.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';
import '../../core/state/simulator_provider.dart';

part 'packet_log_drawer.dart';
part 'simulator_control_panel.dart';
part 'telemetry_control.dart';

String _hex(int id) =>
    '0x${id.toRadixString(16).toUpperCase().padLeft(4, '0')}';

String _clientLabel(RobotRole2027 role, int? id, {String prefix = ''}) =>
    role == RobotRole2027.custom || id == null ? '无选手端' : '$prefix${_hex(id)}';

/// 只在编码用的画面副本上合并遥测，与共享视口读取同一份覆盖。
MkuiGraphic _applyOverride(MkuiGraphic g, TelemetryOverride? patch) {
  if (patch == null) return g;
  final graphic = g.copyWith(color: patch.color, visible: patch.visible);
  return switch (graphic) {
    ArcGraphic() => graphic.copyWith(
      startAngle: patch.startAngle,
      endAngle: patch.endAngle,
    ),
    LineGraphic() => graphic.copyWith(endX: patch.endX, endY: patch.endY),
    FloatGraphic() => graphic.copyWith(value: patch.value?.toDouble()),
    IntGraphic() => graphic.copyWith(value: patch.value?.round()),
    TextGraphic() => graphic.copyWith(text: patch.text),
    _ => graphic,
  };
}

/// 本地模拟通过既有状态切片共享身份、预览和日志。
class SimulatorView extends ConsumerStatefulWidget {
  const SimulatorView({super.key});

  @override
  ConsumerState<SimulatorView> createState() => _SimulatorViewState();
}

class _SimulatorViewState extends ConsumerState<SimulatorView> {
  final controller = ProtocolCanvasViewportController();
  late int nextSeq;

  @override
  void initState() {
    super.initState();
    final latest = ref.read(simulatorProvider).packetLogs.firstOrNull;
    nextSeq = latest == null ? 1 : (latest.rawBytes[3] + 1) & 0xff;
  }

  void _emit(GraphicOperateType operate) {
    final document = ref.read(documentProvider);
    final frame = document.activeFrame;
    if (frame == null) return;
    final sim = ref.read(simulatorProvider);
    final ids = deriveRobotAndClientIds(
      document.doc.robotRole,
      ref.read(editorUiProvider).previewTeam,
    );
    final packets = encodeFramePackets(
      frame: frame.copyWith(
        graphics: [
          for (final g in frame.graphics)
            _applyOverride(g, sim.overrides[g.id]),
        ],
      ),
      senderId: ids.robotId,
      receiverId: ids.clientId ?? 0,
      startSeq: nextSeq,
      operate: operate,
      onlyDynamic: operate == GraphicOperateType.modify,
      direction: sim.mode == SimulatorMode.fromRobot ? 'RX' : 'TX',
    );
    if (packets.isEmpty) return;
    nextSeq = (nextSeq + packets.length) & 0xff;
    ref.read(simulatorProvider.notifier).appendPacketLogs(packets);
  }

  void _change(String id, TelemetryOverride patch) {
    ref.read(simulatorProvider.notifier).setGraphicOverride(id, patch);
    if (ref.read(simulatorProvider).running) _emit(GraphicOperateType.modify);
  }

  @override
  Widget build(BuildContext context) {
    final document = ref.watch(documentProvider);
    final frame = document.activeFrame;
    if (frame == null) return const Center(child: Text('当前工程没有画面'));
    final role = document.doc.robotRole;
    final team = ref.watch(editorUiProvider.select((s) => s.previewTeam));
    final ids = deriveRobotAndClientIds(role, team);
    final editor = ref.read(editorUiProvider.notifier);
    final sim = ref.watch(simulatorProvider);
    return Row(
      children: [
        Expanded(
          child: Column(
            children: [
              Expanded(
                child: MkContextMenuRegion(
                  itemsBuilder: (_, _) {
                    final ui = ref.read(editorUiProvider);
                    return [
                      MkPopupMenuItem(label: '适应视口', onPressed: controller.fit),
                      MkPopupMenuItem(
                        label: '缩放到 100%',
                        onPressed: controller.zoom100,
                      ),
                      MkPopupMenuItem(
                        label: ui.showGrid ? '隐藏点阵网格' : '显示点阵网格',
                        onPressed: editor.toggleGrid,
                      ),
                      MkPopupMenuItem(
                        label: ui.showBackground ? '隐藏官方底图' : '显示官方底图',
                        onPressed: editor.toggleBackground,
                      ),
                    ];
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProtocolCanvasViewport(
                        controller: controller,
                        frame: frame,
                        editable: false,
                        simOverrides: sim.overrides,
                      ),
                      Positioned(
                        top: 10,
                        left: 12,
                        right: 12,
                        child: IgnorePointer(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ElevatedSurfaceTheme(
                              child: Builder(
                                builder: (context) => MkGlassPanel(
                                  radius: MkCorner.full,
                                  style: LiquidGlassStyle.pill(
                                    context.colorScheme,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          size: 8,
                                          semanticLabel: sim.running
                                              ? '监听中'
                                              : '已暂停',
                                          color: sim.running
                                              ? context.mkTokens.statusOk
                                              : context.colorScheme.outline,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            '只读模拟视口   ID: ${ids.robotId} → ${_clientLabel(role, ids.clientId)}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 192, child: PacketLogDrawer()),
            ],
          ),
        ),
        SizedBox(
          width: 312,
          child: SimulatorControlPanel(
            frame: frame,
            role: role,
            team: team,
            onOverride: _change,
            onBurst: () => _emit(GraphicOperateType.add),
          ),
        ),
      ],
    );
  }
}
