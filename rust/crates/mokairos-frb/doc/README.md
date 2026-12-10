# mokairos-frb

[api.rs](../src/api.rs) 将工程归档、版本历史、协议预检与源码生成接到 Dart。业务模型使用核心引擎的 JSON 字段约定，归档字节由 `Vec<u8>` 传输。

| 返回类型 | 内容 |
| --- | --- |
| `BridgeHealthInfo` | 引擎版本、工程格式版本、Rust 目标系统和 WASM 标志 |
| `BridgeBytesAndJson` | 工程保存回执、提交后的版本索引，或源码 ZIP 的 `writtenFiles` 与 `diagnostics`，以及相应二进制文件 |
| `BridgeCmakeText` | CMake 模块全文与接入片段 |

路径接口仅在桌面执行文件操作。浏览器调用路径接口会收到错误“Web 平台不支持本地文件路径读写，请改用字节流接口”。代码文件解析和节点更新使用调用方传入的文本，逻辑路径用于定位源码。

从仓库根运行 `flutter_rust_bridge_codegen generate`。根[配置](../../../../flutter_rust_bridge.yaml)选择同步 wire 调用，支持浏览器单线程 WASM。公共 [Dart 门面](../../../../packages/mokairos_bridge/lib/mokairos_bridge.dart)返回 Future 并合并并发初始化。同一调用内的归档和渲染会占用调用线程。
