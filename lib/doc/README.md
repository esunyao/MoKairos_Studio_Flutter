# Flutter 主应用

默认启动页显示逻辑画布尺寸并使用 JetBrainsMono。设置 `--dart-define=MOKAIROS_DEPS_SMOKE=true` 会进入冒烟页，展示 Rust 引擎与格式版本、运行平台、内置预设和协议预检结果，随后可检查 C++ 编辑器、图标与节点图。桌面探针还会读取原生窗口标题。

## 复现 M1 冒烟

在仓库根执行 `pwsh -File tool/build_rust.ps1`。Windows 使用 `flutter run -d windows --debug --dart-define=MOKAIROS_DEPS_SMOKE=true`。Web 使用 `flutter build web --dart-define=MOKAIROS_DEPS_SMOKE=true`，再以普通 HTTP 服务托管 `build/web/`，在 Chrome 打开。Web 的 `isWasm=true` 表示 Rust 代码在浏览器 WASM 模块中运行。

| 任务 | 入口 |
| --- | --- |
| 查看主程序和冒烟调用 | [main.dart](../main.dart) |
| 构建动态库和 WASM | [构建脚本说明](../../tool/doc/README.md) |
| 调用工程、版本和预检接口 | [桥接包说明](../../packages/mokairos_bridge/doc/README.md) |
| 查找启动与组件测试 | [测试导航](../../test/AGENTS.md) |
