import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart'
    show TeamSide, getProtocolColorHex, rmProtocolColors;

import '../theme/mk_shape.dart';
import '../theme/mk_tokens.dart';

/// 属性面板使用的协议色板。多选混态不标记任何一个色号。
class MkProtocolColorPicker extends StatelessWidget {
  const MkProtocolColorPicker({
    super.key,
    required this.value,
    required this.team,
    required this.onChanged,
    this.isMixed = false,
  });

  final int? value;
  final TeamSide team;
  final ValueChanged<int> onChanged;
  final bool isMixed;

  static Color _preview(int id, TeamSide side) => Color(
    0xff000000 |
        int.parse(getProtocolColorHex(id, side).substring(1), radix: 16),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: isMixed ? '协议颜色，多种颜色' : '协议颜色',
      child: GridView.count(
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        crossAxisCount: 5,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        mainAxisExtent: 27 + MediaQuery.textScalerOf(context).scale(11) * 1.4,
        children: [
          for (final color in rmProtocolColors)
            Builder(
              builder: (context) {
                final selected = !isMixed && value == color.id;
                final label = '${color.id} ${color.label}';
                final hex = getProtocolColorHex(color.id, team);
                return Semantics(
                  label: label,
                  selected: selected,
                  button: true,
                  child: Tooltip(
                    message:
                        '$label · ${team == TeamSide.red ? '红方' : '蓝方'} $hex',
                    excludeFromSemantics: true,
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: MkRadius.xs,
                        side: selected
                            ? BorderSide(color: scheme.primary, width: 2)
                            : BorderSide.none,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onChanged(color.id),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 14,
                              child: color.id == 0
                                  ? Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ColoredBox(
                                          color: _preview(0, TeamSide.blue),
                                        ),
                                        ClipPath(
                                          clipper: const _RedHalf(),
                                          child: ColoredBox(
                                            color: _preview(0, TeamSide.red),
                                          ),
                                        ),
                                      ],
                                    )
                                  : ColoredBox(color: _preview(color.id, team)),
                            ),
                            const SizedBox(height: 2),
                            ExcludeSemantics(
                              child: Text(
                                '${color.id}',
                                style: MkTypography.mono(
                                  color: scheme.onSurface,
                                  fontSize: 11,
                                ).copyWith(height: 1.2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// 左上与右下各占半个色块，分界处不插入过渡色。
class _RedHalf extends CustomClipper<Path> {
  const _RedHalf();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_RedHalf oldClipper) => false;
}
