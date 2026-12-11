# Flutter 主应用

| 启动方式 | 入口与用途 |
| --- | --- |
| 默认 | `MoKairosApp` 进入工程大厅（`/`）。打开工程后，`/editor` 进入协议画布编辑器，`/simulator` 进入本地遥测模拟器，`/codegen` 显示代码生成占位页。 |
| `--dart-define=MOKAIROS_DEPS_SMOKE=true` | M1 依赖与 Rust 引擎探针，桌面端还读取原生窗口标题。两个开关同时开启时优先进入此页。 |
| `--dart-define=MOKAIROS_UI_GALLERY=true` | M3 设计系统展示页，可检查双主题、三档液态玻璃、弹簧菜单、通知、弹窗与协议控件。 |

## 模块入口

| 模块 | 职责 |
| --- | --- |
| [应用外壳](../app/app.dart)与[路由表](../app/router/app_router.dart) | 装配 Riverpod、路由、共享玻璃与通知宿主。外壳协调顶栏、快捷键和版本抽屉。 |
| [工程大厅](../features/launchpad/launchpad_view.dart) | 提供最近工程、搜索筛选、新建向导与设置。桌面按路径记录最近工程，快照提交落盘后立即更新卡片。Web 按工程 ID 记录，重新选择文件并核对归档 ID 后才进入未保存守卫。四套起始模板来自协议包的 `starterTemplates`。 |
| [版本抽屉](../features/version_control/version_drawer.dart) | 提交、对比、回滚与导出历史快照。跨页面操作经核心层协调。 |
| [编辑工作区](../features/editor/editor_workspace.dart) | 组合工具栏、图层与画面侧栏、编辑舞台和属性检查器。文档状态负责图元编辑和撤销，编辑会话保存选择、剪贴板、可见图层和参考底图字节。 |
| [共享画布](../core/canvas/) | 编辑器与模拟器共用 1920×1080 协议绘制器、命中算法和缩放平移视口。编辑舞台负责选择与变换手柄，模拟器以只读模式使用视口。 |
| [本地遥测模拟器](../features/simulator/simulator_view.dart) | 在画面副本上应用遥测覆盖，预览动态图元，从报文抽屉查看本地编码的协议帧与原始字节。 |
| [活动画面诊断](../core/state/document_diagnostics_provider.dart) | `documentDiagnosticsProvider` 随文档更新，按当前画面和机器人角色提供分包预算、预检问题及错误和警告计数。 |
| [核心状态](../core/state/) | 管理偏好、工程、文档与撤销历史、编辑器界面、模拟器、代码生成、版本历史七类业务状态。 |
| [文件](../core/files/file_gateway.dart)、[偏好](../core/storage/prefs_storage.dart)与[引擎](../core/services/mkui_engine_gateway.dart)门面 | 为业务层封装文件选择、偏好持久化和 Rust 调用。桌面工程使用路径，Web 工程使用归档字节流。 |
| [未保存守卫](../core/unsaved_guard/unsaved_guard.dart) | 在工程替换、离开工作区或关闭窗口时协调保存、丢弃和取消。 |

## 复现 M1 冒烟

在仓库根执行 `pwsh -File tool/build_rust.ps1`。Windows 使用 `flutter run -d windows --debug --dart-define=MOKAIROS_DEPS_SMOKE=true`。Web 使用 `flutter build web --dart-define=MOKAIROS_DEPS_SMOKE=true`，再以普通 HTTP 服务托管 `build/web/`，在 Chrome 打开。Web 的 `isWasm=true` 表示 Rust 代码在浏览器 WASM 模块中运行。

| 任务 | 入口 |
| --- | --- |
| 查看启动模式分派和冒烟调用 | [main.dart](../main.dart) |
| 构建动态库和 WASM | [构建脚本说明](../../tool/doc/README.md) |
| 调用工程、版本和预检接口 | [桥接包说明](../../packages/mokairos_bridge/doc/README.md) |
| 查找启动与组件测试 | [测试导航](../../test/AGENTS.md) |
