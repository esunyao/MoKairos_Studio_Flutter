# 开发、公共复用组件与验证规范

## 1. 常用开发与验证命令

默认在仓库根目录或对应子包目录运行（按里程碑逐步启用对应命令）：

```powershell
# 1. Dart Pub Workspace 依赖、格式与静态分析（仓库根）
flutter pub get
dart format --output=none --set-exit-if-changed lib packages test
flutter analyze

# 2. Rust & FRB v2（编译、单测、WASM 校验与桥接构建）
cargo test --workspace
cargo clippy --workspace --all-targets
cargo check -p mokairos-codegen --no-default-features --target wasm32-unknown-unknown
cargo check -p mokairos-frb --target wasm32-unknown-unknown
pwsh -File tool/build_rust.ps1          # 生成宿主动态库与 web/pkg/ 单线程 WASM（Linux/macOS 用 bash tool/build_rust.sh）
flutter_rust_bridge_codegen generate    # 仅在修改 rust/crates/mokairos-frb/src/api.rs 接口签名后重新生成绑定

# 3. 包级与根应用测试（进入各子包串行执行；mokairos_bridge 真实 FFI 测试需先构建宿主动态库）
Push-Location packages/mokairos_protocol; dart test; Pop-Location
Push-Location packages/mokairos_bridge; dart test; Pop-Location
Push-Location packages/mokairos_ui; flutter test; Pop-Location
flutter test --no-pub test              # 覆盖应用分层守卫、七大状态切片、未保存守卫、大厅/版本抽屉与真实 Windows DLL 工程快照往返（首次冷缓存会编译 cnativeapi）

# 4. 四端实机构建（Web 需先执行 tool/build_rust.* 生成 web/pkg/；采用标准 JS 产物并加载 Rust WASM）
flutter build windows --debug
flutter build web

# 5. 默认正式应用与探针启动开关（默认进入 MoKairosApp；DEPS_SMOKE 验证 Rust 引擎；UI_GALLERY 验证 M3 设计系统）
flutter run -d windows
flutter run -d windows --dart-define=MOKAIROS_DEPS_SMOKE=true
flutter run -d chrome --dart-define=MOKAIROS_DEPS_SMOKE=true
flutter run -d windows --dart-define=MOKAIROS_UI_GALLERY=true
flutter run -d chrome --dart-define=MOKAIROS_UI_GALLERY=true
```

*(Linux 与 macOS 若当前宿主机不可直接编译，须在审计报告「未验证项」中明确标注，不得虚报通过。)*

## 2. 公共复用组件清单（避免重复造轮子）

各业务 `feature` 必须复用以下公共基础设施（自 M3/M4 逐步落盘）：

| 能力 | 公共模块路径 | 使用约束 |
| :--- | :--- | :--- |
| **液态玻璃引擎** | `packages/mokairos_ui` (`LiquidGlassHost` / `LiquidGlass` / `MkGlassPanel`) | 全应用单一根 `LiquidGlassHost`；浮层统一经 `MkGlassPanel` 或 `LiquidGlass` + `LiquidGlassScope` |
| **表面层级** | `packages/mokairos_ui` (`SurfaceLevel` / `SurfaceScope` / `MkSurfaceCard`) | 禁止在调用处硬编码背景 HEX；自动读取 `context.raisedSurfaceLevel` |
| **弹簧玻璃菜单** | `packages/mokairos_ui` (`MkPopupRoute` / `MkPopupButton` / `MkContextMenuRegion` / `MkWebContextMenuGuard`) | 替代系统默认弹出与右键菜单，自动防溢出、二级子菜单展开与 Web 右键边界管理 |
| **全局 Toast 通知** | `packages/mokairos_ui` (`MkToastHost` / `MkToast`) | 统一成功/信息/警告/错误反馈，带悬停暂停与倒计时条 |
| **未保存离开守卫** | `lib/core/unsaved_guard/` + `showMkUnsavedChangesDialog` | 返回大厅（含浏览器后退 `GoRouter.onEnter`）、新建/打开替换工程、桌面关闭窗口与 Web `beforeunload` 统一拦截 |
| **工程协调与跨端门面** | `lib/core/{files,storage,services,state}/` | 统一提供 7 大 Riverpod 3 状态切片、文件选择/下载、偏好持久化与 Rust 引擎网关，隔离桌面路径与 Web 字节流 |
| **协议专用控件** | `packages/mokairos_ui` (`MkProtocolColorPicker` / `MkLayerChipBar` / `MkTeamToggle`) | 严格锁死 9 色常量与 L0–L9 图层过滤 |
| **跨四端后端门面** | `packages/mokairos_bridge` | 统一屏蔽桌面文件路径与 Web 字节流差异 |

## 3. 编码与质量红线

- Dart 统一 UTF-8 无 BOM、`dart format` 零差异、`flutter analyze` 零警告/错误，核心文件与公开类/函数保留简洁中文注释。
- Rust 遵守 `rustfmt`、`clippy` 与 `snake_case`，错误统一通过结构化 `AppError` 透传至 Dart。
- 严禁修改外部只读参考仓（`MoKairos_Studio_React`、`DietClient`、`FlClash`、`RM-UI-Designer1`、`UICRM-Embedded`）。

约束技能：[flutter-rust-delivery](../.agents/skills/flutter-rust-delivery/SKILL.md) · [返回总纲](README.md)
