import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/app_prefs_provider.dart';

/// 打开共享设置弹窗，所有即时偏好都由根偏好提供器持有。
Future<void> showSettingsDialog(BuildContext context) =>
    showMkDialog<void>(context, builder: (_) => const SettingsDialog());

class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key});

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  late final author = TextEditingController(
    text: ref.read(appPrefsProvider).authorName,
  );

  @override
  void dispose() {
    author.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPrefsProvider);
    final notifier = ref.read(appPrefsProvider.notifier);
    final glass = prefs.glassSettings;

    void updateGlass({
      MkGlassMode? mode,
      double? refractionScale,
      double? blurScale,
      double? tintOpacityScale,
    }) {
      final current = ref.read(appPrefsProvider).glassSettings;
      notifier.updateGlassSettings(
        MkGlassSettings(
          mode: mode ?? current.mode,
          refractionScale: refractionScale ?? current.refractionScale,
          blurScale: blurScale ?? current.blurScale,
          tintOpacityScale: tintOpacityScale ?? current.tintOpacityScale,
        ),
      );
    }

    return MkDialogFrame(
      title: '偏好设置',
      maxWidth: 600,
      actions: [
        MkButton(
          label: '保存',
          icon: MkIcons.save,
          onPressed: () async {
            await notifier.setAuthorName(author.text.trim());
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SettingLabel('界面主题'),
          MkSegmentedControl<ThemeMode>(
            value: prefs.themeMode,
            options: const {
              ThemeMode.dark: 'Dark Studio',
              ThemeMode.light: 'Light Precision',
            },
            onChanged: notifier.setThemeMode,
          ),
          const _SettingLabel('液态玻璃材质'),
          MkSegmentedControl<MkGlassMode>(
            value: glass.mode,
            options: const {
              MkGlassMode.off: '关闭 off',
              MkGlassMode.standard: '标准 standard',
              MkGlassMode.ultra: '极致 ultra',
            },
            onChanged: (mode) => updateGlass(mode: mode),
          ),
          if (glass.mode != MkGlassMode.off) ...[
            _ScaleControl(
              '折射强度',
              glass.refractionScale,
              (value) => updateGlass(refractionScale: value),
            ),
            _ScaleControl(
              '磨砂倍率',
              glass.blurScale,
              (value) => updateGlass(blurScale: value),
            ),
            _ScaleControl(
              '色调不透明度',
              glass.tintOpacityScale,
              (value) => updateGlass(tintOpacityScale: value),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: notifier.resetGlassSettings,
                child: const Text('恢复推荐默认'),
              ),
            ),
          ],
          const _SettingLabel('默认阵营预览色'),
          Align(
            alignment: Alignment.centerLeft,
            child: MkTeamToggle(
              team: prefs.defaultPreviewTeam,
              onChanged: notifier.setDefaultPreviewTeam,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: author,
            decoration: const InputDecoration(labelText: '版本提交作者署名'),
          ),
        ],
      ),
    );
  }
}

class _SettingLabel extends StatelessWidget {
  const _SettingLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _ScaleControl extends StatelessWidget {
  const _ScaleControl(this.label, this.value, this.onChanged);
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Row(
      children: [
        SizedBox(width: 90, child: Text(label)),
        Expanded(
          child: MkSlider(
            min: .5,
            max: 1.5,
            divisions: 20,
            value: value,
            label: value.toStringAsFixed(2),
            onChanged: onChanged,
          ),
        ),
        Text('${value.toStringAsFixed(2)}×'),
      ],
    ),
  );
}
