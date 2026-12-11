import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/files/file_gateway.dart';
import '../../core/services/project_coordinator.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';
import 'editor_actions.dart';

part 'sidebar_layers.dart';
part 'sidebar_frames.dart';

enum _Tab { layers, frames, background }

/// 三个侧栏标签共享底部过滤条，其状态仅影响当前编辑会话。
class LeftSidebar extends ConsumerStatefulWidget {
  const LeftSidebar({super.key});
  @override
  ConsumerState<LeftSidebar> createState() => _LeftSidebarState();
}

class _LeftSidebarState extends ConsumerState<LeftSidebar> {
  _Tab tab = _Tab.layers;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentProvider.select((s) => s.doc));
    final frame = ref.watch(documentProvider.select((s) => s.activeFrame));
    final mask = ref.watch(
      editorUiProvider.select(
        (s) =>
            s.visibleLayers.fold<int>(0, (bits, layer) => bits | (1 << layer)),
      ),
    );
    final counts = <int, int>{};
    for (final g in frame?.graphics ?? const <MkuiGraphic>[]) {
      counts.update(g.layer, (n) => n + 1, ifAbsent: () => 1);
    }
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MkSegmentedControl(
            value: tab,
            options: const {
              _Tab.layers: '图层',
              _Tab.frames: '画面',
              _Tab.background: '底图',
            },
            onChanged: (v) => setState(() => tab = v),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (tab) {
              _Tab.layers =>
                frame == null ? const SizedBox.shrink() : _Layers(frame: frame),
              _Tab.frames => _Frames(doc: state),
              _Tab.background => const _Background(),
            },
          ),
          const Divider(),
          MkLayerChipBar(
            visibleLayers: {
              for (var i = 0; i < 10; i++)
                if ((mask & (1 << i)) != 0) i,
            },
            countsByLayer: counts,
            onChanged: ref.read(editorUiProvider.notifier).setVisibleLayers,
          ),
        ],
      ),
    );
  }
}

class _Background extends ConsumerWidget {
  const _Background();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (visible, opacity, custom) = ref.watch(
      editorUiProvider.select(
        (s) => (
          s.showBackground,
          s.backgroundOpacity,
          s.customBackgroundBytes != null,
        ),
      ),
    );
    final ui = ref.read(editorUiProvider.notifier);
    return ListView(
      children: [
        Row(
          children: [
            Expanded(child: Text(custom ? '本地参考图' : '官方基准底图')),
            MkSwitch(value: visible, onChanged: (_) => ui.toggleBackground()),
          ],
        ),
        const Text('1920 × 1080 · 仅供画布参考，底图不会进入固件代码。'),
        const SizedBox(height: 12),
        Text('不透明度  ${(opacity * 100).round()}%'),
        MkSlider(
          value: opacity.clamp(.1, 1.0),
          min: .1,
          max: 1,
          divisions: 18,
          onChanged: ui.setBackgroundOpacity,
        ),
        MkButton(
          label: '选择本地参考图',
          onPressed: () async {
            try {
              final bytes = await ref
                  .read(fileGatewayProvider)
                  .pickImageBytes();
              if (context.mounted && bytes != null) {
                ui.setCustomBackgroundBytes(bytes);
              }
            } catch (error) {
              if (context.mounted) {
                MkToast.error(
                  context,
                  title: '读取参考图失败',
                  description: error.toString(),
                );
              }
            }
          },
        ),
        MkButton(
          label: '恢复官方图',
          variant: MkButtonVariant.ghost,
          onPressed: custom ? () => ui.setCustomBackgroundBytes(null) : null,
        ),
      ],
    );
  }
}

class _CreateRow extends StatefulWidget {
  const _CreateRow(this.label, this.icon, this.create);
  final String label;
  final IconData icon;
  final ValueChanged<String> create;
  @override
  State<_CreateRow> createState() => _CreateRowState();
}

class _CreateRowState extends State<_CreateRow> {
  final text = TextEditingController();
  void submit() {
    widget.create(text.text.trim());
    text.clear();
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: text,
          decoration: InputDecoration(isDense: true, labelText: widget.label),
          onSubmitted: (_) => submit(),
        ),
      ),
      _ActionIcon(widget.label, widget.icon, submit),
    ],
  );
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon(this.label, this.icon, this.action);
  final String label;
  final IconData icon;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: action,
    icon: Icon(icon, size: 16),
    constraints: const BoxConstraints.tightFor(width: 30, height: 32),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
  );
}
