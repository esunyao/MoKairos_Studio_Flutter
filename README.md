# MoKairos Studio

面向 **RoboMaster 2027 裁判系统串口 UI (`0x0301`)** 的跨平台可视化设计与嵌入式代码生成工作室，基于 **Flutter + Rust（`flutter_rust_bridge` v2）** 构建。

> **目标平台**：仅适配 **Windows / Linux / macOS / Web** 四个桌面与 Web 终端（永久不支持 Android / iOS 移动终端）。

---

## 核心能力

- **1920×1080 协议可视化编辑器**：严格遵循 2027 串口 UI 协议——8 类图元、硬锁 9 色只读常量、RM 左下角原点坐标系、画布内部零装饰绝对隔离、多选对齐、自定义玻璃右键菜单、快捷键与 80 步撤销重做。
- **`.mkui` 归档与包内版本控制**：标准 ZIP + MessagePack 二进制工程包，内建不可变历史快照提交、结构化 Diff 对比、带备份保护回滚、防 Zip Slip / 原子写入，以及 `.rmui`（v1/v2）双向导入导出。
- **HUD 本地遥测模拟器**：只读 1920×1080 模拟视口、2027 角色与链路限额仪表（30 Hz · 3720 B / 5120 B）、动态图元滑块驱动及真实 `0x0301` CRC8/CRC16 协议帧检视日志。
- **通用 C/C++ 代码生成与 CMake 接入**：由纯 Rust 引擎驱动的双模式（`mapping` / `api`）与双通道（`payload` / `frame`）代码生成、DAG 节点流与 C 代码无损双向同步、3 套官方开箱预设、以及 `MoKairosUI.cmake`（CMake 3.10+）直连整车固件工程。
- **跨四端桌面工业美学**：`Dark Studio` / `Light Precision` 双主题、四级 `SurfaceLevel` 明度阶梯、自研物理级 GLSL 液态玻璃（关闭 / 标准 / 极致三档）与弹簧变形玻璃菜单。

---

## 平台支持与架构边界

| 平台 | 运行形态 | Rust 引擎接入 | 当前状态 |
| :--- | :--- | :--- | :--- |
| **Windows** | 原生桌面应用 | FRB v2 原生 FFI (`mokairos_frb.dll`) | ✅ M1 引擎 · M3 Impeller GLSL 玻璃 · M4 外壳/关闭守卫/快照实机验收通过 |
| **Web** | 浏览器工作站（默认 JS 产物） | FRB v2 单线程 WebAssembly (`web/pkg/`) | ✅ M1 WASM · M3 CanvasKit 折射/色散 · M4 WASM `.mkui`/快照/守卫实测通过（无需 COOP/COEP；不启用 Dart `--wasm`） |
| **Linux** | 原生桌面应用 | FRB v2 原生 FFI (`libmokairos_frb.so`) | ⚙️ CMake 打包配置就位（待宿主环境验收） |
| **macOS** | 原生桌面应用 | FRB v2 原生 FFI (`libmokairos_frb.dylib`) | ⚙️ Xcode 脚本配置就位（待宿主环境验收） |

---

## 当前工程进度

仓库当前处于 **React + Tauri → Flutter + Rust** 分阶段重构期：

| 里程碑 | 阶段范围 | 状态 |
| :--- | :--- | :---: |
| **M0** | 治理规范、多级文档、Dart Pub Workspace、工具链与封装库兼容闸门 | ✅ 已完成 |
| **M1** | Rust 核心引擎迁移（`mokairos-codegen` / `mokairos-core` / `mokairos-frb`）与桌面 FFI / Web WASM 打通 | ✅ 已完成 |
| **M2** | 纯 Dart 2027 协议与代码生成领域引擎（`packages/mokairos_protocol`）及双端对齐 | ✅ 已完成 |
| **M3** | 视觉设计系统（`packages/mokairos_ui`：自研 GLSL 液态玻璃、SurfaceLevel 与弹簧菜单） | ✅ 已完成 |
| **M4** | 应用外壳、Riverpod 状态管理、工程大厅（Launchpad）与 `.mkui` 版本抽屉 | ✅ 已完成 |
| **M5** | 1920×1080 协议画布编辑器与 HUD 本地模拟器 | 🚧 进行中 |
| **M6** | 代码生成与 CMake 工作台（Wizard / Flow / Code / Export）与终审发布 | ⏳ 规划中 |

