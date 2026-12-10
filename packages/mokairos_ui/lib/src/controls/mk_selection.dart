import 'package:material_ui/material_ui.dart';

import '../menu/mk_popup.dart';
import '../theme/mk_shape.dart';
import '../theme/mk_surface.dart';

/// 选项按映射的迭代顺序显示；value 与 onChanged 均使用业务值。
class MkSelect<T> extends StatelessWidget {
  const MkSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = onChanged != null && options.isNotEmpty;
    final anchor = DecoratedBox(
      decoration: ShapeDecoration(
        color: SurfaceLevel.block.colorOf(colors),
        shape: MkShape.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                options[value] ?? '—',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.expand_more, size: 16),
          ],
        ),
      ),
    );
    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        child: Opacity(opacity: .5, child: anchor),
      );
    }
    return MkPopupButton(
      items: [
        for (final option in options.entries)
          MkPopupMenuItem(
            label: option.value,
            checked: option.key == value,
            onPressed: () => onChanged!(option.key),
          ),
      ],
      child: anchor,
    );
  }
}

/// 块级槽与实心主色区分互斥选项，保留 Material 的键盘与语义行为。
class MkSegmentedControl<T> extends StatelessWidget {
  const MkSegmentedControl({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return SegmentedButton<T>(
      segments: [
        for (final option in options.entries)
          ButtonSegment(value: option.key, label: Text(option.value)),
      ],
      selected: {if (options.containsKey(value)) value},
      emptySelectionAllowed: !options.containsKey(value),
      onSelectionChanged: onChanged == null
          ? null
          : (set) => onChanged!(set.single),
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        backgroundColor: SurfaceLevel.block.colorOf(colors),
        selectedBackgroundColor: colors.primary,
        foregroundColor: colors.onSurface,
        selectedForegroundColor: colors.onPrimary,
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
