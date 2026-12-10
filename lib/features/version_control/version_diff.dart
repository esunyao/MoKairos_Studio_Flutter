import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 按协议引擎的画面与图元顺序展示变化，每个图元最多展开三个字段。
class VersionDiff extends StatelessWidget {
  const VersionDiff({super.key, required this.diff});
  final DocumentDiff diff;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mkTokens;
    final unchanged = diff.frameDiffs.isEmpty && diff.graphicDiffs.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            Text(
              '+${diff.addedCount}',
              style: TextStyle(color: tokens.statusOk),
            ),
            Text(
              '~${diff.modifiedCount}',
              style: TextStyle(color: tokens.statusWarn),
            ),
            Text(
              '-${diff.removedCount}',
              style: TextStyle(color: tokens.statusError),
            ),
          ],
        ),
        if (unchanged)
          Text('画面与图元完全一致', style: TextStyle(color: tokens.statusOk)),
        for (final frame in diff.frameDiffs)
          Text(switch (frame.kind) {
            'renamed' => '画面改名 · ${frame.beforeName} → ${frame.afterName}',
            'added' => '新增画面 · ${frame.afterName}',
            _ => '删除画面 · ${frame.beforeName}',
          }),
        for (final graphic in diff.graphicDiffs) ...[
          const SizedBox(height: 4),
          Text(
            '${switch (graphic.kind) {
              'added' => '新增',
              'removed' => '删除',
              _ => '修改',
            }} · ${graphic.frameName} / ${graphic.displayName} (${graphic.figureName})',
          ),
          for (final field in graphic.changes.take(3))
            Text(
              '${field.label}: ${field.before} → ${field.after}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ],
    );
  }
}
