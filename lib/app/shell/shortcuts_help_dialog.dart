import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 大厅和工作区共用同一份指南。画布快捷键对应 M5 的编辑器。
class ShortcutsHelpDialog extends StatelessWidget {
  const ShortcutsHelpDialog({super.key});

  static Future<void> show(BuildContext context) =>
      showMkDialog<void>(context, builder: (_) => const ShortcutsHelpDialog());

  @override
  Widget build(BuildContext context) {
    final command = defaultTargetPlatform == TargetPlatform.macOS
        ? '⌘'
        : 'Ctrl';
    final groups = <String, Map<String, String>>{
      '画布平移与视口导航 · M5': {
        '中键拖动 / 空格拖动': '平移视口',
        '滚轮': '以指针为中心缩放',
        '$command + 0 / 1': '适应视口 / 原始比例',
      },
      '图元与工具切换 · M5': {
        'V / H': '选择 / 抓手',
        '1 / 2 / 3 / 4': '直线 / 矩形 / 正圆 / 椭圆',
        '5 / 6 / 7 / 8': '圆弧 / 浮点 / 整型 / 文本',
      },
      '图元编辑与坐标微调': {
        '$command + Z': '撤销编辑或版本回滚',
        '$command + Shift + Z': '重做',
        '方向键 / Shift + 方向键': '微调 / 大步移动（M5）',
      },
      '工程保存与界面显示': {
        '$command + S': '保存工程',
        '$command + Shift + S': '另存为',
        'F1 / ?': '打开或关闭本指南',
      },
    };
    void close() => Navigator.of(context).pop();
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f1): close,
        const CharacterActivator('?'): close,
      },
      child: Focus(
        autofocus: true,
        child: MkDialogFrame(
          maxWidth: 780,
          title: '快捷键操作指南',
          actions: [MkButton(label: '关闭', onPressed: close)],
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth >= 600
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final group in groups.entries)
                    SizedBox(
                      width: width,
                      child: MkSurfaceCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.key,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 8),
                            for (final row in group.value.entries)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Wrap(
                                  spacing: 8,
                                  children: [
                                    Text(row.key, style: MkTypography.mono()),
                                    Text(row.value),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
