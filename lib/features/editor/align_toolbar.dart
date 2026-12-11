import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';

/// 只订阅选区，指针读数和拖拽预览不参与浮条布局。
class AlignToolbar extends ConsumerWidget {
  const AlignToolbar({super.key});

  static const _operations = [
    (AlignOperation.left, '左对齐', MkIcons.alignLeft),
    (AlignOperation.centerX, '水平居中对齐', MkIcons.alignCenterX),
    (AlignOperation.right, '右对齐', MkIcons.alignRight),
    (AlignOperation.top, '顶对齐', MkIcons.alignTop),
    (AlignOperation.centerY, '垂直居中对齐', MkIcons.alignCenterY),
    (AlignOperation.bottom, '底对齐', MkIcons.alignBottom),
    (AlignOperation.distributeHorizontal, '水平等距分布', MkIcons.distributeH),
    (AlignOperation.distributeVertical, '垂直等距分布', MkIcons.distributeV),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      editorUiProvider.select((s) => s.selectedIds.length),
    );
    if (count == 0) return const SizedBox.shrink();
    final doc = ref.read(documentProvider.notifier);
    Set<String> selected() => ref.read(editorUiProvider).selectedIds;
    bool enabled(AlignOperation op) => switch (op) {
      AlignOperation.distributeHorizontal ||
      AlignOperation.distributeVertical => count >= 3,
      _ => count >= 2,
    };
    return ElevatedSurfaceTheme(
      child: Builder(
        builder: (context) => MkGlassPanel(
          radius: 32,
          style: LiquidGlassStyle.pill(Theme.of(context).colorScheme),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('已选 $count'),
                for (final (op, label, icon) in _operations)
                  MkIconButton(
                    icon: icon,
                    tooltip: label,
                    onPressed: enabled(op)
                        ? () => doc.alignGraphics(selected(), op)
                        : null,
                  ),
                MkIconButton(
                  icon: MkIcons.crosshair,
                  tooltip: '对齐到画布中心',
                  onPressed: () => doc.alignGraphicsToCanvasCenter(selected()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
