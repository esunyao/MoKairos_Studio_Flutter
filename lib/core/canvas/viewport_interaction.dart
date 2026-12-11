part of 'protocol_canvas_viewport.dart';

/// Flutter 将同一鼠标后续按下/松开的按钮编码在 move.buttons 中。
/// 保留单一指针所有权，避免中键抢占编辑拖动时意外提交。
class _ProtocolCanvasViewportState extends ConsumerState<ProtocolCanvasViewport>
    with WidgetsBindingObserver {
  Size _size = Size.zero;
  bool _fitted = false;
  final _focus = FocusNode();
  int? _pointer;
  bool _panning = false, _middle = false, _alt = false, _space = false;
  Offset _last = Offset.zero, _panStart = Offset.zero;
  ({Duration time, Offset point})? _middleTap;
  Offset? _pendingCursor;
  bool _cursorScheduled = false;
  EditorUiState get _ui => ref.read(editorUiProvider);
  EditorUiNotifier get _notifier => ref.read(editorUiProvider.notifier);

  @override
  void initState() {
    super.initState();
    widget.controller._view = this;
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void didUpdateWidget(ProtocolCanvasViewport old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller._view = null;
      widget.controller._view = this;
    }
    if (old.editable != widget.editable && _pointer != null) {
      if (!_panning) old.onEditCancel?.call();
      _pointer = null;
      _panning = false;
    }
  }

  @override
  void dispose() {
    widget.controller._view = null;
    HardwareKeyboard.instance.removeHandler(_key);
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    super.dispose();
  }

  bool _key(KeyEvent e) {
    final pressed = e is! KeyUpEvent;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight) {
      final alt = HardwareKeyboard.instance.isAltPressed;
      if (_alt != alt) setState(() => _alt = alt);
    }
    if (key == LogicalKeyboardKey.space && _space != pressed) {
      final focus = FocusManager.instance.primaryFocus?.context;
      if (!pressed ||
          focus?.findAncestorWidgetOfExactType<EditableText>() == null) {
        setState(() => _space = pressed);
      }
    }
    return false;
  }

  @override
  void didChangeViewFocus(ui.ViewFocusEvent event) {
    if (event.viewId == View.of(context).viewId &&
        event.state == ui.ViewFocusState.unfocused) {
      _cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _cancel();
  }

  void _cancel() {
    if (_pointer != null && !_panning) widget.onEditCancel?.call();
    setState(() {
      _pointer = null;
      _panning = _middle = _alt = _space = false;
      _middleTap = null;
    });
    _clearCursor();
  }

  Offset _screenToCanvas(Offset local) {
    final s = _ui;
    return (local - Offset(s.offsetX, s.offsetY)) / s.scale;
  }

  void _apply(CanvasViewportTransform Function(Size) compute) {
    if (_size.isEmpty) return;
    final v = compute(_size);
    _notifier.setViewport(v.scale, v.offset.dx, v.offset.dy);
  }

  void _clearCursor() {
    _pendingCursor = null;
    if (_ui.cursorRm != null) _notifier.setCursorRm(null);
  }

  void _cursor(Offset local) {
    if (!(Offset.zero & _size).contains(local)) {
      _clearCursor();
      return;
    }
    _pendingCursor = local;
    if (_cursorScheduled) return;
    _cursorScheduled = true;
    WidgetsBinding.instance.scheduleFrameCallback((_) {
      _cursorScheduled = false;
      final local = _pendingCursor;
      if (!mounted || local == null) return;
      final rm = widget.controller.canvasToRm(_screenToCanvas(local));
      if (_ui.cursorRm != rm) _notifier.setCursorRm(rm);
    });
  }

  void _startPan(PointerEvent event, bool middle) {
    _pointer = event.pointer;
    _panStart = _last = event.localPosition;
    _middle = middle;
    setState(() => _panning = true);
    if (!middle) return;
    final previous = _middleTap;
    if (previous != null &&
        event.timeStamp - previous.time < const Duration(milliseconds: 320) &&
        (_last - previous.point).distance < 8) {
      _middleTap = null;
      widget.controller.fit();
    } else {
      _middleTap = (time: event.timeStamp, point: _last);
    }
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    final middle = e.buttons & kMiddleMouseButton != 0;
    final left = e.buttons & kPrimaryMouseButton != 0;
    if (!middle && !left) return;
    _focus.requestFocus();
    if (middle ||
        _alt ||
        _space ||
        _ui.activeTool == CanvasTool.pan ||
        !widget.editable) {
      _startPan(e, middle);
    } else {
      _pointer = e.pointer;
      widget.onEditDown?.call(e, _screenToCanvas(e.localPosition));
    }
    _cursor(e.localPosition);
  }

  void _move(PointerMoveEvent e) {
    _cursor(e.localPosition);
    if (_pointer != e.pointer) return;
    final middle = e.buttons & kMiddleMouseButton != 0;
    if (middle && !_middle) {
      if (!_panning) widget.onEditCancel?.call();
      _startPan(e, true);
      return;
    }
    if (_panning) {
      if ((_middle && !middle) ||
          (!_middle && e.buttons & kPrimaryMouseButton == 0)) {
        _endPan();
        return;
      }
      final delta = e.localPosition - _last;
      _last = e.localPosition;
      if ((_last - _panStart).distance >= 8) _middleTap = null;
      if (delta != Offset.zero) {
        final s = _ui;
        _notifier.setViewport(
          s.scale,
          s.offsetX + delta.dx,
          s.offsetY + delta.dy,
        );
      }
    } else if (e.buttons & kPrimaryMouseButton != 0) {
      widget.onEditMove?.call(e, _screenToCanvas(e.localPosition));
    } else {
      _pointer = null;
      widget.onEditUp?.call(e, _screenToCanvas(e.localPosition));
    }
  }

  void _endPan() {
    _pointer = null;
    _middle = false;
    setState(() => _panning = false);
  }

  void _up(PointerUpEvent e) {
    if (_pointer != e.pointer || e.buttons & kMiddleMouseButton != 0) return;
    if (_panning) {
      _endPan();
    } else {
      _pointer = null;
      widget.onEditUp?.call(e, _screenToCanvas(e.localPosition));
    }
  }

  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || e.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final s = _ui;
      final v = computeWheelZoom(
        oldScale: s.scale,
        oldOffset: Offset(s.offsetX, s.offsetY),
        pointerLocal: e.localPosition,
        deltaY: e.scrollDelta.dy,
      );
      _notifier.setViewport(v.scale, v.offset.dx, v.offset.dy);
      _cursor(e.localPosition);
    });
  }

  @override
  Widget build(BuildContext context) {
    // 状态切片的 copyWith 会复制可见层集合。用位掩码按值比较，隔离高频光标更新。
    final s = ref.watch(
      editorUiProvider.select(
        (s) => (
          layers: s.visibleLayers.fold(0, (mask, n) => mask | (1 << n)),
          team: s.previewTeam,
          grid: s.showGrid,
          background: s.showBackground,
          opacity: s.backgroundOpacity,
          tool: s.activeTool,
          scale: s.scale,
          offset: Offset(s.offsetX, s.offsetY),
          bytes: s.customBackgroundBytes,
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        if (!_fitted && _size.width > 240 && _size.height > 240) {
          _fitted = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.controller.fit();
          });
        }
        final grab =
            !widget.editable || _alt || _space || s.tool == CanvasTool.pan;
        return Focus(
          focusNode: _focus,
          onKeyEvent: (_, event) {
            if (widget.editable ||
                event is! KeyDownEvent ||
                HardwareKeyboard.instance.isControlPressed ||
                HardwareKeyboard.instance.isMetaPressed ||
                HardwareKeyboard.instance.isAltPressed) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.keyG) {
              _notifier.toggleGrid();
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.keyB) {
              _notifier.toggleBackground();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              MouseRegion(
                cursor: _panning
                    ? SystemMouseCursors.grabbing
                    : grab
                    ? SystemMouseCursors.grab
                    : s.tool == CanvasTool.select
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.precise,
                onExit: (_) => _clearCursor(),
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: (e) {
                    if (_pointer == null || _pointer == e.pointer) _cancel();
                  },
                  onPointerHover: (e) => _cursor(e.localPosition),
                  onPointerSignal: _signal,
                  child: RepaintBoundary(
                    child: _ReferenceImage(
                      bytes: s.bytes,
                      builder: (image) => CustomPaint(
                        painter: ProtocolCanvasPainter(
                          frame: widget.frame,
                          previewTeam: s.team,
                          visibleLayers: {
                            for (var i = 0; i < 10; i++)
                              if (s.layers & (1 << i) != 0) i,
                          },
                          showGrid: s.grid,
                          showBackground: s.background,
                          backgroundOpacity: s.opacity,
                          backgroundImage: image,
                          scale: s.scale,
                          offset: s.offset,
                          simOverrides: widget.simOverrides,
                          transientOverrides: widget.editable
                              ? widget.transientOverrides
                              : const {},
                          paintOverlay: widget.editable
                              ? widget.paintOverlay
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 8,
                right: 8,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _ViewportControls(
                      controller: widget.controller,
                      scale: s.scale,
                      grid: s.grid,
                      background: s.background,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
