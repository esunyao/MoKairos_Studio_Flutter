# Flutter 主应用

默认启动页显示逻辑画布尺寸并使用 JetBrainsMono。设置 `--dart-define=MOKAIROS_DEPS_SMOKE=true` 会进入 M1 依赖与 Rust 引擎冒烟页；设置 `--dart-define=MOKAIROS_UI_GALLERY=true`（不开启 `MOKAIROS_DEPS_SMOKE` 时）会进入 M3 视觉设计系统展示页，验证双主题、三档 GLSL 液态玻璃、弹簧菜单、Toast/弹窗与协议控件。桌面探针还会读取原生窗口标题。

## 复现 M1 冒烟

在仓库根执行 `pwsh -File tool/build_rust.ps1`。Windows 使用 `flutter run -d windows --debug --dart-define=MOKAIROS_DEPS_SMOKE=true`。Web 使用 `flutter build web --dart-define=MOKAIROS_DEPS_SMOKE=true`，再以普通 HTTP 服务托管 `build/web/`，在 Chrome 打开。Web 的 `isWasm=true` 表示 Rust 代码在浏览器 WASM 模块中运行。

| 任务 | 入口 |
| --- | --- |
| 查看主程序和冒烟调用 | [main.dart](../main.dart) |
| 构建动态库和 WASM | [构建脚本说明](../../tool/doc/README.md) |
| 调用工程、版本和预检接口 | [桥接包说明](../../packages/mokairos_bridge/doc/README.md) |
| 查找启动与组件测试 | [测试导航](../../test/AGENTS.md) |
