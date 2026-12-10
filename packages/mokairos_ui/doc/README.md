# mokairos_ui

`mokairos_ui` 为 MoKairos Studio 的桌面与 Web 工作台提供主题、实体表面、玻璃浮层和交互控件。主题色、超椭圆和玻璃用于工作台外壳。协议图元的颜色与几何由协议层定义。

宿主通过 `package:mokairos_ui/mokairos_ui.dart` 导入下表中的 API。完整符号见[包级导出](../lib/mokairos_ui.dart)。

## 组件入口

| 用途 | API 与选择方式 |
| --- | --- |
| 主题与排版 | `MkTheme.dark()` 提供 Dark Studio，`MkTheme.light()` 提供 Light Precision。`context.mkTokens` 获取文字、状态、代码区等语义色。数值和代码使用 `MkTypography.mono()`，布局尺寸取自 `MkLayoutMetrics`。 |
| 实体表面与焦点 | `MkSurfaceCard` 通过 `SurfaceScope` 逐级抬升 `page → card → block → inset`，在 `inset` 封顶。`ElevatedSurfaceTheme` 为暗色浮层提供抬升后的色板，浅色沿用原阶梯。`MkShape`、`MkInputBorder` 和 `MkFocusRing` 统一控件外形与键盘焦点。 |
| 浮层材质 | 菜单、弹窗、通知等浮层优先用 `MkGlassPanel`。需要指定光学样式时使用 `LiquidGlassStyle`，例如菜单用 `menu`、模态框用 `alert`。密集表单、长列表和代码区使用实体表面。 |
| 菜单 | `MkPopupButton` 打开锚点菜单；`MkContextMenuRegion` 在指针位置或通过键盘打开上下文菜单。`MkPopupMenuItem` 与 `MkPopupDivider` 定义条目，`subItems` 提供子菜单。 |
| 通知与弹窗 | `MkToast.info/success/warn/error` 显示通知。`showMkDialog<T>` 搭配 `MkDialogFrame` 展示自定义内容；`showMkUnsavedChangesDialog` 返回 `MkUnsavedChoice`，由调用方处理保存、丢弃或取消。 |
| 桌面控件 | `MkButton`、`MkIconButton` 执行命令；`MkNumberStepper` 编辑数值；`MkSegmentedControl`、`MkSelect`、`MkSwitch`、`MkSlider` 接收选择；`MkTooltip`、`MkBadge` 提供提示和状态。 |
| 协议控件 | `MkProtocolColorPicker` 选择协议定义的九种色号，`MkLayerChipBar` 控制 L0–L9 的显示或隔离，`MkTeamToggle` 切换阵营。选择结果通过回调交给宿主。 |
| 编辑器与探针 | 通过 `MkIcons` 使用图标，通过 `MkCodeEditor` / `MkCodeEditorController` 编辑代码，通过 `MkFlowCanvas` / `MkFlowNodeItem` 显示节点。依赖兼容性探针 `MkDependencySmokePanel` 可直接放入 `Scaffold.body`，显示图标、C++ 编辑器和示例节点。 |

## 宿主挂载

在 `MaterialApp.builder` 中包住 `Navigator`，让页面、弹出的路由和通知共享同一个玻璃捕获宿主。以下示例使用 `material_ui` 的 `MaterialApp`，`home` 由宿主传入。

```dart
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

Widget buildWorkbench(Widget home) => MaterialApp(
  theme: MkTheme.light(),
  darkTheme: MkTheme.dark(),
  themeMode: ThemeMode.dark,
  builder: (context, child) => MkWebContextMenuGuard(
    child: LiquidGlassScope(
      settings: const MkGlassSettings(mode: MkGlassMode.ultra),
      child: LiquidGlassHost(child: MkToastHost(child: child!)),
    ),
  ),
  home: home,
);
```

从 `MkToastHost` 的后代上下文调用 `MkToast`。Web 外壳使用 `MkWebContextMenuGuard` 管理浏览器默认右键菜单，需要原生菜单的子树可使用 `MkWebContextMenuGuard.restore`。在仓库根运行 `flutter run -d windows --dart-define=MOKAIROS_UI_GALLERY=true` 可启动独立展示页；将 `windows` 换成 `chrome` 即可查看 Web 入口。

## 材质降级

| 条件 | 实际绘制路径 |
| --- | --- |
| `off` 或 `MediaQuery.highContrast` | `LiquidGlassScope.effectiveModeOf(context)` 返回 `off`，宿主关闭离屏捕获。`MkGlassPanel` 绘制超椭圆实底，暗色取 `block`、浅色取 `card`。 |
| `standard` | 共享背景图集，保留折射和磨砂，关闭 RGB 色散与双层雾化采样。 |
| `ultra`（默认） | 使用样式配置的折射、磨砂、色散和边缘高光，可给面板指定 `LiquidGlassRim`。 |
| 着色器资产加载失败 | 先尝试包内资产键，再尝试本地资产键，两者均失败时使用磨砂回退。读取 `MkGlassDiagnostics.shaderLoaded` 和 `shaderFailed` 可区分加载状态；`LiquidGlassHost.debugLastCapture` 提供最近一次捕获的只读诊断。 |

系统请求减少动效时，`context.motionDuration(duration)` 返回 `Duration.zero`。材质档位由 `LiquidGlassScope.effectiveModeOf(context)` 决定。

## 运行诊断与复核

展示页的诊断行同时显示 shader 的加载状态、后端的滤镜能力、有效档位和参与捕获的面板数。默认示例有两个面板，关闭材质后稳定值为 0，标准和极致档为 2。可用彩色网格检查真实采样，右侧透明透镜内部应保留网格，在透镜边缘观察位移与色散。属性表、代码区与色板使用实体表面。

在 Windows Impeller 和 Chrome CanvasKit 上分别用同一组控件验证。CanvasKit 上滤镜能力可为 `false`，玻璃仍通过 `Paint.shader` 绘制。透镜以包含实际坐标的超椭圆路径绘制，使两个后端对纹理采样位置的解释一致。包内像素回归使用偏离原点的透明面板与四色背景，检查标准及极致模式的最终合成像素。

[包内导航](../AGENTS.md) · [视觉规格](../../../doc/ui-spec.md) · [库选型](../../../doc/library.md)
