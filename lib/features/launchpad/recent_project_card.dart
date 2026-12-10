import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 同一个打开或移除操作可从卡片和键盘、指针上下文菜单访问。
class RecentProjectCard extends StatelessWidget {
  const RecentProjectCard({
    super.key,
    required this.entry,
    required this.onOpen,
    required this.onRemove,
  });
  final RecentProjectEntry entry;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => MkContextMenuRegion(
    items: [
      MkPopupMenuItem(label: '打开工程', icon: MkIcons.openFile, onPressed: onOpen),
      const MkPopupDivider(),
      MkPopupMenuItem(
        label: '从最近列表移除',
        icon: MkIcons.delete,
        danger: true,
        onPressed: onRemove,
      ),
    ],
    child: MkSurfaceCard(
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.asset(
              'assets/images/rm-client-background.png',
              height: 80,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  MkIconButton(
                    icon: MkIcons.delete,
                    tooltip: '从最近列表移除',
                    onPressed: onRemove,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: entry.filePath,
                    child: Text(
                      entry.filePath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      MkBadge(
                        label: getRobotRoleMeta(entry.robotRole).shortLabel,
                        tone: MkBadgeTone.primary,
                      ),
                      MkBadge(label: '${entry.graphicCount} 图元'),
                      MkBadge(label: '${entry.commitCount} 版本'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
