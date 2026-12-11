# MoKairos Studio 公开文档总纲

MoKairos Studio 是面向 RoboMaster UI 设计者与整车固件维护者的跨平台工具（基于 **Flutter + Rust**，仅适配 **Windows / Linux / macOS / Web** 四个桌面与 Web 终端），将 1920×1080 协议可视化 HUD 设计、`.mkui` 归档与内置版本控制、本地模拟验证及 `MoKairosUI.cmake` 整车接入流程连成闭环。

## 迁移与模块状态

| 模块 | 目标里程碑 | 当前状态 | 简要说明 |
| :--- | :---: | :---: | :--- |
| **治理基座、Workspace 与库兼容验证** | M0 | ✅ 已完成 | 根规范、多级文档、`.agents/skills/`、Dart Pub Workspace 与全部首选封装库双端实测锁定（`4b31667`、`46c6bbb`） |
| **Rust 核心与 FRB v2（FFI + WASM）** | M1 | ✅ 已完成 | 迁移并扩展 `mokairos-codegen`、`mokairos-core` 与 `mokairos-frb`（29 个 FRB 接口，Windows FFI 与 Chrome 单线程 WASM 实测通过：`877cb01`–`ef4a673`） |
| **纯 Dart 2027 协议领域引擎** | M2 | ✅ 已完成 | 8 类图元、9 色隔离、RM 坐标系与几何对齐、7/5/2/1 分包、CRC8/16（21/21 黄金向量逐字节对齐）、`.rmui`、版本 Diff、4 套通用遥测模板、Codegen 配置/DAG/TOML 与真实 DLL 跨引擎对齐（`890a634`–`ef60fdc`） |
| **视觉设计系统与自研液态玻璃** | M3 | ✅ 已完成 | 双主题、`SurfaceLevel`、自研 `liquid_glass.frag` 三档折射/色散、弹簧玻璃菜单、Toast/弹窗、工程/协议控件与薄封装（Win Impeller & Chrome CanvasKit 实机通过：`fd960ae`–`c0f618c`） |
| **外壳、状态、工程大厅与版本抽屉** | M4 | ✅ 已完成 | `MoKairosApp` 默认启动、44 dp 融合顶栏与桌面窗口关闭守卫、Riverpod 3 七大状态切片、Launchpad（4 套通用遥测模板、最近工程身份核验与偏好设置）及 `.mkui` 版本抽屉（Win FFI 与 Chrome WASM 实机验收通过：`74dcf63`–`d1ac273`） |
| **1920×1080 协议编辑器与 HUD 模拟器** | M5 | 🚧 进行中 | 共享协议画布渲染器（`lib/core/canvas/`）、8 类图元编辑与多选对齐、右键菜单、快捷键与 `0x0301` 遥测模拟 |
| **通用代码生成与 CMake 工作台** | M6 | ⏳ 规划中 | Wizard 预设、DAG 节点图、代码/基底双向同步与 `.mkui`/`MoKairosUI.cmake` 导出 |

## 专题文档（总 → 分）

| 专题 | 内容范围 |
| :--- | :--- |
| [系统架构与目录树](architecture.md) | Flutter + Rust 四端架构、Dart/Cargo Workspace 分层与单向依赖约束 |
| [2027 串口 UI 协议约束](protocol.md) | 8 类图元、9 色只读常量、RM 坐标系换算、分包带宽预算与双色板隔离 |
| [`.mkui` 归档与版本格式](mkui-format.md) | ZIP + MessagePack 包布局、原子写入、防 Zip Slip、`codegen/*` 与 `.rmui` 兼容 |
| [通用代码生成与工作台](codegen.md) | 双模式/双通道、方案 1+3 隔离、3 套预设、DAG 节点图与代码双向同步 |
| [CMake 工具链接入规范](cmake.md) | `MoKairosUI.cmake`（CMake 3.10+）、SHA256 校验、离线缓存回退与增量构建 |
| [视觉系统、液态玻璃与菜单规格](ui-spec.md) | 双主题 Token、`SurfaceLevel` 阶梯、自研 GLSL 液态玻璃与物理弹簧菜单 |
| [封装库选型与版本边界](library.md) | M0 已锁定 pub.dev 依赖版本、第三方隔离封装与四端技术边界 |
| [开发、组件复用与验证](development.md) | 本地开发/构建命令、公共复用组件表与编码规范 |
| [文档分层与审计交接规范](governance.md) | L0/L1/L2 多级递推文档规范、PM ↔ Codex 协作契约与任务审计归档 |

## 模块与根级入口（向下递推）

| 层级 | 人类概览文档 | AI 导航入口 |
| :--- | :--- | :--- |
| **仓库级规范** | [仓库首页](../README.md) | [仓库总指南](../AGENTS.md) |
| **项目约束技能** | — | [protocol-canvas-rules](../.agents/skills/protocol-canvas-rules/SKILL.md) · [liquid-glass-ui](../.agents/skills/liquid-glass-ui/SKILL.md) · [flutter-rust-delivery](../.agents/skills/flutter-rust-delivery/SKILL.md) |
| **主应用 (`lib/`)** | [主应用说明](../lib/doc/README.md) | [主应用导航](../lib/AGENTS.md) |
| **纯 Dart 协议包 (`packages/mokairos_protocol`)** | [协议包说明](../packages/mokairos_protocol/doc/README.md) | [协议包导航](../packages/mokairos_protocol/AGENTS.md) |
| **视觉设计系统 (`packages/mokairos_ui`)** | [UI 包说明](../packages/mokairos_ui/doc/README.md) | [UI 包导航](../packages/mokairos_ui/AGENTS.md) |
| **Rust 桥接门面 (`packages/mokairos_bridge`)** | [桥接包说明](../packages/mokairos_bridge/doc/README.md) | [桥接包导航](../packages/mokairos_bridge/AGENTS.md) |
| **自动化测试 (`test/`)** | — | [测试导航](../test/AGENTS.md) · [共享包总导航](../packages/AGENTS.md) |
| **Rust 核心与 FRB 桥接 (`rust/`)** | [Rust 引擎说明](../rust/doc/README.md) · [codegen](../rust/crates/mokairos-codegen/doc/README.md) · [core](../rust/crates/mokairos-core/doc/README.md) · [frb](../rust/crates/mokairos-frb/doc/README.md) | [Rust 导航](../rust/AGENTS.md) · [codegen](../rust/crates/mokairos-codegen/AGENTS.md) · [core](../rust/crates/mokairos-core/AGENTS.md) · [frb](../rust/crates/mokairos-frb/AGENTS.md) |
| **构建脚本 (`tool/`)** | [构建脚本说明](../tool/doc/README.md) | [构建脚本导航](../tool/AGENTS.md) |
