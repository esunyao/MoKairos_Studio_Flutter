# mokairos_bridge

主应用从 `package:mokairos_bridge/mokairos_bridge.dart` 导入 `MokairosBridge`。Windows、Linux 和 macOS 通过动态库调用 Rust，Web 加载 WASM。同一套字节流接口可在四端传递工程和生成源码。

## 调用入口

```dart
await MokairosBridge.ensureInitialized();
final health = await MokairosBridge.bridgeHealthCheck();
```

`health` 包含引擎版本、工程格式版本、目标操作系统和 WASM 标记。文档、预检报告、版本索引和代码生成配置以 JSON 字符串传递。`.mkui` 与源码 ZIP 使用 `Uint8List`。返回值同时包含字节流和 JSON 时，调用方从 `bytes` 取得文件内容，从 `json` 读取回执或索引。

| 业务 | 公共方法示例 |
| --- | --- |
| 保存、打开工程 | 桌面指定文件路径时使用 `projectSaveMkui` 和 `projectOpenMkui`。浏览器取得文件字节或桌面内存处理时使用 `projectSaveMkuiBytes` 和 `projectOpenMkuiBytes`。 |
| 提交和读取历史 | 将 `versionCommitBytes` 返回的 `bytes` 传给下次提交或 `versionListBytes`。用提交 ID 调用 `versionLoadSnapshotBytes` 可取回历史文档，`versionExportCommitBytes` 则返回可独立打开的工程。 |
| 协议预检 | `protocolPreflight` 接收文档 JSON。报告的 `passed`、`errorCount` 和 `issues` 给出结论、错误数和图元定位。 |
| 代码生成 | `codegenLoadPresets` 读取官方预设。`codegenPreview` 返回源码预览，`codegenExportSourcesZipBytes` 返回源码 ZIP，可选含 `custom/` 骨架。 |

## 运行桌面集成测试

先在仓库根目录构建与 Dart 绑定匹配的本机动态库。Windows 运行 `pwsh -File tool/build_rust.ps1 -Mode native`，Linux 和 macOS 运行 `bash tool/build_rust.sh native`。进入 `packages/mokairos_bridge` 后运行 `dart test`。单独复现真实 FFI 调用可运行 `dart test test/native_ffi_test.dart`。

使用自定义 Cargo 输出目录时，将环境变量 `FRB_DART_LOAD_EXTERNAL_LIBRARY_NATIVE_LIB_DIR` 指向本次构建的动态库所在目录。构建参数见[构建脚本说明](../../../tool/doc/README.md)。

[桌面集成测试](../test/native_ffi_test.dart)覆盖健康探针、三套预设、UTF-8 文本长度边界、两次提交后的历史回读与独立导出，以及源码预览和 ZIP 内容的一致性。[整数精度测试](../test/mokairos_bridge_test.dart)覆盖原有的 `probeBridgeInt64()`。完整签名与平台约束见[公共门面](../lib/mokairos_bridge.dart)和[桥接与交付约束](../../../.agents/skills/flutter-rust-delivery/SKILL.md)。
