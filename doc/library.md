# 封装库选型与版本边界

本文件登记 MoKairos Studio（Flutter + Rust）经 M0/M1 兼容闸门实测锁定的核心封装库、封装边界与四端降级约定。实际解析版本以仓库根 [pubspec.lock](../pubspec.lock) 与 [Cargo.lock](../Cargo.lock) 为准；SDK 由维护者自行管理，严禁脚本自动下载、替换或降级。

## 1. 运行环境实测基线（2026-12-10）

- **Flutter / Dart**：Flutter `3.50.2` (stable) / Dart `3.14.2`（支持 Dart Pub Workspaces）
- **Rust 工具链**：`rustc 1.100.0` / `cargo 1.100.0` · 已安装 `wasm32-unknown-unknown` target
- **跨端桥接工具**：`flutter_rust_bridge_codegen 2.13.0` · `wasm-pack 0.15.1`

## 2. Dart / Flutter 封装库锁定清单（M0 闸门通过：`46c6bbb`）

全部首选封装库均已在 Flutter `3.50.2` / Dart `3.14.2` 上通过 `flutter analyze`、包级/应用单测及 **Windows Debug + Web JavaScript Release** 双端编译与实机冒烟验证：

| 能力 | 实测锁定版本 | 封装位置与边界 | 双端实测结论 |
| :--- | :--- | :--- | :--- |
| **Material 控件基础** | `material_ui 1.13.0` | 主应用 `lib/` 与 `packages/mokairos_ui` | Windows / Web 双端通过 |
| **状态管理** | `flutter_riverpod 3.5.0` | 仅限 `lib/core/` 与 `lib/features/`；严禁进入 `packages/mokairos_ui` 与 `packages/mokairos_protocol` | Windows / Web 双端通过 |
| **路由** | `go_router 18.2.0` | `lib/app/router` | Windows / Web 双端通过 |
| **Rust 跨四端桥接** | `flutter_rust_bridge 2.13.0` | `packages/mokairos_bridge` 统一门面（29 个桌面 FFI + Web 单线程 WASM 接口）；测试期引入 `archive ^4.5.2` 独立校验 ZIP/CRC32 | M1 已实测 Windows DLL 与 Chrome Web WASM 真实调用 |
| **跨四端文件对话** | `file_selector 1.1.0` | `lib/core/files/` 薄封装，覆盖 Win / Linux / macOS / Web | Windows / Web 双端通过 |
| **桌面窗口控制** | `window_manager 0.7.2` | `lib/app/window/`，经 `!kIsWeb` 条件隔离（零自研 C++） | Windows 原生标题读取通过；Web 安全隔离 |
| **偏好存储** | `shared_preferences 2.5.6` | `lib/core/storage/`，仅存主题、玻璃档位、作者署名等非敏感偏好 | Windows / Web 双端通过 |
| **DAG 节点编辑器** | `vyuh_node_flow 0.32.0` | 封装为 `packages/mokairos_ui` 内 `MkFlowCanvas` / `MkFlowNodeItem`（禁止向 `features/` 转导出原始类型） | M3 已封装；Windows / Web 双端与真实节点渲染通过 |
| **代码编辑器** | `re_editor 0.10.0` + `re_highlight 0.0.3` | 封装为 `packages/mokairos_ui` 内 `MkCodeEditor` / `MkCodeEditorController`（支持 C/C++/TOML/CMake 高亮） | M3 已封装；Windows / Web 双端与语法渲染通过 |
| **矢量图标** | `lucide_icons_flutter 4.0.5` | 封装为 `packages/mokairos_ui` 内 `MkIcons` 语义常量表（兼容 Flutter 3.47+ `IconData final`） | M3 已封装；Windows / Web 双端通过 |
| **液态玻璃** | 仓内自研 `packages/mokairos_ui/shaders/liquid_glass.frag` + `LiquidGlassHost` | `packages/mokairos_ui`，**零第三方玻璃库**；受限环境自动回退 `_frostFrom` 磨砂 | M3 已在 Windows Impeller 与 Chrome CanvasKit 实机验收真折射与色散 |
| **基础工具库** | `uuid 4.7.0`、`path 1.9.1`、`collection 1.19.1` | 共享包及 `lib/core/` | Windows / Web 双端通过 |

## 3. 已确认的跨四端技术边界

1. **Web 构建模式（Web JS + 单线程 Rust WASM，无需 COOP/COEP）**：
   - Flutter Web 发布采用默认 **JavaScript 目标**（`flutter build web`，CanvasKit 渲染），通过站点相对路径 `pkg/` 加载单线程 Rust WASM 引擎（`web/pkg/mokairos_frb.js` + `web/pkg/mokairos_frb_bg.wasm`）。
   - `flutter_rust_bridge.yaml` 固定 `default_dart_async: false`，不向 Web Worker 投递任务；`tool/build_rust.{ps1,sh}` 在 stable 工具链下使用 `wasm-pack --release --no-opt --target no-modules --no-typescript`（在 nightly 下通过 `-Ctarget-feature=-atomics` 禁用共享内存），M1 已在普通本地 HTTP 服务（`crossOriginIsolated=false`）的 Chrome 中实机验证通过。
   - 因 `re_editor 0.10.0` 间接依赖 `isolate_contactor` 引用 `dart:html`，Flutter 的 **Dart-to-WASM（`--wasm`）** 编译暂不启用；这不影响 Rust 侧 `mokairos-frb` 编译为 WASM 在浏览器内高速运行。
2. **第三方隔离守卫**：`packages/mokairos_ui/test/ui_layering_test.dart` 自动扫描 `packages/mokairos_ui/lib/**.dart`（含条件导入/导出）与 `pubspec.yaml`，强制禁止引入 `flutter_riverpod`、`mokairos`、`mokairos_bridge` 或未授权依赖，禁止向宿主转导出第三方原始包，并将 `mokairos_protocol` 读取限制在 `lib/src/protocol/`。

## 4. Rust Workspace 核心依赖（M1 已锁入 `Cargo.lock`：`877cb01`–`57bd060`）

- 归档与序列化：`serde 1`、`serde_json 1`、`rmp-serde 1`、`toml 0.8`、`zip 2`（`default-features = false, features = ["deflate"]`，纯 Rust 压缩兼容 `wasm32`）
- 模板与协议：`minijinja 2`、`sha2 0.10`、`hex 0.4`、`chrono 0.4`、`uuid 1`（`wasm32-unknown-unknown` 开启 `js` feature）、`thiserror 2`
- CLI（仅原生编译）：`clap 4`（通过 Cargo `cli` feature 门控，`mokairos-frb` 与 `mokairos-core` 禁用默认 feature 剥离 CLI）
- 桥接：`flutter_rust_bridge = "=2.13.0"`（严格锁定与已安装 `flutter_rust_bridge_codegen 2.13.0` 一致）

相关文档：[系统架构](architecture.md) · [视觉与玻璃规范](ui-spec.md) · [返回总纲](README.md)
