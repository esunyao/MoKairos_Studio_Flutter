# Rust 引擎

从仓库根执行 `cargo test --workspace`。宿主编译测试使用 C11/C++20 编译器，CMake 端到端测试使用 CMake 与 Ninja。

| 模块 | 职责 |
| --- | --- |
| [mokairos-codegen](../crates/mokairos-codegen/doc/README.md) | 协议预检、归档、源码生成和命令行工具 |
| [mokairos-core](../crates/mokairos-core/doc/README.md) | 工程编排、路径和字节流快照 |
| [mokairos-frb](../crates/mokairos-frb/doc/README.md) | Dart 门面调用的原生与 WASM 绑定 |
