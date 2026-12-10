import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart' show TeamSide;

import '../theme/mk_shape.dart';
import '../theme/mk_tokens.dart';

/// 外壳阵营开关。滑块颜色属于外壳主题，色号零的预览色由协议包提供。
class MkTeamToggle extends StatelessWidget {
  const MkTeamToggle({super.key, required this.team, required this.onChanged});

  final TeamSide team;
  final ValueChanged<TeamSide> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<MkColorTokens>() ?? MkColorTokens.light;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return SizedBox(
      width: 64 + 4 * MediaQuery.textScalerOf(context).scale(12),
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: MkShape.sm,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  alignment: team == TeamSide.red
                      ? AlignmentDirectional.centerStart
                      : AlignmentDirectional.centerEnd,
                  child: FractionallySizedBox(
                    widthFactor: .5,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: MkShape.xs,
                        color: team == TeamSide.red
                            ? tokens.teamRed
                            : tokens.teamBlue,
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final side in TeamSide.values)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: team == side,
                        inMutuallyExclusiveGroup: true,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: MkRadius.xs,
                            onTap: () {
                              if (side != team) onChanged(side);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                side == TeamSide.red ? '红方' : '蓝方',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: team == side
                                      ? Colors.white
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
