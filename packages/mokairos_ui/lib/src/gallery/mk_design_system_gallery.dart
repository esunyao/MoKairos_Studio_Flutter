import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../controls/mk_controls.dart';
import '../feedback/mk_dialog.dart';
import '../feedback/mk_toast.dart';
import '../glass/liquid_glass.dart';
import '../menu/mk_context_menu.dart';
import '../menu/mk_popup.dart';
import '../protocol/mk_protocol_controls.dart';
import '../theme/mk_theme.dart';
import '../wrappers/mk_code_editor.dart';
import '../wrappers/mk_icons.dart';

/// 独立展示入口。主题与玻璃宿主包住 Navigator，路由浮层也使用同一张图集。
class MkDesignSystemGallery extends StatefulWidget {
  const MkDesignSystemGallery({super.key});
  @override
  State<MkDesignSystemGallery> createState() => _GalleryState();
}

class _GalleryState extends State<MkDesignSystemGallery> {
  var _light = false;
  var _mode = MkGlassMode.ultra;
  var _team = TeamSide.red;
  var _color = 0;
  var _layers = {for (var i = 0; i < 10; i++) i};
  var _weight = 2.0;
  var _language = MkCodeLanguage.cpp;
  late final _editor = MkCodeEditorController(
    text: 'constexpr int scale(int x) {\n  return x * 2;\n}',
  );
  var _feedback = '';
  String? _previousDiagnostic;

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MoKairos Studio · 组件展示',
    debugShowCheckedModeBanner: false,
    theme: MkTheme.light(),
    darkTheme: MkTheme.dark(),
    themeMode: _light ? ThemeMode.light : ThemeMode.dark,
    builder: (context, child) => MkWebContextMenuGuard(
      child: LiquidGlassScope(
        settings: MkGlassSettings(mode: _mode),
        child: LiquidGlassHost(child: MkToastHost(child: child!)),
      ),
    ),
    home: Builder(builder: _page),
  );

  Widget _page(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ColoredBox(
              color: context.mkTokens.chromeSurface,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 24,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(MkIcons.layers, color: colors.primary, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'MoKairos Studio',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    MkSegmentedControl<MkGlassMode>(
                      value: _mode,
                      options: const {
                        MkGlassMode.off: '关闭',
                        MkGlassMode.standard: '标准',
                        MkGlassMode.ultra: '极致',
                      },
                      onChanged: (value) => setState(() => _mode = value),
                    ),
                    MkIconButton(
                      icon: _light ? MkIcons.darkTheme : MkIcons.lightTheme,
                      tooltip: _light ? '切换至暗色' : '切换至浅色',
                      onPressed: () => setState(() => _light = !_light),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1140),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _optics(context),
                        const SizedBox(height: 12),
                        _diagnostics(context),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final interaction = _interaction(context);
                            final protocol = _protocol();
                            if (constraints.maxWidth < 720) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  interaction,
                                  const SizedBox(height: 12),
                                  protocol,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: interaction),
                                const SizedBox(width: 12),
                                Expanded(flex: 2, child: protocol),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _section('代码编辑器', [
                          MkSelect<MkCodeLanguage>(
                            value: _language,
                            options: const {
                              MkCodeLanguage.cpp: 'C++',
                              MkCodeLanguage.c: 'C',
                              MkCodeLanguage.toml: 'TOML',
                              MkCodeLanguage.plain: '纯文本',
                            },
                            onChanged: (value) =>
                                setState(() => _language = value),
                          ),
                          SizedBox(
                            height: 160,
                            child: MkCodeEditor(
                              controller: _editor,
                              language: _language,
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _optics(BuildContext context) => SizedBox(
    height: 148,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _OpticalGrid()),
          Align(
            alignment: const Alignment(-.65, 0),
            child: MkGlassPanel(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 16,
                ),
                child: Text(
                  '液态玻璃',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(.65, .35),
            child: MkGlassPanel(
              style: LiquidGlassStyle.lens(Theme.of(context).colorScheme),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Icon(Icons.center_focus_strong),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _diagnostics(BuildContext context) => ListenableBuilder(
    listenable: MkGlassDiagnostics.changes,
    builder: (context, _) {
      final status =
          'M3 Glass: shaderLoaded=${MkGlassDiagnostics.shaderLoaded} '
          'shaderFailed=${MkGlassDiagnostics.shaderFailed} '
          'isShaderFilterSupported=${ui.ImageFilter.isShaderFilterSupported} '
          'mode=${LiquidGlassScope.effectiveModeOf(context).name} '
          'panes=${LiquidGlassHost.debugLastCapture?.panes.length ?? 0}';
      if (_previousDiagnostic != status) {
        _previousDiagnostic = status;
        debugPrint(status);
      }
      return Text(
        status,
        style: MkTypography.mono(color: context.colorScheme.onSurfaceVariant),
      );
    },
  );

  Widget _section(String title, List<Widget> children) => MkSurfaceCard(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          ...children,
        ],
      ),
    ),
  );

  List<MkPopupEntry> _menu(BuildContext context) => [
    MkPopupMenuItem(
      label: '复制样式',
      shortcut: 'Ctrl+C',
      onPressed: () => MkToast.info(context, title: '已复制样式'),
    ),
    MkPopupMenuItem(
      label: '对齐方式',
      subItems: [
        MkPopupMenuItem(
          label: '左对齐',
          onPressed: () => setState(() => _feedback = '左对齐'),
        ),
        MkPopupMenuItem(
          label: '居中',
          onPressed: () => setState(() => _feedback = '居中'),
        ),
      ],
    ),
    const MkPopupDivider(),
    const MkPopupMenuItem(label: '移除', disabled: true, danger: true),
  ];

  Widget _interaction(BuildContext context) => _section('桌面交互', [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        MkPopupButton(
          items: _menu(context),
          child: const Padding(
            padding: EdgeInsets.all(10),
            child: Text('操作菜单 ▾'),
          ),
        ),
        MkContextMenuRegion(
          items: _menu(context),
          child: const Padding(
            padding: EdgeInsets.all(10),
            child: Text('右键菜单区'),
          ),
        ),
        MkButton(
          label: '对话框',
          variant: MkButtonVariant.secondary,
          onPressed: () => showMkDialog<void>(
            context,
            builder: (ctx) => MkDialogFrame(
              title: '组件预览',
              actions: [
                MkButton(label: '完成', onPressed: () => Navigator.pop(ctx)),
              ],
              child: const Text('浮层使用当前主题与玻璃档位。'),
            ),
          ),
        ),
        MkButton(
          label: '未保存更改',
          variant: MkButtonVariant.secondary,
          onPressed: () async {
            final result = await showMkUnsavedChangesDialog(context);
            if (!mounted) return;
            setState(
              () => _feedback = switch (result) {
                MkUnsavedChoice.saveAndContinue => '保存并继续',
                MkUnsavedChoice.discard => '已放弃更改',
                _ => '已取消',
              },
            );
          },
        ),
      ],
    ),
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final entry in {
          MkToastTone.info: '信息',
          MkToastTone.success: '成功',
          MkToastTone.warn: '警告',
          MkToastTone.error: '错误',
        }.entries)
          MkButton(
            label: entry.value,
            variant: MkButtonVariant.secondary,
            size: MkButtonSize.sm,
            onPressed: () => MkToast.show(
              context,
              tone: entry.key,
              title: '${entry.value}通知',
              description: '悬停可暂停倒计时',
            ),
          ),
      ],
    ),
    if (_feedback.isNotEmpty) Text(_feedback),
    SizedBox(
      width: 200,
      child: MkNumberStepper(
        label: '线宽',
        unit: 'px',
        value: _weight,
        min: 1,
        max: 32,
        step: 1,
        onChanged: (value) => setState(() => _weight = value),
      ),
    ),
    Row(
      children: [
        for (final level in SurfaceLevel.values)
          Expanded(
            child: ColoredBox(
              color: level.colorOf(context.colorScheme),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  level.name,
                  textAlign: TextAlign.center,
                  style: MkTypography.mono(),
                ),
              ),
            ),
          ),
      ],
    ),
  ]);

  Widget _protocol() => _section('协议控件', [
    MkTeamToggle(
      team: _team,
      onChanged: (team) => setState(() => _team = team),
    ),
    MkProtocolColorPicker(
      value: _color,
      team: _team,
      onChanged: (value) => setState(() => _color = value),
    ),
    MkLayerChipBar(
      visibleLayers: _layers,
      countsByLayer: const {0: 2, 3: 1},
      onChanged: (value) => setState(() => _layers = value),
    ),
  ]);
}

/// 高反差斜带与细网格使折射位移、磨砂以及边缘色散可直接对照。
class _OpticalGrid extends CustomPainter {
  const _OpticalGrid();
  @override
  void paint(Canvas canvas, Size size) {
    const colors = [
      Color(0xff253e53),
      Color(0xff359eab),
      Color(0xffbde79c),
      Color(0xffedb776),
      Color(0xff9a5776),
    ];
    final paint = Paint();
    canvas.drawColor(colors.first, BlendMode.src);
    for (var i = -4; i < size.width / 62 + 1; i++) {
      final x = i * 62.0;
      final path = Path()
        ..moveTo(x, 0)
        ..relativeLineTo(62, 0)
        ..relativeLineTo(size.height, size.height)
        ..relativeLineTo(-62, 0)
        ..close();
      canvas.drawPath(path, paint..color = colors[i % colors.length]);
    }
    paint.color = const Color(0x66ffffff);
    for (double x = 0; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 14) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_OpticalGrid oldDelegate) => false;
}
