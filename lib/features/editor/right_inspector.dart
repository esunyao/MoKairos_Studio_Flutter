import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/document_diagnostics_provider.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';

part 'inspector_geometry.dart';
part 'inspector_field.dart';
part 'inspector_overview.dart';

/// 会话在光标移动时复制集合。订阅集合内容可保持输入框和滚动区稳定。
final class _Selection {
  const _Selection(this.ids);
  final Set<String> ids;
  @override
  bool operator ==(Object other) =>
      other is _Selection && setEquals(ids, other.ids);
  @override
  int get hashCode => Object.hashAllUnordered(ids);
}

/// 按活动画面的真实选区呈现预算、单选属性或批量编辑。
class RightInspector extends ConsumerWidget {
  const RightInspector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(documentProvider.select((s) => s.activeFrame));
    final ids = ref
        .watch(editorUiProvider.select((s) => _Selection(s.selectedIds)))
        .ids;
    final team = ref.watch(editorUiProvider.select((s) => s.previewTeam));
    final graphics =
        frame?.graphics.where((g) => ids.contains(g.id)).toList() ?? [];
    if (frame == null) return const Center(child: Text('无活动画面'));
    if (graphics.isEmpty) return const _Overview();
    final first = graphics.first;
    final single = graphics.length == 1;
    final doc = ref.read(documentProvider.notifier);
    final selectedIds = graphics.map((g) => g.id).toList();
    void update(MkuiGraphic Function(MkuiGraphic) change) {
      try {
        doc.updateGraphicsBatch(selectedIds, change);
      } on ArgumentError catch (error) {
        MkToast.error(
          context,
          title: '无法更新图元',
          description: error.message.toString(),
        );
      }
    }

    final sameColor = graphics.every((g) => g.color == first.color);
    final sameLayer = graphics.every((g) => g.layer == first.layer);
    final sameGroup = graphics.every((g) => g.groupId == first.groupId);
    final group = MkSelect<String>(
      value: sameGroup ? first.groupId : '',
      options: {for (final group in frame.groups) group.id: group.name},
      onChanged: (id) => update((g) => g.copyWith(groupId: id)),
    );
    return SingleChildScrollView(
      key: ValueKey(single ? first.id : 'batch'),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: single
                    ? Wrap(
                        spacing: 6,
                        children: [
                          MkBadge(label: first.kind.meta.label),
                          Text(
                            '#${first.figureName}',
                            style: MkTypography.mono(),
                          ),
                        ],
                      )
                    : Text('批量编辑（${graphics.length} 个图元）'),
              ),
              IconButton(
                tooltip: '删除选中图元',
                color: context.colorScheme.error,
                icon: const Icon(MkIcons.delete, size: 18),
                onPressed: () {
                  doc.deleteGraphics(selectedIds);
                  ref.read(editorUiProvider.notifier).clearSelection();
                },
              ),
            ],
          ),
          if (single) ...[
            const _Heading('命名与变量绑定'),
            _InspectorField(
              label: '展示名称',
              value: first.displayName,
              commit: (v) => update((g) => g.copyWith(displayName: v)),
            ),
            _InspectorField(
              label: '协议短名（≤3 B）',
              value: first.figureName,
              validate: (v) {
                if (!isValidFigureName(v)) return '请输入 1–3 个可见 ASCII 字符';
                if (frame.graphics.any(
                  (g) => g.id != first.id && g.figureName == v,
                )) {
                  return '此短名已在当前画面使用';
                }
                return null;
              },
              commit: (v) => update((g) => g.copyWith(figureName: v)),
            ),
            const Text('所属分组'),
            group,
            _InspectorField(
              label: '固件变量键（varKey）',
              value: first.varKey ?? '',
              commit: (v) =>
                  update((g) => g.copyWith(varKey: v.isEmpty ? null : v)),
            ),
            const _Heading('几何变换 · RM 左下角原点'),
            _Geometry(graphic: first, update: update),
          ],
          const _Heading('裁判系统外观'),
          MkProtocolColorPicker(
            value: sameColor ? first.color : null,
            isMixed: !sameColor,
            team: team,
            onChanged: (v) => update((g) => g.copyWith(color: v)),
          ),
          MkNumberStepper(
            label: '线宽',
            value: first.lineWidth.clamp(1, 1023).toDouble(),
            min: 1,
            max: 1023,
            onChanged: (v) => update((g) => g.copyWith(lineWidth: v.toInt())),
          ),
          const Text('协议图层'),
          MkSelect<int>(
            value: sameLayer ? first.layer : -1,
            options: {for (int i = 0; i <= 9; i++) i: '图层 L$i'},
            onChanged: (v) => update((g) => g.copyWith(layer: v)),
          ),
          if (!single) ...[const Text('所属分组'), group],
          Row(
            children: [
              const Expanded(child: Text('动态刷新图元')),
              MkSwitch(
                value: graphics.every((g) => g.dynamic),
                onChanged: (v) => update((g) => g.copyWith(dynamic: v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}
