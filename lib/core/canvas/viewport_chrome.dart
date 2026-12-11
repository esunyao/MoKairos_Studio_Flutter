part of 'protocol_canvas_viewport.dart';

/// Flutter 图片缓存负责复用解码。每个视口独立持有当前 ImageInfo 引用。
class _ReferenceImage extends StatefulWidget {
  const _ReferenceImage({required this.bytes, required this.builder});
  final Uint8List? bytes;
  final Widget Function(ui.Image?) builder;
  @override
  State<_ReferenceImage> createState() => _ReferenceImageState();
}

class _ReferenceImageState extends State<_ReferenceImage> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final _listener = ImageStreamListener(_receive, onError: _error);

  void _receive(ImageInfo info, bool synchronous) {
    final previous = _image;
    setState(() => _image = info);
    previous?.dispose();
  }

  void _error(Object error, StackTrace? trace) {
    // 无法解码的参考图仍可继续编辑协议画板。
    if (_image == null) return;
    setState(() {
      _image?.dispose();
      _image = null;
    });
  }

  void _resolve() {
    final bytes = widget.bytes;
    final ImageProvider provider = bytes == null
        ? const AssetImage('assets/images/rm-client-background.png')
        : MemoryImage(bytes);
    final next = provider.resolve(createLocalImageConfiguration(context));
    if (_stream?.key == next.key) return;
    _stream?.removeListener(_listener);
    _image?.dispose();
    _image = null;
    _stream = next..addListener(_listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_ReferenceImage old) {
    super.didUpdateWidget(old);
    if (old.bytes != widget.bytes) _resolve();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_image?.image);
}

class _ViewportControls extends ConsumerWidget {
  const _ViewportControls({
    required this.controller,
    required this.scale,
    required this.grid,
    required this.background,
  });
  final ProtocolCanvasViewportController controller;
  final double scale;
  final bool grid, background;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.read(editorUiProvider.notifier);
    const divider = VerticalDivider(width: 12, indent: 6, endIndent: 6);
    return ElevatedSurfaceTheme(
      child: Builder(
        builder: (context) => MkGlassPanel(
          radius: 24,
          style: LiquidGlassStyle.pill(Theme.of(context).colorScheme),
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: SizedBox(
                height: 32,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MkButton(
                      label: '适应视口',
                      onPressed: controller.fit,
                      variant: MkButtonVariant.ghost,
                      size: MkButtonSize.sm,
                    ),
                    MkButton(
                      label: '${(scale * 100).round()}%',
                      onPressed: controller.zoom100,
                      variant: MkButtonVariant.ghost,
                      size: MkButtonSize.sm,
                    ),
                    divider,
                    MkIconButton(
                      icon: MkIcons.grid,
                      tooltip: '点阵',
                      shortcut: 'G',
                      selected: grid,
                      onPressed: ui.toggleGrid,
                    ),
                    MkIconButton(
                      icon: MkIcons.image,
                      tooltip: '底图',
                      shortcut: 'B',
                      selected: background,
                      onPressed: ui.toggleBackground,
                    ),
                    divider,
                    const _CursorReadout(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CursorReadout extends ConsumerWidget {
  const _CursorReadout();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final point = ref.watch(editorUiProvider.select((s) => s.cursorRm));
    return SizedBox(
      width: 116,
      child: Text(
        point == null ? 'RM (—, —)' : 'RM (${point.x}, ${point.y})',
        textAlign: TextAlign.center,
        style: MkTypography.mono(),
      ),
    );
  }
}