---

## 快速开始

### 环境基线

本仓库实测环境基线为 **Flutter `3.50.2` / Dart `3.14.2`**、**Rust `1.100.0`**（含 `wasm32-unknown-unknown` target）、**`flutter_rust_bridge_codegen 2.13.0`** 与 **`wasm-pack 0.15.1`**。SDK 由维护者自行管理。

### 常用命令（当前仓库已可执行）

```powershell
# 1. 解析 Dart Pub Workspace 依赖，并编译本机动态库与 Web 单线程 WASM 产物
flutter pub get
pwsh -File tool/build_rust.ps1   # Linux/macOS 可运行: bash tool/build_rust.sh

# 2. Rust 全量测试与 wasm32 编译核验
cargo test --workspace
cargo check -p mokairos-codegen --no-default-features --target wasm32-unknown-unknown
cargo check -p mokairos-frb --target wasm32-unknown-unknown

# 3. 格式检查、静态分析与串行测试（含真实 DLL FFI 集成测试）
dart format --output=none --set-exit-if-changed lib packages test
flutter analyze
Push-Location packages/mokairos_protocol; dart test; Pop-Location
Push-Location packages/mokairos_bridge; dart test; Pop-Location
Push-Location packages/mokairos_ui; flutter test; Pop-Location
flutter test --no-pub test

# 4. 构建与运行（默认入口启动正式 MoKairosApp；DEPS_SMOKE 与 UI_GALLERY 为诊断探针）
flutter build windows --debug
flutter build web
flutter run -d windows
flutter run -d windows --dart-define=MOKAIROS_DEPS_SMOKE=true
flutter run -d chrome --dart-define=MOKAIROS_DEPS_SMOKE=true
flutter run -d windows --dart-define=MOKAIROS_UI_GALLERY=true
flutter run -d chrome --dart-define=MOKAIROS_UI_GALLERY=true
```

*(完整开发与跨四端构建说明见 [doc/development.md](doc/development.md) 与 [tool/doc/README.md](tool/doc/README.md)。)*

---

## 文档导航

本仓库采用**总-分多级递推文档体系**，建议按需逐级阅读：

| 入口 | 说明 |
| :--- | :--- |
| [公开文档总纲](doc/README.md) | 全仓功能状态与全部专题、模块链接总表 |
| [系统架构](doc/architecture.md) | Flutter + Rust 四端分层、Dart/Cargo Workspace 与单向依赖规则 |
| [2027 串口 UI 协议](doc/protocol.md) | 8 类图元、9 色只读常量、RM 坐标系与画布双色板绝对隔离红线 |
| [`.mkui` 归档与版本](doc/mkui-format.md) | ZIP + MessagePack 归档结构、快照版本与 `.rmui` 双向兼容 |
| [代码生成与 CMake](doc/codegen.md) · [CMake 接入](doc/cmake.md) | 通用代码生成工作台与 `MoKairosUI.cmake` 整车集成规范 |
| [视觉与液态玻璃规格](doc/ui-spec.md) | 双主题 Token、`SurfaceLevel`、自研 GLSL 液态玻璃与弹簧菜单 |
| [封装库与版本锁定](doc/library.md) | M0 已锁定 pub.dev 版本清单、第三方隔离封装与 Web 构建边界 |
| [主应用说明](lib/doc/README.md) · [共享包导航](packages/AGENTS.md) | 深入 Dart 主应用与独立共享包源码与测试 |
| [Rust 引擎](rust/doc/README.md) · [构建脚本](tool/doc/README.md) | 深入 Rust 三 crate 源码、CLI 与四端动态库/WASM 构建流程 |
| [仓库协作指南](AGENTS.md) | AI 与维护者共同遵循的硬规则、治理约束与审计交接规范 |

---

## 开源许可

本项目基于 [GNU General Public License v3.0](LICENSE) 发布。
